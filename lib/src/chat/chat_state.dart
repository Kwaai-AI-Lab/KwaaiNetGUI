import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings.dart';
import 'chat_history.dart';
import 'chat_message.dart';
import 'conversation_cache_state.dart';
import 'generated/kwaai.pb.dart' as pb;
import 'inference_events_state.dart';
import 'kwaai_rpc_client.dart';
import 'session_client.dart';

void _log(String msg) {
  stderr.writeln('[chat] ${_elide(msg)}');
}

/// Keep log lines readable: long chat bodies get the middle elided so
/// you see the leading prompt and the tail of the response without
/// burying the console. Threshold sized for one-screen visibility.
String _elide(String s, {int maxLen = 240, int headTail = 110}) {
  final flat = s.replaceAll('\n', ' ');
  if (flat.length <= maxLen) return flat;
  final head = flat.substring(0, headTail);
  final tail = flat.substring(flat.length - headTail);
  return '$head … [${flat.length} chars] … $tail';
}

/// Transcript indices of the exchanges worth sending: a failed or empty
/// answer drops its question too, so turns always alternate.
List<int> _sendableExchanges(List<ChatMessage> prior) => [
  for (var i = 0; i + 1 < prior.length; i += 2)
    if (prior[i].role == 'user' &&
        prior[i + 1].role == 'assistant' &&
        prior[i + 1].error == null &&
        !prior[i + 1].streaming &&
        prior[i + 1].text.isNotEmpty)
      i,
];

/// Transcript index the context window starts at, moved on from [from] only
/// once more than [exchanges] follow it, to leave ceil([exchanges]/2).
int contextWindowStart(
  List<ChatMessage> prior, {
  int from = 0,
  int exchanges = defaultContextExchanges,
}) {
  if (from > prior.length) from = 0;
  from -= from % 2;
  final after = _sendableExchanges(prior).where((i) => i >= from).toList();
  final limit = exchanges < 0 ? 0 : exchanges;
  if (after.length <= limit) return from;
  final keep = (limit + 1) ~/ 2;
  return keep == 0 ? prior.length : after[after.length - keep];
}

/// The first sendable exchange, kept in every request like the system prompt:
/// it often holds the material the chat is about. None when no context is
/// sent at all ([exchanges] <= 0).
int? _pinnedExchange(List<ChatMessage> prior, int exchanges) {
  if (exchanges <= 0) return null;
  final sendable = _sendableExchanges(prior);
  return sendable.isEmpty ? null : sendable.first;
}

/// Transcript index above which some exchanges are no longer sent — the
/// window has moved past them, and only the pinned first one stays. Null
/// when nothing between the two has been dropped.
int? contextDroppedAbove(
  List<ChatMessage> prior, {
  int windowStart = 0,
  int exchanges = defaultContextExchanges,
}) {
  final pinned = _pinnedExchange(prior, exchanges);
  if (pinned == null) return null;
  final dropped = _sendableExchanges(prior)
      .any((i) => i > pinned && i < windowStart);
  return dropped ? windowStart : null;
}

/// The conversation to send for [prompt]: [systemPrompt] if any, the first
/// exchange (see [_pinnedExchange]), the sendable exchanges in the window
/// (see [contextWindowStart]), then [prompt].
List<pb.ChatTurn> conversationTurns(
  List<ChatMessage> prior,
  String prompt, {
  String systemPrompt = '',
  int exchanges = defaultContextExchanges,
  int windowStart = 0,
}) {
  final start = contextWindowStart(
    prior,
    from: windowStart,
    exchanges: exchanges,
  );
  final pinned = _pinnedExchange(prior, exchanges);
  return [
    if (systemPrompt.trim().isNotEmpty)
      pb.ChatTurn(role: 'system', content: systemPrompt),
    for (final i in _sendableExchanges(prior))
      if (i >= start || i == pinned) ...[
        pb.ChatTurn(role: 'user', content: prior[i].text),
        pb.ChatTurn(role: 'assistant', content: prior[i + 1].text),
      ],
    pb.ChatTurn(role: 'user', content: prompt),
  ];
}

/// Whether Send on an empty composer would continue the last reply.
bool canContinue(List<ChatMessage> messages) =>
    messages.length >= 2 &&
    messages[messages.length - 2].role == 'user' &&
    messages.last.continuable;

/// Which gRPC method drives a given transcript. Each path keeps its
/// own message history + in-flight subscription, so the main chat
/// (shard_run) and the Developer tab (generate) don't share state.
enum ChatPath {
  /// `kwaainet shard run` — distributed inference across the mesh.
  shardRun,

  /// `kwaainet generate` — single-node local inference.
  generateLocal,
}

/// Append-only transcript of messages for one [ChatPath]. Tokens
/// streamed from the daemon mutate the last (assistant) message in
/// place — `_bump()` triggers UI rebuilds without copying the list
/// per token.
class ChatTranscriptNotifier
    extends FamilyNotifier<List<ChatMessage>, ChatPath> {
  StreamSubscription<String>? _sub;
  StreamSubscription<SessionSlowNotice>? _slowSub;
  Timer? _bumpTimer;

  /// Daemon-side id of the in-flight operation, used to tell the daemon
  /// to stop generating. Null when nothing is in flight, or when the
  /// session was closed before the request went out.
  int? _operationId;

  ChatPath get _path => arg;

  /// Bumped when a send starts or is abandoned. A session opens before
  /// its request goes out, and cancelling the stream doesn't stop that, so
  /// late callbacks from an abandoned send check this and stand down.
  int _run = 0;

  /// When the in-flight answer was last saved; see [_saveEvery].
  DateTime _lastSave = DateTime.now();

  /// How often a streaming answer is saved, so quitting mid-reply keeps it.
  static const _saveEvery = Duration(seconds: 3);

  /// Only the main Chat tab keeps a history.
  bool get _keepsHistory => _path == ChatPath.shardRun;

  /// Sticky context-window start per conversation id ('' when it has none).
  final _windowStarts = <String, int>{};

  /// Where the on-screen conversation's last request started its window.
  int get windowStart =>
      _windowStarts[(_keepsHistory
              ? ref.read(activeConversationIdProvider)
              : null) ??
          ''] ??
      0;

  /// How long token arrivals are coalesced before the UI rebuilds.
  ///
  /// Assistant text renders as markdown, and each rebuild re-parses the
  /// whole message — so bumping per token makes the cost grow with the
  /// square of the response length and drops frames on long answers.
  /// At this interval the stream still reads as continuous to the eye
  /// while parses stay bounded at ~15/sec regardless of token rate.
  static const _bumpInterval = Duration(milliseconds: 66);

  @override
  List<ChatMessage> build(ChatPath arg) {
    ref.onDispose(() {
      _sub?.cancel();
      _slowSub?.cancel();
      _bumpTimer?.cancel();
    });
    // Screenshot aid, not a user feature: seed a canned transcript so
    // marketing captures don't depend on live inference.
    if (Platform.environment['KWAAINET_SEED_CHAT'] == '1') {
      return [
        ChatMessage(
          role: 'user',
          text: 'Tell me about the universe. Give me some bullet points.',
        ),
        ChatMessage(role: 'assistant', text: _seedAnswer),
      ];
    }
    return [];
  }

  static const _seedAnswer = '''
What a vast and fascinating topic! Here are some bullet points about the universe:

**The Big Picture:**

* The universe is estimated to be around 13.8 billion years old.
* It is thought to have begun as a single point, known as a singularity, and has been expanding ever since.
* The universe is still expanding, with galaxies moving away from each other at incredible speeds.

**The Structure of the Universe:**

* The universe is made up of:
\t+ **Ordinary matter** (about 5% of the universe): stars, planets, galaxies, etc.
\t+ **Dark matter** (about 27% of the universe): invisible, non-luminous matter that affects the motion of galaxies.
\t+ **Dark energy** (about 68% of the universe): a mysterious, invisible energy that drives the acceleration of the universe's expansion.
* The universe is divided into:
\t+ **Galaxies**: massive, gravitationally bound systems''';

  /// Tear down the slow-run notice. Called on every path that ends a run,
  /// so a "still working" bar can never outlive the work it describes.
  void _clearSlow() {
    _slowSub?.cancel();
    _slowSub = null;
    ref.read(chatSlowNoticeProvider(_path).notifier).state = null;
    _clearCacheDecision();
  }

  void _clearCacheDecision() {
    if (_path != ChatPath.shardRun) return;
    ref.read(chatCacheDecisionProvider.notifier).state = null;
  }

  /// Stop the panel's spinner on every path that ends a run; a run sent
  /// without events has no event stream to end it.
  void _endEventsRun() {
    if (_path == ChatPath.shardRun) {
      ref.read(inferenceEventsProvider.notifier).endRun();
    }
  }

  /// Send [prompt] and stream the response into a new assistant message.
  /// Returns when the stream completes.
  Future<void> send(String prompt) async {
    if (prompt.trim().isEmpty) return;
    if (_sub != null) return; // ignore overlapping sends
    _log('[${_path.name}] > $prompt');
    if (_keepsHistory && ref.read(activeConversationIdProvider) == null) {
      ref.read(activeConversationIdProvider.notifier).state = DateTime.now()
          .microsecondsSinceEpoch
          .toString();
    }
    final conversationId = _keepsHistory
        ? ref.read(activeConversationIdProvider)
        : null;
    final exchanges = ref.read(contextExchangesProvider);
    final firstTurn = _sendableExchanges(state).isEmpty;
    final windowStart = contextWindowStart(
      state,
      from: _windowStarts[conversationId ?? ''] ?? 0,
      exchanges: exchanges,
    );
    _windowStarts[conversationId ?? ''] = windowStart;
    final messages = conversationTurns(
      state,
      prompt,
      systemPrompt: ref.read(systemPromptProvider),
      exchanges: exchanges,
      windowStart: windowStart,
    );
    final user = ChatMessage(role: 'user', text: prompt);
    final assistant = ChatMessage(role: 'assistant', text: '', streaming: true);
    // A new turn supersedes any failed continue.
    for (final m in state) {
      m.continueError = null;
    }
    state = [...state, user, assistant];
    return _stream(
      prompt,
      messages,
      assistant,
      conversationId: conversationId,
      firstTurn: firstTurn,
    );
  }

  /// Carry on with the last reply where the token limit or Stop cut it
  /// off: the daemon gets it as an open assistant turn and the new tokens
  /// are appended to the same message. Same window and cache key as the
  /// turn it extends.
  Future<void> continueLast() async {
    if (_sub != null || _path != ChatPath.shardRun || !canContinue(state)) {
      return;
    }
    final assistant = state.last;
    final prompt = state[state.length - 2].text;
    final prior = state.sublist(0, state.length - 2);
    _log('[${_path.name}] > (continue)');
    final conversationId = _keepsHistory
        ? ref.read(activeConversationIdProvider)
        : null;
    final exchanges = ref.read(contextExchangesProvider);
    final messages = [
      ...conversationTurns(
        prior,
        prompt,
        systemPrompt: ref.read(systemPromptProvider),
        exchanges: exchanges,
        windowStart: contextWindowStart(
          prior,
          from: _windowStarts[conversationId ?? ''] ?? 0,
          exchanges: exchanges,
        ),
      ),
      pb.ChatTurn(role: 'assistant', content: assistant.text),
    ];
    final original = (
      text: assistant.text,
      finishReason: assistant.finishReason,
    );
    assistant
      ..streaming = true
      ..finishReason = null
      ..continueError = null;
    state = [...state];
    return _stream(
      prompt,
      messages,
      assistant,
      continueFinal: true,
      restoreOnError: original,
      conversationId: conversationId,
      firstTurn: _sendableExchanges(prior).isEmpty,
    );
  }

  /// Run one request and stream its tokens onto [assistant].
  Future<void> _stream(
    String prompt,
    List<pb.ChatTurn> messages,
    ChatMessage assistant, {
    bool continueFinal = false,
    ({String text, String? finishReason})? restoreOnError,
    String? conversationId,
    bool firstTurn = false,
  }) {
    _persist();
    _lastSave = DateTime.now();
    final client = ref.read(kwaaiRpcClientProvider);
    _operationId = null;
    final run = ++_run;
    void captureId(int? id) {
      if (run == _run) {
        _operationId = id;
      } else if (id != null) {
        unawaited(client.cancelOperation(id));
      }
    }

    // Only the distributed path has a route to narrate, and only ask the
    // daemon for the detail when the panel is actually open — producing it
    // is real work on its side.
    final wantEvents =
        _path == ChatPath.shardRun && ref.read(inferencePanelEnabledProvider);
    final eventsNotifier = ref.read(inferenceEventsProvider.notifier);
    // Every distributed run starts one, so a panel opened mid-run never
    // passes off the previous run's log as this one's.
    if (_path == ChatPath.shardRun) {
      eventsNotifier.startRun(eventsRequested: wantEvents);
    }

    // Slow-run notices. The subscription is kept so it can be torn down
    // with the run — the notice stream is broadcast and closes itself, but
    // a cancel drops us out before that.
    ref.read(chatSlowNoticeProvider(_path).notifier).state = null;
    void watchSlow(Stream<SessionSlowNotice> notices) {
      if (run != _run) return;
      _slowSub?.cancel();
      _slowSub = notices.listen((n) {
        ref.read(chatSlowNoticeProvider(_path).notifier).state = n;
      });
    }

    // Decision, maybe a fallback, then the final report just before Done.
    // Only reports before the first token are shown; only the last is kept.
    var cacheReports = 0;
    pb.ConversationCache? lastReport;
    void onCache(pb.ConversationCache report) {
      if (run != _run || conversationId == null) return;
      cacheReports++;
      lastReport = report;
      if (assistant.text.isEmpty) {
        ref.read(chatCacheDecisionProvider.notifier).state = CacheDecision(
          report,
          firstTurn: firstTurn,
        );
      }
    }

    final stream = switch (_path) {
      ChatPath.shardRun => client.chatStreamCancellable(
        prompt,
        onOperationId: captureId,
        onEvents: wantEvents
            ? (events) {
                if (run == _run) eventsNotifier.ingest(events);
              }
            : null,
        onSlow: watchSlow,
        onFinish: (reason) {
          if (run == _run) assistant.finishReason = reason;
        },
        messages: messages,
        continueFinal: continueFinal,
        conversationId: conversationId,
        onCache: onCache,
      ),
      ChatPath.generateLocal => client.generateLocalCancellable(
        prompt,
        onOperationId: captureId,
        onSlow: watchSlow,
      ),
    };
    final completer = Completer<void>();
    _sub = stream.listen(
      (token) {
        if (assistant.text.isEmpty) _clearCacheDecision();
        // The answer is visibly arriving; the watchdog stops ticking here,
        // so the last notice would otherwise stay up until the run ends.
        if (_slowSub != null) _clearSlow();
        assistant.text += token;
        _bumpThrottled();
        if (DateTime.now().difference(_lastSave) >= _saveEvery) {
          _lastSave = DateTime.now();
          _persist();
        }
      },
      onError: (e, _) {
        // Log any tokens that streamed in before the error too — without
        // this you can't tell from the log whether the daemon produced
        // a partial response or failed before emitting anything.
        if (assistant.text.isNotEmpty) {
          _log('[${_path.name}] < (partial) ${assistant.text}');
        }
        _log('[${_path.name}] < [error] $e');
        // Preserve the structured (code, message) when it's a
        // SessionOpError; fall back to a 0/UNKNOWN with the toString
        // for any other thrown type (transport hiccups, asserts, etc).
        //
        // A user-requested stop never lands here: [cancel] drops the
        // subscription synchronously, so the daemon's CANCELLED
        // acknowledgement is delivered to a dead subscription and this
        // handler is not called. That's what keeps a deliberate stop
        // from raising the error bar. An *unsolicited* CANCELLED (the
        // daemon aborting on its own, subscription still live) does
        // arrive here and is surfaced normally, which is correct.
        final error = e is SessionOpError
            ? ChatError(code: e.code, message: e.message)
            : ChatError(code: 0, message: e.toString());
        // A failed continue leaves the reply as it was — text, finish
        // reason and its place in the context — and reports on the side.
        if (restoreOnError case (:final text, :final finishReason)) {
          assistant
            ..text = text
            ..finishReason = finishReason
            ..continueError = error;
        } else {
          assistant.error = error;
        }
        assistant.streaming = false;
        _forgetCache(conversationId);
        _flushBump();
        _clearSlow();
        _endEventsRun();
        _persist();
        _sub = null;
        _operationId = null;
        if (!completer.isCompleted) completer.complete();
      },
      onDone: () {
        _log('[${_path.name}] < ${assistant.text}');
        final last = lastReport;
        if (conversationId != null && last != null && cacheReports >= 2) {
          ref
              .read(conversationCacheProvider.notifier)
              .record(conversationId, last);
        } else {
          _forgetCache(conversationId);
        }
        assistant.streaming = false;
        _flushBump();
        _clearSlow();
        _endEventsRun();
        _persist();
        _sub = null;
        // Stream finished on its own: there is nothing left to cancel,
        // so drop the id to keep a later stop from targeting a
        // completed (or recycled) operation.
        _operationId = null;
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );
    return completer.future;
  }

  /// Stop the in-flight response.
  ///
  /// Tells the daemon to abort the operation *and* tears the local
  /// stream down. The daemon-side Cancel is what actually stops
  /// generation — dropping only the subscription would leave it
  /// producing tokens into a channel nobody reads, burning local and
  /// mesh capacity until it hit the token cap.
  ///
  /// Local teardown does not wait on the daemon: the UI stops
  /// immediately, and the Cancel frame is best-effort.
  void cancel() {
    _run++;
    if (_sub != null) _forgetCache(ref.read(activeConversationIdProvider));
    final opId = _operationId;
    if (opId != null) {
      _log('[${_path.name}] stopping op $opId');
      unawaited(ref.read(kwaaiRpcClientProvider).cancelOperation(opId));
      _operationId = null;
    }
    _sub?.cancel();
    _sub = null;
    if (state.isNotEmpty && state.last.streaming) {
      state.last
        ..streaming = false
        ..finishReason = ChatMessage.stopped;
    }
    // Unconditional: a pending bump must be cleared even when the last
    // message wasn't mid-stream, so it can't fire after teardown.
    _flushBump();
    _clearSlow();
    _endEventsRun();
    _persist();
  }

  /// Drop the transcript and abort any in-flight stream. Backs the
  /// composer's "new chat" affordance — the next [send] starts a
  /// fresh conversation from the daemon's perspective too, since the
  /// daemon keeps none: context is only what [send] replays. The old
  /// conversation stays in the history.
  void newChat() {
    _abandon();
    state = [];
    _windowStarts.remove('');
    if (_keepsHistory) {
      ref.read(activeConversationIdProvider.notifier).state = null;
    }
    _resetEvents();
  }

  /// Show saved conversation [id] in place of the current one.
  void open(String id) {
    if (!_keepsHistory || ref.read(activeConversationIdProvider) == id) return;
    final saved = ref.read(chatHistoryProvider.notifier).byId(id);
    if (saved == null) return;
    _abandon();
    _windowStarts[id] ??= saved.windowStart;
    state = [for (final m in saved.messages) m.snapshot()];
    ref.read(activeConversationIdProvider.notifier).state = id;
    _resetEvents();
  }

  /// Delete saved conversation [id], leaving it first if it is on screen.
  void deleteConversation(String id) {
    if (!_keepsHistory) return;
    if (ref.read(activeConversationIdProvider) == id) {
      _abandon(persist: false);
      state = [];
      ref.read(activeConversationIdProvider.notifier).state = null;
      _resetEvents();
    }
    _windowStarts.remove(id);
    _forgetCache(id);
    ref.read(chatHistoryProvider.notifier).remove(id);
  }

  /// Stop whatever is in flight before the transcript is swapped out.
  void _abandon({bool persist = true}) {
    _run++;
    // Same reasoning as [cancel]: abandoning the transcript must also
    // stop the daemon, or a discarded response keeps generating.
    final opId = _operationId;
    if (opId != null) {
      unawaited(ref.read(kwaaiRpcClientProvider).cancelOperation(opId));
      _operationId = null;
    }
    final wasLive = _sub != null;
    if (wasLive) _forgetCache(ref.read(activeConversationIdProvider));
    _sub?.cancel();
    _sub = null;
    // Drop any pending rebuild before swapping — otherwise it fires
    // against the new transcript a frame later.
    _bumpTimer?.cancel();
    _bumpTimer = null;
    _clearSlow();
    // Leaving mid-reply is a stop: keep it continuable when switched back.
    if (wasLive && state.isNotEmpty) {
      state.last
        ..streaming = false
        ..finishReason = ChatMessage.stopped;
    }
    // Save the partial answer; an idle transcript is already saved.
    if (wasLive && persist) _persist();
  }

  /// The panel describes the transcript being discarded, so clear it too
  /// rather than leaving a finished run's route on screen.
  void _resetEvents() {
    if (_path == ChatPath.shardRun) {
      ref.read(inferenceEventsProvider.notifier).reset();
    }
  }

  /// Save the transcript under the active conversation id.
  void _persist() {
    if (!_keepsHistory || state.isEmpty) return;
    final id = ref.read(activeConversationIdProvider);
    if (id == null) return;
    ref
        .read(chatHistoryProvider.notifier)
        .upsert(
          ChatConversation(
            id: id,
            updatedAt: DateTime.now(),
            messages: [for (final m in state) m.snapshot()],
            windowStart: _windowStarts[id] ?? 0,
          ),
        );
  }

  /// A cancelled or failed run leaves the daemon's cache state unknown.
  void _forgetCache(String? conversationId) {
    if (!_keepsHistory || conversationId == null) return;
    ref.read(conversationCacheProvider.notifier).forget(conversationId);
  }

  /// Trigger a rebuild without changing the list reference — copying
  /// the list is cheap and only happens on each token tick.
  void _bump() => state = List.of(state);

  /// Coalescing [_bump] for the token-arrival path.
  ///
  /// The first token of a quiet period renders immediately (so the
  /// response starts appearing with no perceptible lag) and any further
  /// tokens inside the window collapse into a single trailing rebuild.
  void _bumpThrottled() {
    if (_bumpTimer != null) return; // a rebuild is already pending
    _bump();
    _bumpTimer = Timer(_bumpInterval, () {
      _bumpTimer = null;
      // Only needed if tokens actually arrived during the window; a
      // redundant bump is cheap, and skipping it would risk dropping
      // the tail of a burst.
      _bump();
    });
  }

  /// Cancel any pending throttled rebuild and render current text now.
  /// Every terminal path (done, error, cancel) must call this — otherwise
  /// the last tokens of a response stay stuck in the pending window.
  void _flushBump() {
    _bumpTimer?.cancel();
    _bumpTimer = null;
    _bump();
  }
}

final chatTranscriptProvider =
    NotifierProvider.family<
      ChatTranscriptNotifier,
      List<ChatMessage>,
      ChatPath
    >(ChatTranscriptNotifier.new);

/// True when there's an in-flight assistant stream on the given path.
final chatStreamingProvider = Provider.family<bool, ChatPath>((ref, path) {
  final msgs = ref.watch(chatTranscriptProvider(path));
  return msgs.isNotEmpty && msgs.last.streaming;
});

/// Set while the in-flight run is slow to produce its first token, null
/// otherwise.
///
/// Deliberately separate from [ChatMessage.error]: this is not a failure and
/// must not render as one. Distributed prefill takes as long as it takes,
/// and the only decision to be made — keep waiting or stop — is the user's.
final chatSlowNoticeProvider =
    StateProvider.family<SessionSlowNotice?, ChatPath>((_, _) => null);
