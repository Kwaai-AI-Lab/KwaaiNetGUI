import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:grpc/grpc.dart';

import '../daemon/paths.dart';
import 'generated/kwaai.pb.dart' as pb;
import 'generated/kwaai.pbgrpc.dart' as pbgrpc;
import 'session_client.dart';

void _log(String msg) {
  stderr.writeln('[rpc] $msg');
}

/// Default TCP port the daemon binds — mirrors
/// `kwaai_cli::grpc_server::DEFAULT_GRPC_TCP_PORT` on the Rust side.
const int kDefaultGrpcPort = 8093;

/// Environment variable naming the port to reach the daemon on.
const String kGrpcPortEnvVar = 'KWAAINET_GRPC_PORT';

/// Environment variable naming the daemon's token file, for a daemon whose
/// `run/` dir is not this app's (a bed container, via its bind mount). A path
/// rather than the value, so a daemon restart's new token is still picked up.
const String kGrpcTokenFileEnvVar = 'KWAAINET_GRPC_TOKEN_FILE';

/// The token to send: the file [envFile] names if set, else [defaultFile].
/// Null when the file is missing or empty, which is also what a pre-auth
/// daemon looks like, so the request goes out bare and still works there.
String? resolveGrpcToken({
  required String? envFile,
  required String defaultFile,
}) {
  final named = envFile?.trim();
  final path = (named != null && named.isNotEmpty) ? named : defaultFile;
  try {
    final token = File(path).readAsStringSync().trim();
    return token.isEmpty ? null : token;
  } on FileSystemException {
    return null;
  }
}

/// Longest usable Unix socket path. macOS caps `sun_path` at 104 bytes
/// including the terminator; Linux is 108. Take the smaller.
const int kMaxUnixSocketPathBytes = 103;

/// TCP port naming a daemon this app does *not* manage, from
/// [kGrpcPortEnvVar]. Null when no override is set.
///
/// This is only for the case where the daemon isn't local: kwaaiai-env's NAT
/// test topology publishes each containerised node's gRPC on its own host
/// port, and pointing the GUI at one is how you inspect that node's swarm
/// state. The port of a daemon *this* app started is instance state, not an
/// environment constant — see [NodeStatus.grpcPort].
int? get envGrpcPort => grpcPortOverridden
    ? parseGrpcPort(Platform.environment[kGrpcPortEnvVar])
    : null;

/// Whether the daemon we talk to is one this app does not manage.
///
/// Load-bearing on POSIX, where the client prefers the Unix socket and only
/// falls back to TCP: a local daemon's socket would otherwise always win and
/// the port override would silently do nothing. Setting the port means "talk
/// to *that* daemon", so it has to skip the socket.
///
/// Deliberately NOT true merely because a locally-spawned daemon is on a
/// non-default port. Every caller is asking "is this daemon foreign?", and a
/// sandboxed instance's own daemon is not.
bool get grpcPortOverridden =>
    isGrpcPortOverridden(Platform.environment[kGrpcPortEnvVar]);

/// [raw] as a port, or [kDefaultGrpcPort] if it is absent or unusable.
///
/// Falls back rather than throwing: a typo should not take out every RPC in
/// the app, including against a local daemon that is running perfectly well.
/// The log line says which port was actually used, so a silent fallback is
/// still traceable.
///
/// Split from [grpcPort] so it is testable — Dart cannot mutate
/// `Platform.environment` in-process.
int parseGrpcPort(String? raw) {
  if (raw == null || raw.isEmpty) return kDefaultGrpcPort;
  final parsed = int.tryParse(raw.trim());
  // 0 is "any port" when binding but meaningless when connecting, so it is
  // rejected alongside genuinely out-of-range values.
  if (parsed == null || parsed < 1 || parsed > 65535) {
    _log('ignoring invalid $kGrpcPortEnvVar="$raw"');
    return kDefaultGrpcPort;
  }
  return parsed;
}

/// Whether [raw] represents a deliberate override.
///
/// True even when [parseGrpcPort] rejects the value: the user asked for a
/// non-local daemon, so silently answering from the *local Unix socket* would
/// be a worse response to a typo than falling back to the default TCP port,
/// which at least keeps the transport they asked for.
bool isGrpcPortOverridden(String? raw) => raw != null && raw.isNotEmpty;

/// High-level connection state the GUI gates UI on. The grpc-dart
/// package's own ConnectionState has more states (idle vs ready vs
/// transientFailure); collapsing them down keeps callers from caring
/// about the difference between "haven't tried yet" and "trying now".
enum RpcConnection {
  /// We're attempting to open or re-open the channel.
  connecting,

  /// The channel reached `ready` and a probe call has succeeded.
  connected,

  /// No usable channel right now (daemon down, socket gone, refused).
  disconnected,
}

/// Thin wrapper around the daemon's gRPC `KwaaiNet` service. Maintains
/// a single channel + a state stream so the rest of the app can gate
/// UI on real connectivity (not just whether the daemon's PID is
/// alive — those can diverge during startup, restart, or when the
/// daemon's been killed but the listener socket is stale).
///
/// Transport selection: prefer the daemon's Unix socket when it exists
/// (no port collisions, FS-level ACL), fall back to loopback TCP.
class KwaaiRpcClient {
  KwaaiRpcClient() {
    // Start the keep-alive probe loop straight away so the connection
    // state stream has a value to publish before anyone subscribes.
    _startProbeLoop();
  }

  ClientChannel? _channel;
  pbgrpc.KwaaiNetClient? _stub;
  SessionClient? _session;

  /// Human-readable transport descriptor for the currently-open channel,
  /// remembered so close/error logs can name what we just lost.
  String? _connectionPath;

  Timer? _probeTimer;
  RpcConnection _lastState = RpcConnection.connecting;
  bool _probingEnabled = true;

  /// True while a probe is in flight. Serialises probes so a periodic
  /// tick can't fire a second `session.ping()` while the previous one
  /// is still inside its 2s timeout — that overlap can wedge
  /// grpc-dart's channel state machine when the daemon goes away.
  bool _probeInFlight = false;

  /// Resolves when a channel-shutdown sequence (begun by
  /// [_resetChannel] or [setProbingEnabled(false)]) finishes.
  /// `_probe` awaits this before reopening so we never have an old
  /// channel mid-shutdown while a new one is being dialed.
  Future<void>? _pendingReset;

  final _stateController = StreamController<RpcConnection>.broadcast();

  /// Broadcasts the *current* high-level connection state. Late
  /// subscribers immediately receive the most recent value.
  Stream<RpcConnection> get connectionState async* {
    yield _lastState;
    yield* _stateController.stream;
  }

  // ---------------------------------------------------------------------
  // Probe loop — re-checks connectivity every few seconds even when no
  // chat is in flight, so the UI knows to re-enable as soon as the
  // daemon comes back up (and to disable when it goes away).
  // ---------------------------------------------------------------------

  static const _probeInterval = Duration(seconds: 3);

  void _startProbeLoop() {
    // Fire the first probe immediately so initial UI doesn't spend
    // _probeInterval seconds in "connecting".
    scheduleMicrotask(_probe);
    _probeTimer = Timer.periodic(_probeInterval, (_) => _probe());
  }

  /// Toggle the periodic Ping probe. Used by the GUI to suppress probes
  /// while the daemon is known-stopped (no point spamming connect-refused
  /// every 3 s when we already know there's no listener). Re-enable as
  /// soon as the daemon starts so the channel comes up promptly.
  void setProbingEnabled(bool enabled) {
    if (enabled == _probingEnabled) return;
    _probingEnabled = enabled;
    if (enabled) {
      // Fire one probe immediately so the UI doesn't wait for the next
      // periodic tick to learn the daemon is reachable.
      scheduleMicrotask(_probe);
    } else {
      // Drop any cached channel so we don't sit on a closed socket; the
      // next enabled probe will open a fresh one. Track the in-flight
      // shutdown so a concurrent probe waits for it instead of racing.
      _publish(RpcConnection.disconnected);
      // No channel to tear down? Don't even create a future — bare
      // setProbingEnabled(false) at startup (before any probe has
      // opened anything) would otherwise stash a future whose only
      // wait point is grpc-dart's shutdown of a never-opened channel,
      // which can stall and deadlock every subsequent probe behind it.
      if (_channel != null) {
        _pendingReset = _resetChannel(silent: true);
      }
    }
  }

  Future<void> _probe() async {
    if (!_probingEnabled) return;
    if (_probeInFlight) return; // a previous probe is still running
    // If we already have a stub and the underlying connection is
    // happy, skip — connection state changes only happen on
    // teardown or via the probe itself.
    if (_stub != null && _lastState == RpcConnection.connected) return;
    _probeInFlight = true;
    try {
      // Wait for any in-flight channel teardown to complete before
      // opening a new one — overlapping shutdown + dial wedges
      // grpc-dart's connection state machine. Bounded: a stuck
      // shutdown must never permanently block the probe loop, so
      // we cap the wait and proceed regardless.
      final pending = _pendingReset;
      if (pending != null) {
        await pending.timeout(const Duration(seconds: 1), onTimeout: () {});
        _pendingReset = null;
      }
      final session = await _sessionOrInit();
      await session.ping().timeout(const Duration(seconds: 2));
      _publish(RpcConnection.connected);
    } catch (e) {
      if (e is GrpcError && e.code == StatusCode.unauthenticated) {
        _log('daemon rejected the gRPC token — check $kGrpcTokenFileEnvVar');
      }
      _publish(RpcConnection.disconnected);
      // Drop the dead channel so the next probe tries a fresh
      // _openChannel — important when the daemon was restarted and
      // the unix socket inode changed. Track the shutdown so the
      // *next* probe waits for it.
      _pendingReset = _resetChannel(silent: true);
    } finally {
      _probeInFlight = false;
    }
  }

  void _publish(RpcConnection s) {
    if (s == _lastState) return;
    _lastState = s;
    _stateController.add(s);
    _log('state → ${s.name}');
  }

  // ---------------------------------------------------------------------
  // Channel management
  // ---------------------------------------------------------------------

  Future<pbgrpc.KwaaiNetClient> _client() async {
    final existing = _stub;
    if (existing != null) return existing;

    final channel = await _openChannel();
    _channel = channel;
    // Intentionally NOT subscribing to channel.onConnectionStateChanged
    // here: the channel transitions through connecting/transientFailure
    // on routine HTTP/2 housekeeping (idle timeouts, keep-alives) and
    // overriding our probe's "connected" verdict with those flickers
    // produces a connecting/disconnected loop in the UI even when
    // pings are succeeding. The periodic ping probe is the only
    // source of truth.
    // Re-read on every new channel: the daemon draws a fresh token per
    // start, and a failed probe resets the channel, so a restart heals here.
    final token = resolveGrpcToken(
      envFile: Platform.environment[kGrpcTokenFileEnvVar],
      defaultFile: KwaainetPaths.grpcTokenFile,
    );
    final stub = pbgrpc.KwaaiNetClient(
      channel,
      options: token == null
          ? null
          : CallOptions(metadata: {'authorization': 'Bearer $token'}),
    );
    _stub = stub;
    return stub;
  }

  /// Lazily build (or reuse) the [SessionClient] backed by the current
  /// stub. The session owns one bidi rpc; every operation (ping, chat,
  /// status, …) multiplexes through it.
  Future<SessionClient> _sessionOrInit() async {
    final existing = _session;
    if (existing != null) return existing;
    final s = SessionClient(await _client());
    _session = s;
    return s;
  }

  Future<ClientChannel> _openChannel() async {
    // An explicit port names a specific daemon, so the Unix socket must not
    // pre-empt it — that socket belongs to whatever is running locally, which
    // is precisely what the override exists to bypass.
    if ((Platform.isMacOS || Platform.isLinux) && !grpcPortOverridden) {
      final sockPath = unixSocketPath;
      // sun_path is 104 bytes on macOS. A deep checkout can push a sandboxed
      // socket past it, and the daemon's bind then fails — say so, rather than
      // letting the TCP fallback look like "the daemon isn't up yet".
      if (utf8.encode(sockPath).length > kMaxUnixSocketPathBytes) {
        _log('socket path too long for this platform, using TCP: $sockPath');
      } else if (!await File(sockPath).exists()) {
        _log('Unix socket not found, falling back to TCP');
      } else if (!await _unixSocketListening(sockPath)) {
        // A daemon killed before its shutdown ran leaves the file behind.
        _log('Unix socket is stale (nothing listening), falling back to TCP');
      } else {
        _connectionPath = 'unix://$sockPath';
        _log('opening Unix socket: $sockPath');
        return ClientChannel(
          InternetAddress(sockPath, type: InternetAddressType.unix),
          port: 0,
          options: const ChannelOptions(
            credentials: ChannelCredentials.insecure(),
          ),
        );
      }
    }
    final port = _tcpPort;
    _connectionPath = 'tcp://127.0.0.1:$port';
    _log('opening TCP: 127.0.0.1:$port');
    return ClientChannel(
      '127.0.0.1',
      port: port,
      options: const ChannelOptions(credentials: ChannelCredentials.insecure()),
    );
  }

  // ---------------------------------------------------------------------
  // Chat
  // ---------------------------------------------------------------------

  /// Default chat path. Maps to `kwaainet shard run <prompt>` — runs
  /// inference distributed across the discovered block-server mesh.
  /// Yields each token's text as it arrives; completes when the daemon
  /// emits Done. Stream errors on operation-level failures (e.g.
  /// SessionOpError) or on session/channel teardown.
  Stream<String> chatStream(String prompt) async* {
    final session = await _sessionOrInit();
    try {
      yield* session.shardRun(prompt);
    } catch (e) {
      // A session-level failure (channel drop, server hang-up) means
      // the cached session + channel are useless; flush them so the
      // next call reopens.
      await _resetChannel();
      rethrow;
    }
  }

  /// As [chatStream], but reports the daemon-side operation id through
  /// [onOperationId] as soon as the request frame goes out, so the
  /// caller can [cancelOperation] it mid-flight.
  ///
  /// The id arrives via callback rather than as a return value because
  /// the session has to be opened asynchronously first — a caller
  /// awaiting an id before subscribing would deadlock, since the
  /// request isn't sent until the stream is listened to.
  ///
  /// [messages] is the conversation so far, ending on [prompt] — or, with
  /// [continueFinal], on the partial assistant reply to continue.
  /// [conversationId] and [onCache] are as on [SessionClient.shardRunOp].
  Stream<String> chatStreamCancellable(
    String prompt, {
    required void Function(int? operationId) onOperationId,
    void Function(Stream<pb.InferenceEvent>)? onEvents,
    void Function(Stream<SessionSlowNotice>)? onSlow,
    void Function(String reason)? onFinish,
    List<pb.ChatTurn> messages = const [],
    bool continueFinal = false,
    String? conversationId,
    void Function(pb.ConversationCache)? onCache,
  }) async* {
    final session = await _sessionOrInit();
    // A non-null [onEvents] is also what asks the daemon to produce events
    // in the first place — no listener, no work.
    final op = session.shardRunOp(
      prompt,
      events: onEvents != null,
      messages: messages,
      continueFinal: continueFinal,
      onFinish: onFinish,
      conversationId: conversationId,
      onCache: onCache,
    );
    onOperationId(op.id);
    onEvents?.call(op.events);
    onSlow?.call(op.slow);
    try {
      yield* op.tokens;
    } catch (e) {
      await _resetChannel();
      rethrow;
    }
  }

  /// As [generateLocal], with the operation id reported for cancellation.
  Stream<String> generateLocalCancellable(
    String prompt, {
    required void Function(int? operationId) onOperationId,
    void Function(Stream<SessionSlowNotice>)? onSlow,
  }) async* {
    final session = await _sessionOrInit();
    final op = session.generateOp(prompt);
    onOperationId(op.id);
    onSlow?.call(op.slow);
    try {
      yield* op.tokens;
    } catch (e) {
      await _resetChannel();
      rethrow;
    }
  }

  /// Ask the daemon to abort an in-flight operation. Best-effort: the
  /// stream is torn down locally regardless, so a failure to deliver
  /// the Cancel frame must not surface as a user-facing error.
  Future<void> cancelOperation(int operationId) async {
    try {
      final session = _session;
      if (session == null) return;
      await session.cancel(operationId);
    } catch (e) {
      // Nothing actionable: the user already sees generation stopped.
      _log('cancel of op $operationId failed (ignored): $e');
    }
  }

  /// Single-node local inference. Maps to `kwaainet generate <prompt>`
  /// — used by the Developer tab for direct fallback / dev runs
  /// against the local InferenceEngine.
  Stream<String> generateLocal(String prompt) async* {
    final session = await _sessionOrInit();
    try {
      yield* session.generate(prompt);
    } catch (e) {
      await _resetChannel();
      rethrow;
    }
  }

  /// Live model block-coverage feed, pushed by the daemon as coverage
  /// changes. It re-reads the DHT every [intervalSecs] (null: the daemon's
  /// default); the daemon-side operation is cancelled when the listener
  /// unsubscribes. Errors on session/channel teardown — callers
  /// (the coverage provider) resubscribe when connectivity returns, so
  /// like [daemonVersion] this doesn't reset the channel itself.
  Stream<pb.BlockCoverageUpdate> blockCoverageStream({
    int? intervalSecs,
  }) async* {
    final session = await _sessionOrInit();
    final op = session.blockCoverageSubscribe(intervalSecs: intervalSecs);
    try {
      yield* op.updates;
    } finally {
      final id = op.id;
      if (id != null) {
        await cancelOperation(id);
      }
    }
  }

  /// Live VPK storage-node feed. The daemon runs a discovery round every
  /// [intervalSecs], each pushing two updates (registry, then resolved
  /// reachability); the daemon-side operation is cancelled when the
  /// listener unsubscribes. Errors on session/channel teardown — the
  /// storage provider resubscribes when connectivity returns, so like
  /// [blockCoverageStream] this doesn't reset the channel itself.
  ///
  /// [skipProbes] reports DHT records only: one update per round, every peer
  /// left UNKNOWN, and no node dialled.
  Stream<pb.StorageUpdate> storageDiscoveryStream({
    int intervalSecs = 30,
    bool skipProbes = false,
  }) async* {
    final session = await _sessionOrInit();
    final op = session.storageDiscoverySubscribe(
      intervalSecs: intervalSecs,
      skipProbes: skipProbes,
    );
    try {
      yield* op.updates;
    } finally {
      final id = op.id;
      if (id != null) {
        await cancelOperation(id);
      }
    }
  }

  /// Live local-p2p feed: connections, DHT routing table and this node's own
  /// reachability. The daemon samples every [intervalSecs] and additionally
  /// pushes immediately on a reachability change; the daemon-side operation is
  /// cancelled when the listener unsubscribes.
  ///
  /// Errors with SessionOpError(code=UNIMPLEMENTED) when the daemon is running
  /// the Go p2p stack, which cannot supply this view. As with the two streams
  /// above, this doesn't reset the channel — the provider resubscribes when
  /// connectivity returns.
  Stream<pb.NetworkUpdate> networkStream({int intervalSecs = 5}) async* {
    final session = await _sessionOrInit();
    final op = session.networkSubscribe(intervalSecs: intervalSecs);
    try {
      yield* op.updates;
    } finally {
      final id = op.id;
      if (id != null) {
        await cancelOperation(id);
      }
    }
  }

  /// One-shot listing of this node's own hivemind store. Throws on failure —
  /// the view must tell UNIMPLEMENTED apart from an empty store.
  Future<pb.DhtRecordsReply> dhtRecords({
    bool includeValues = false,
    List<String> keyIds = const [],
  }) async {
    final session = await _sessionOrInit();
    return session.dhtRecords(includeValues: includeValues, keyIds: keyIds);
  }

  /// Version of the *running* daemon, read from `StatusReply.version`.
  ///
  /// Returns null when the daemon isn't reachable, or when it predates the
  /// field (proto3 decodes the absent field as ""). Null means "the running
  /// daemon did not tell us" and is reported as such — callers must not
  /// substitute an on-disk reading, which describes a binary that may not be
  /// the running process.
  ///
  /// Unlike [chatStream] this doesn't reset the channel on failure — an
  /// unreachable daemon is the normal stopped case, not a sign the cached
  /// channel has gone bad, and the probe loop already owns reconnection.
  Future<String?> daemonVersion() async {
    final version = (await statusSnapshot())?.version ?? '';
    return version.isEmpty ? null : version;
  }

  /// One-shot daemon status (`StatusReply`), or null when the daemon isn't
  /// reachable. Same non-resetting failure contract as [daemonVersion],
  /// which reads its answer from this.
  Future<pb.StatusReply?> statusSnapshot() async {
    try {
      final session = await _sessionOrInit();
      return await session.status().timeout(const Duration(seconds: 2));
    } catch (e) {
      _log('statusSnapshot failed: $e');
      return null;
    }
  }

  /// Dial a peer by id, resolving its address through the DHT.
  ///
  /// Returns null when the session itself could not be reached; otherwise the
  /// daemon's reply, whose `error` carries a failed dial.
  Future<pb.ConnectReply?> connectPeer(String peerId) async {
    try {
      final session = await _sessionOrInit();
      return await session.connect(peerId).timeout(const Duration(seconds: 30));
    } catch (e) {
      _log('connectPeer($peerId) failed: $e');
      return null;
    }
  }

  /// The transport the current channel uses, or null when there is none.
  /// Exposed so tests can assert that changing [tcpPort] drops the channel —
  /// without that, the probe keeps dialling a port the daemon has left.
  @visibleForTesting
  String? get debugConnectionPath => _connectionPath;

  /// The knowledge bases this daemon holds.
  ///
  /// Errors rather than returning null on failure: the RAG view has to tell
  /// "no KBs yet" (an empty list, which is an init prompt) apart from "this
  /// daemon can't do RAG" (SessionOpError code=UNIMPLEMENTED, which is a
  /// dead end), and a null would collapse both into one.
  ///
  /// As with the other Session ops this doesn't reset the channel on
  /// failure — the provider re-runs when connectivity returns.
  Future<pb.RagStatusUpdate> ragStatus() async {
    final session = await _sessionOrInit();
    return session.ragStatus().timeout(const Duration(seconds: 10));
  }

  /// Create a knowledge base. Empty [kb] means "default"; empty
  /// [embedModel] keeps an existing KB's model, or the daemon's default.
  ///
  /// No timeout: init pulls the embedding model on first use, which on a
  /// cold Ollama is a multi-minute download. Cutting that off would leave
  /// the daemon still working while the GUI reported failure.
  Future<pb.RagInitReply> ragInit({
    String kb = '',
    String embedModel = '',
  }) async {
    final session = await _sessionOrInit();
    return session.ragInit(kb: kb, embedModel: embedModel);
  }

  /// Retrieve chunks for [text]. [topK] 0 means the server default.
  Future<pb.RagQueryReply> ragQuery({
    required String text,
    String kb = '',
    int topK = 0,
    double minScore = 0,
  }) async {
    final session = await _sessionOrInit();
    return session
        .ragQuery(text: text, kb: kb, topK: topK, minScore: minScore)
        .timeout(const Duration(seconds: 60));
  }

  /// Remove [docName] from the KB, along with every chunk it produced.
  ///
  /// Generous timeout for a delete: it touches three stores (metadata,
  /// vectors, keyword index) and the vector store's in-memory graph is
  /// rebuilt on first use, so a cold KB pays that open before deleting
  /// anything.
  Future<pb.RagDeleteReply> ragDelete({
    required String docName,
    String kb = '',
  }) async {
    final session = await _sessionOrInit();
    return session
        .ragDelete(docName: docName, kb: kb)
        .timeout(const Duration(seconds: 60));
  }

  /// Upload [file] to the daemon and ingest it; see [SessionClient.ragIngest].
  ///
  /// Returns the operation so the caller can render progress; no timeout,
  /// since embedding a large document legitimately takes minutes and the
  /// progress feed already shows whether it is moving.
  Future<RagIngestOperation> ragIngest({
    required File file,
    String kb = '',
    String? docName,
  }) async {
    final session = await _sessionOrInit();
    return session.ragIngest(file: file, kb: kb, docName: docName);
  }

  /// Live model-download feed; the daemon-side op is cancelled when the
  /// listener unsubscribes.
  Stream<pb.DownloadsUpdate> downloadsStream() async* {
    final session = await _sessionOrInit();
    final op = session.downloadsSubscribe();
    try {
      yield* op.updates;
    } finally {
      final id = op.id;
      if (id != null) await cancelOperation(id);
    }
  }

  /// Open a speech op; see [SessionClient.openMedia].
  Future<MediaOperation> openMedia(pb.MediaOpen open) async {
    final session = await _sessionOrInit();
    return session.openMedia(open);
  }

  /// The daemon's speech state, for [ttsVoice] if given. With [fetchModels]
  /// the call lasts as long as the download, reporting through [onProgress]
  /// per file (total 0 when unknown).
  Future<pb.MediaStatus> mediaStatus({
    bool fetchModels = false,
    String? ttsVoice,
    void Function(String file, int done, int total)? onProgress,
  }) async {
    final session = await _sessionOrInit();
    var frames = session.mediaStatus(
      fetchModels: fetchModels,
      ttsVoice: ttsVoice,
    );
    if (!fetchModels) frames = frames.timeout(const Duration(seconds: 10));
    pb.MediaStatus? reply;
    await for (final f in frames) {
      switch (f.whichBody()) {
        case pb.ServerFrame_Body.mediaStatus:
          reply = f.mediaStatus;
        case pb.ServerFrame_Body.mediaEvent
            when f.mediaEvent.kind == pb.MediaEventKind.MODEL_PROGRESS:
          onProgress?.call(
            f.mediaEvent.text,
            f.mediaEvent.done.toInt(),
            f.mediaEvent.total.toInt(),
          );
        default:
          break;
      }
    }
    if (reply == null) {
      throw SessionOpError(code: 0, message: 'media_status returned no reply');
    }
    return reply;
  }

  Future<void> _resetChannel({bool silent = false}) async {
    final ch = _channel;
    final path = _connectionPath;
    final s = _session;
    _channel = null;
    _stub = null;
    _session = null;
    _connectionPath = null;
    if (s != null) {
      await s.close();
    }
    if (ch != null) {
      if (!silent) _log('connection closed (${path ?? "unknown"})');
      try {
        await ch.shutdown();
      } catch (_) {}
    }
  }

  /// Seeded from [envGrpcPort] so a foreign daemon named on the environment
  /// is still dialled where it lives — nothing updates this port in that case,
  /// because the status stream describes a daemon on this host and that one
  /// is somewhere else.
  int _tcpPort = envGrpcPort ?? kDefaultGrpcPort;

  /// The TCP port to dial when the Unix socket isn't used.
  ///
  /// Instance state, not a constant: a daemon this app spawned takes a port we
  /// allocated, and it changes across a restart. Resetting the channel is the
  /// point — without it the probe keeps pinging the dead port forever, because
  /// [_probe] short-circuits on the channel it already has.
  set tcpPort(int value) {
    if (value == _tcpPort) return;
    _log('gRPC TCP port $_tcpPort → $value, resetting channel');
    _tcpPort = value;
    unawaited(_resetChannel(silent: true));
  }

  /// Whether anything accepts on [path]. The file alone proves nothing: it
  /// outlives a daemon that was SIGKILLed or crashed. A refusal is immediate.
  static Future<bool> _unixSocketListening(String path) async {
    try {
      final probe = await Socket.connect(
        InternetAddress(path, type: InternetAddressType.unix),
        0,
        timeout: const Duration(seconds: 1),
      );
      probe.destroy();
      return true;
    } on SocketException {
      return false;
    }
  }

  /// Best-effort Unix socket path matching the daemon's bind location
  /// (`kwaai_cli::grpc_server::unix_socket_path` on the Rust side).
  static String get unixSocketPath =>
      '${KwaainetPaths.runDir}${Platform.pathSeparator}kwaai.sock';

  Future<void> close() async {
    _probeTimer?.cancel();
    _probeTimer = null;
    await _resetChannel(silent: true);
    await _stateController.close();
  }
}

final kwaaiRpcClientProvider = Provider<KwaaiRpcClient>((ref) {
  final client = KwaaiRpcClient();
  ref.onDispose(client.close);
  return client;
});

/// Live connection state — drives the main page's enable/disable.
final kwaaiRpcConnectionProvider = StreamProvider<RpcConnection>((ref) {
  return ref.watch(kwaaiRpcClientProvider).connectionState;
});
