// This is a generated file - do not edit.
//
// Generated from kwaai.proto.

// @dart = 3.3

// ignore_for_file: annotate_overrides, camel_case_types, comment_references
// ignore_for_file: constant_identifier_names
// ignore_for_file: curly_braces_in_flow_control_structures
// ignore_for_file: deprecated_member_use_from_same_package, library_prefixes
// ignore_for_file: non_constant_identifier_names, prefer_relative_imports

import 'dart:core' as $core;

import 'package:protobuf/protobuf.dart' as $pb;

/// Why a NetworkUpdate was sent.
///
/// Without this a client cannot tell a routine sample from a genuine
/// event, and would have to infer it by diffing successive snapshots.
class UpdateReason extends $pb.ProtobufEnum {
  /// The refresh timer fired and something changed, or this is the
  /// single update of a one-shot request.
  static const UpdateReason UPDATE_REASON_TICK =
      UpdateReason._(0, _omitEnumNames ? '' : 'UPDATE_REASON_TICK');

  /// Reachability, relay use, or announceability moved. Sent
  /// immediately rather than on the next tick boundary.
  static const UpdateReason UPDATE_REASON_REACHABILITY =
      UpdateReason._(1, _omitEnumNames ? '' : 'UPDATE_REASON_REACHABILITY');

  /// The connected-peer or routing set changed since the last update.
  static const UpdateReason UPDATE_REASON_PEERS =
      UpdateReason._(2, _omitEnumNames ? '' : 'UPDATE_REASON_PEERS');

  /// Nothing changed. Sent periodically so a client can distinguish a
  /// quiet network from a stalled feed.
  static const UpdateReason UPDATE_REASON_HEARTBEAT =
      UpdateReason._(3, _omitEnumNames ? '' : 'UPDATE_REASON_HEARTBEAT');

  static const $core.List<UpdateReason> values = <UpdateReason>[
    UPDATE_REASON_TICK,
    UPDATE_REASON_REACHABILITY,
    UPDATE_REASON_PEERS,
    UPDATE_REASON_HEARTBEAT,
  ];

  static final $core.List<UpdateReason?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static UpdateReason? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const UpdateReason._(super.value, super.name);
}

/// How a connection reaches the peer.
class PeerConnKind extends $pb.ProtobufEnum {
  /// A plain transport address — directly dialable.
  static const PeerConnKind PEER_CONN_KIND_DIRECT =
      PeerConnKind._(0, _omitEnumNames ? '' : 'PEER_CONN_KIND_DIRECT');

  /// The path runs through a circuit relay.
  static const PeerConnKind PEER_CONN_KIND_RELAY =
      PeerConnKind._(1, _omitEnumNames ? '' : 'PEER_CONN_KIND_RELAY');

  static const $core.List<PeerConnKind> values = <PeerConnKind>[
    PEER_CONN_KIND_DIRECT,
    PEER_CONN_KIND_RELAY,
  ];

  static final $core.List<PeerConnKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 1);
  static PeerConnKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const PeerConnKind._(super.value, super.name);
}

/// A peer's DHT participation, as reported by identify.
///
/// Three states, not a bool: identify completes shortly *after* the
/// connection establishes, so a freshly-connected peer has no protocol
/// list yet. UNKNOWN keeps that gap honest — a client filtering on this
/// would otherwise blink rows in and out as connections settle.
class DhtRole extends $pb.ProtobufEnum {
  /// Identify has not reported this peer's protocols yet.
  static const DhtRole DHT_ROLE_UNKNOWN =
      DhtRole._(0, _omitEnumNames ? '' : 'DHT_ROLE_UNKNOWN');

  /// Advertises kad: a routing hop that can store records and be
  /// returned as a lookup result.
  static const DhtRole DHT_ROLE_SERVER =
      DhtRole._(1, _omitEnumNames ? '' : 'DHT_ROLE_SERVER');

  /// Identify completed and kad was absent. Queries the DHT without
  /// serving it. Common and permanent — every hivemind/Python process
  /// proxies through such a peer, and rust-libp2p nodes sit in this
  /// mode until reachability resolves.
  static const DhtRole DHT_ROLE_CLIENT =
      DhtRole._(2, _omitEnumNames ? '' : 'DHT_ROLE_CLIENT');

  static const $core.List<DhtRole> values = <DhtRole>[
    DHT_ROLE_UNKNOWN,
    DHT_ROLE_SERVER,
    DHT_ROLE_CLIENT,
  ];

  static final $core.List<DhtRole?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static DhtRole? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const DhtRole._(super.value, super.name);
}

/// Kad's view of a routing entry's liveness.
///
/// Distinct from `RoutingPeer.connected` — see the field. UNSPECIFIED is
/// reserved for a daemon predating the field rather than a third real
/// state: kad itself has only the two.
class KadStatus extends $pb.ProtobufEnum {
  static const KadStatus KAD_STATUS_UNSPECIFIED =
      KadStatus._(0, _omitEnumNames ? '' : 'KAD_STATUS_UNSPECIFIED');
  static const KadStatus KAD_STATUS_CONNECTED =
      KadStatus._(1, _omitEnumNames ? '' : 'KAD_STATUS_CONNECTED');
  static const KadStatus KAD_STATUS_DISCONNECTED =
      KadStatus._(2, _omitEnumNames ? '' : 'KAD_STATUS_DISCONNECTED');

  static const $core.List<KadStatus> values = <KadStatus>[
    KAD_STATUS_UNSPECIFIED,
    KAD_STATUS_CONNECTED,
    KAD_STATUS_DISCONNECTED,
  ];

  static final $core.List<KadStatus?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static KadStatus? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const KadStatus._(super.value, super.name);
}

/// Whether a discovered node answered a storage RPC.
///
/// Reachability is a property of *this* node's route to the peer, not of
/// the peer itself: a node behind a NAT that we cannot traverse is
/// unreachable from here and fine from elsewhere.
class StorageReachability extends $pb.ProtobufEnum {
  /// Not probed yet. Every peer holds this in the first update of a
  /// round, and keeps it for the whole round when `skip_probes` is set.
  static const StorageReachability STORAGE_REACHABILITY_UNKNOWN =
      StorageReachability._(
          0, _omitEnumNames ? '' : 'STORAGE_REACHABILITY_UNKNOWN');

  /// Answered a /kwaai/storage/1.0.0 health RPC. `capacity_gb_free`
  /// and `tenant_count` on this peer are live values from that reply.
  static const StorageReachability STORAGE_REACHABILITY_REACHABLE =
      StorageReachability._(
          1, _omitEnumNames ? '' : 'STORAGE_REACHABILITY_REACHABLE');

  /// Advertised in the DHT but did not answer — offline, or running a
  /// build without the storage protocol.
  static const StorageReachability STORAGE_REACHABILITY_UNREACHABLE =
      StorageReachability._(
          2, _omitEnumNames ? '' : 'STORAGE_REACHABILITY_UNREACHABLE');

  static const $core.List<StorageReachability> values = <StorageReachability>[
    STORAGE_REACHABILITY_UNKNOWN,
    STORAGE_REACHABILITY_REACHABLE,
    STORAGE_REACHABILITY_UNREACHABLE,
  ];

  static final $core.List<StorageReachability?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static StorageReachability? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const StorageReachability._(super.value, super.name);
}

/// What stage of a distributed run an InferenceEvent describes.
///
/// Open enum: a client that does not recognise a value must render the
/// event's `message` generically rather than dropping it, so a newer
/// daemon's added phases stay legible on an older client.
class InferencePhase extends $pb.ProtobufEnum {
  static const InferencePhase INFERENCE_PHASE_UNSPECIFIED =
      InferencePhase._(0, _omitEnumNames ? '' : 'INFERENCE_PHASE_UNSPECIFIED');

  /// Run accepted; model / dht_prefix / total_blocks resolved.
  /// Sets: model, dht_prefix, total_blocks.
  static const InferencePhase INFERENCE_PHASE_RESOLVED =
      InferencePhase._(1, _omitEnumNames ? '' : 'INFERENCE_PHASE_RESOLVED');

  /// A DHT discovery round is starting. Sets: attempt, dht_prefix.
  static const InferencePhase INFERENCE_PHASE_DISCOVERY_START =
      InferencePhase._(
          2, _omitEnumNames ? '' : 'INFERENCE_PHASE_DISCOVERY_START');

  /// A discovery round returned. Sets: attempt, peer_count,
  /// covered_blocks, total_blocks. peer_count == 0 means the round
  /// found nothing and another attempt follows, up to the 30s cap.
  static const InferencePhase INFERENCE_PHASE_DISCOVERY_RESULT =
      InferencePhase._(
          3, _omitEnumNames ? '' : 'INFERENCE_PHASE_DISCOVERY_RESULT');

  /// The chain came from a saved circuit rather than the DHT.
  /// Sets: circuit_id, peer_count.
  static const InferencePhase INFERENCE_PHASE_CIRCUIT_LOADED = InferencePhase._(
      4, _omitEnumNames ? '' : 'INFERENCE_PHASE_CIRCUIT_LOADED');

  /// The route for this run was pinned. Sets: hops (ordered, gapless,
  /// covering [0, total_blocks)) and total_blocks. Re-emitted after a
  /// rebuild with `attempt` incremented.
  static const InferencePhase INFERENCE_PHASE_CHAIN_PINNED =
      InferencePhase._(5, _omitEnumNames ? '' : 'INFERENCE_PHASE_CHAIN_PINNED');

  /// A best-effort dial of a chain member is about to be attempted,
  /// answered later by a PEER_DIAL for the same peer. Announced up
  /// front because the dial can take tens of seconds to time out,
  /// during which a result-only event would leave a client unable to
  /// say who is being waited on. Sets: peer_id, peer_name, is_self.
  static const InferencePhase INFERENCE_PHASE_PEER_DIAL_START =
      InferencePhase._(
          13, _omitEnumNames ? '' : 'INFERENCE_PHASE_PEER_DIAL_START');

  /// The dial's result. Sets: peer_id, peer_name, ok, and (since
  /// PEER_DIAL_START was added) duration_ms.
  static const InferencePhase INFERENCE_PHASE_PEER_DIAL =
      InferencePhase._(6, _omitEnumNames ? '' : 'INFERENCE_PHASE_PEER_DIAL');

  /// A hop is being dispatched: the coordinator is sending this
  /// token's activations to the peer serving [block_start, block_end).
  /// Sets: peer_id, peer_name, block_start, block_end, is_self,
  /// token_index, is_prefill, candidate_index.
  static const InferencePhase INFERENCE_PHASE_HOP_START =
      InferencePhase._(7, _omitEnumNames ? '' : 'INFERENCE_PHASE_HOP_START');

  /// The hop returned its activations (or, from the last hop, logits).
  /// Sets everything HOP_START does, plus duration_ms.
  static const InferencePhase INFERENCE_PHASE_HOP_OK =
      InferencePhase._(8, _omitEnumNames ? '' : 'INFERENCE_PHASE_HOP_OK');

  /// A hop failed. Sets everything HOP_START does, plus duration_ms,
  /// message (the error) and failure. Followed by a HOP_START for the
  /// next candidate at the same block_start; when none is left, by
  /// PATH_REBUILD, or by the operation's Error if this token's one
  /// rebuild was already spent.
  static const InferencePhase INFERENCE_PHASE_HOP_FAILED =
      InferencePhase._(9, _omitEnumNames ? '' : 'INFERENCE_PHASE_HOP_FAILED');

  /// No candidate could serve block_start, so the path is being rebuilt
  /// and the token retried once. Usually follows HOP_FAILED, but comes
  /// alone when no peer covered block_start at all. The KV cache is
  /// lost, so output may degrade. Sets: block_start, message, attempt,
  /// token_index, is_prefill, session_id, seq_pos.
  static const InferencePhase INFERENCE_PHASE_PATH_REBUILD = InferencePhase._(
      10, _omitEnumNames ? '' : 'INFERENCE_PHASE_PATH_REBUILD');

  /// A token was sampled from the logits the last hop returned —
  /// generation is autoregressive, so every token costs one full pass
  /// through the chain, and this closes that pass. Sets: token_index,
  /// is_prefill, duration_ms (wall time for the whole pass).
  static const InferencePhase INFERENCE_PHASE_TOKEN_SAMPLED = InferencePhase._(
      11, _omitEnumNames ? '' : 'INFERENCE_PHASE_TOKEN_SAMPLED');

  /// Generation finished. Sets: token_index (total generated),
  /// duration_ms (whole run), message (the stop reason) and
  /// dropped_events. Never itself dropped.
  static const InferencePhase INFERENCE_PHASE_COMPLETE =
      InferencePhase._(12, _omitEnumNames ? '' : 'INFERENCE_PHASE_COMPLETE');

  static const $core.List<InferencePhase> values = <InferencePhase>[
    INFERENCE_PHASE_UNSPECIFIED,
    INFERENCE_PHASE_RESOLVED,
    INFERENCE_PHASE_DISCOVERY_START,
    INFERENCE_PHASE_DISCOVERY_RESULT,
    INFERENCE_PHASE_CIRCUIT_LOADED,
    INFERENCE_PHASE_CHAIN_PINNED,
    INFERENCE_PHASE_PEER_DIAL_START,
    INFERENCE_PHASE_PEER_DIAL,
    INFERENCE_PHASE_HOP_START,
    INFERENCE_PHASE_HOP_OK,
    INFERENCE_PHASE_HOP_FAILED,
    INFERENCE_PHASE_PATH_REBUILD,
    INFERENCE_PHASE_TOKEN_SAMPLED,
    INFERENCE_PHASE_COMPLETE,
  ];

  static final $core.List<InferencePhase?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 13);
  static InferencePhase? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const InferencePhase._(super.value, super.name);
}

/// Why a hop failed, which decides whether the peer stays eligible for
/// the rest of the run.
class HopFailure extends $pb.ProtobufEnum {
  static const HopFailure HOP_FAILURE_UNSPECIFIED =
      HopFailure._(0, _omitEnumNames ? '' : 'HOP_FAILURE_UNSPECIFIED');

  /// The peer answered but has no inference handler registered
  /// ("protocols not supported"). Blacklisted for this run.
  static const HopFailure HOP_FAILURE_NO_HANDLER =
      HopFailure._(1, _omitEnumNames ? '' : 'HOP_FAILURE_NO_HANDLER');

  /// Stream reset, early eof, or connection closed. NOT blacklisted:
  /// the peer may recover and is retried on the next token.
  static const HopFailure HOP_FAILURE_TRANSIENT =
      HopFailure._(2, _omitEnumNames ? '' : 'HOP_FAILURE_TRANSIENT');

  /// Exceeded the per-hop deadline. Blacklisted for this run.
  static const HopFailure HOP_FAILURE_TIMEOUT =
      HopFailure._(3, _omitEnumNames ? '' : 'HOP_FAILURE_TIMEOUT');

  /// Anything else. Blacklisted for this run.
  static const HopFailure HOP_FAILURE_OTHER =
      HopFailure._(4, _omitEnumNames ? '' : 'HOP_FAILURE_OTHER');

  /// The peer no longer holds the session state expected of it
  /// (KV_MISS / KV_MISMATCH). NOT blacklisted: a fresh prefill cures it.
  static const HopFailure HOP_FAILURE_KV_STALE =
      HopFailure._(5, _omitEnumNames ? '' : 'HOP_FAILURE_KV_STALE');

  static const $core.List<HopFailure> values = <HopFailure>[
    HOP_FAILURE_UNSPECIFIED,
    HOP_FAILURE_NO_HANDLER,
    HOP_FAILURE_TRANSIENT,
    HOP_FAILURE_TIMEOUT,
    HOP_FAILURE_OTHER,
    HOP_FAILURE_KV_STALE,
  ];

  static final $core.List<HopFailure?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 5);
  static HopFailure? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const HopFailure._(super.value, super.name);
}

class DhtRecordKind extends $pb.ProtobufEnum {
  static const DhtRecordKind DHT_RECORD_KIND_UNSPECIFIED =
      DhtRecordKind._(0, _omitEnumNames ? '' : 'DHT_RECORD_KIND_UNSPECIFIED');
  static const DhtRecordKind DHT_RECORD_KIND_REGULAR =
      DhtRecordKind._(1, _omitEnumNames ? '' : 'DHT_RECORD_KIND_REGULAR');
  static const DhtRecordKind DHT_RECORD_KIND_DICTIONARY =
      DhtRecordKind._(2, _omitEnumNames ? '' : 'DHT_RECORD_KIND_DICTIONARY');

  static const $core.List<DhtRecordKind> values = <DhtRecordKind>[
    DHT_RECORD_KIND_UNSPECIFIED,
    DHT_RECORD_KIND_REGULAR,
    DHT_RECORD_KIND_DICTIONARY,
  ];

  static final $core.List<DhtRecordKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static DhtRecordKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const DhtRecordKind._(super.value, super.name);
}

class MediaKind extends $pb.ProtobufEnum {
  static const MediaKind MEDIA_KIND_UNSPECIFIED =
      MediaKind._(0, _omitEnumNames ? '' : 'MEDIA_KIND_UNSPECIFIED');
  static const MediaKind MEDIA_KIND_AUDIO =
      MediaKind._(1, _omitEnumNames ? '' : 'MEDIA_KIND_AUDIO');
  static const MediaKind MEDIA_KIND_VIDEO =
      MediaKind._(2, _omitEnumNames ? '' : 'MEDIA_KIND_VIDEO');

  static const $core.List<MediaKind> values = <MediaKind>[
    MEDIA_KIND_UNSPECIFIED,
    MEDIA_KIND_AUDIO,
    MEDIA_KIND_VIDEO,
  ];

  static final $core.List<MediaKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 2);
  static MediaKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const MediaKind._(super.value, super.name);
}

class MediaFormat extends $pb.ProtobufEnum {
  static const MediaFormat MEDIA_FORMAT_UNSPECIFIED =
      MediaFormat._(0, _omitEnumNames ? '' : 'MEDIA_FORMAT_UNSPECIFIED');

  /// Interleaved signed 16-bit little-endian.
  static const MediaFormat MEDIA_FORMAT_PCM_S16LE =
      MediaFormat._(1, _omitEnumNames ? '' : 'MEDIA_FORMAT_PCM_S16LE');

  static const $core.List<MediaFormat> values = <MediaFormat>[
    MEDIA_FORMAT_UNSPECIFIED,
    MEDIA_FORMAT_PCM_S16LE,
  ];

  static final $core.List<MediaFormat?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 1);
  static MediaFormat? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const MediaFormat._(super.value, super.name);
}

class MediaEventKind extends $pb.ProtobufEnum {
  static const MediaEventKind MEDIA_EVENT_UNSPECIFIED =
      MediaEventKind._(0, _omitEnumNames ? '' : 'MEDIA_EVENT_UNSPECIFIED');
  static const MediaEventKind SPEECH_START =
      MediaEventKind._(1, _omitEnumNames ? '' : 'SPEECH_START');

  /// Best guess so far at the utterance in progress; replaced by later events.
  static const MediaEventKind PARTIAL =
      MediaEventKind._(2, _omitEnumNames ? '' : 'PARTIAL');
  static const MediaEventKind SPEECH_END =
      MediaEventKind._(3, _omitEnumNames ? '' : 'SPEECH_END');

  /// The utterance's transcript; follows its SPEECH_END.
  static const MediaEventKind FINAL =
      MediaEventKind._(4, _omitEnumNames ? '' : 'FINAL');

  /// TTS: the media_chunks that follow speak `text`.
  static const MediaEventKind SEGMENT_START =
      MediaEventKind._(5, _omitEnumNames ? '' : 'SEGMENT_START');

  /// Model download: `done` of `total` bytes of file `text`.
  static const MediaEventKind MODEL_PROGRESS =
      MediaEventKind._(6, _omitEnumNames ? '' : 'MODEL_PROGRESS');

  static const $core.List<MediaEventKind> values = <MediaEventKind>[
    MEDIA_EVENT_UNSPECIFIED,
    SPEECH_START,
    PARTIAL,
    SPEECH_END,
    FINAL,
    SEGMENT_START,
    MODEL_PROGRESS,
  ];

  static final $core.List<MediaEventKind?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 6);
  static MediaEventKind? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const MediaEventKind._(super.value, super.name);
}

class ConversationCache_State extends $pb.ProtobufEnum {
  /// Nothing cached for this conversation (first turn, an older
  /// peer on the route, or a daemon restart).
  static const ConversationCache_State NONE =
      ConversationCache_State._(0, _omitEnumNames ? '' : 'NONE');

  /// The whole cached session was reused.
  static const ConversationCache_State HIT =
      ConversationCache_State._(1, _omitEnumNames ? '' : 'HIT');

  /// The session was rewound to a shorter cached prefix and reused.
  static const ConversationCache_State PARTIAL =
      ConversationCache_State._(2, _omitEnumNames ? '' : 'PARTIAL');

  /// A cached session existed but could not be used; see miss_reason.
  static const ConversationCache_State MISS =
      ConversationCache_State._(3, _omitEnumNames ? '' : 'MISS');

  /// The cached session had likely expired on some hop.
  static const ConversationCache_State EXPIRED =
      ConversationCache_State._(4, _omitEnumNames ? '' : 'EXPIRED');

  static const $core.List<ConversationCache_State> values =
      <ConversationCache_State>[
    NONE,
    HIT,
    PARTIAL,
    MISS,
    EXPIRED,
  ];

  static final $core.List<ConversationCache_State?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 4);
  static ConversationCache_State? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const ConversationCache_State._(super.value, super.name);
}

class Error_Code extends $pb.ProtobufEnum {
  static const Error_Code UNKNOWN =
      Error_Code._(0, _omitEnumNames ? '' : 'UNKNOWN');
  static const Error_Code INVALID_ARGUMENT =
      Error_Code._(1, _omitEnumNames ? '' : 'INVALID_ARGUMENT');
  static const Error_Code NOT_FOUND =
      Error_Code._(2, _omitEnumNames ? '' : 'NOT_FOUND');
  static const Error_Code UNAVAILABLE =
      Error_Code._(3, _omitEnumNames ? '' : 'UNAVAILABLE');
  static const Error_Code CANCELLED =
      Error_Code._(4, _omitEnumNames ? '' : 'CANCELLED');
  static const Error_Code INTERNAL =
      Error_Code._(5, _omitEnumNames ? '' : 'INTERNAL');
  static const Error_Code UNIMPLEMENTED =
      Error_Code._(6, _omitEnumNames ? '' : 'UNIMPLEMENTED');

  /// The DHT had no peers serving this model at all. Often
  /// transient at startup before discovery completes; sometimes
  /// permanent if the model isn't being served by anyone on the
  /// network.
  static const Error_Code NO_PEERS_FOR_MODEL =
      Error_Code._(7, _omitEnumNames ? '' : 'NO_PEERS_FOR_MODEL');

  /// Peers exist but they don't collectively cover every block
  /// of the model — the dispatcher can't build a full chain.
  static const Error_Code INSUFFICIENT_COVERAGE =
      Error_Code._(8, _omitEnumNames ? '' : 'INSUFFICIENT_COVERAGE');

  /// A chain was built but every candidate for at least one
  /// position failed mid-inference (most peers don't actually
  /// have a working inference handler).
  static const Error_Code ALL_CANDIDATES_FAILED =
      Error_Code._(9, _omitEnumNames ? '' : 'ALL_CANDIDATES_FAILED');

  /// The local InferenceEngine couldn't load the requested
  /// model (HF download error, Ollama blob missing, OOM, etc.).
  /// Only emitted by the `generate` path, not `shard_run`.
  static const Error_Code MODEL_LOAD_FAILED =
      Error_Code._(10, _omitEnumNames ? '' : 'MODEL_LOAD_FAILED');

  static const $core.List<Error_Code> values = <Error_Code>[
    UNKNOWN,
    INVALID_ARGUMENT,
    NOT_FOUND,
    UNAVAILABLE,
    CANCELLED,
    INTERNAL,
    UNIMPLEMENTED,
    NO_PEERS_FOR_MODEL,
    INSUFFICIENT_COVERAGE,
    ALL_CANDIDATES_FAILED,
    MODEL_LOAD_FAILED,
  ];

  static final $core.List<Error_Code?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 10);
  static Error_Code? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const Error_Code._(super.value, super.name);
}

class RagProgress_RagPhase extends $pb.ProtobufEnum {
  static const RagProgress_RagPhase RAG_PHASE_UNSPECIFIED =
      RagProgress_RagPhase._(0, _omitEnumNames ? '' : 'RAG_PHASE_UNSPECIFIED');

  /// Receiving the document. done/total count bytes. Sent once per
  /// piece, after it is written: each acknowledges one piece of the
  /// 8-piece window (see RagIngestData). A client that does not read
  /// these for 60 s fails the ingest.
  static const RagProgress_RagPhase RAG_PHASE_RECEIVING =
      RagProgress_RagPhase._(1, _omitEnumNames ? '' : 'RAG_PHASE_RECEIVING');

  /// Decoding the document into plain text. done/total are both 0:
  /// this phase is a single indivisible step.
  static const RagProgress_RagPhase RAG_PHASE_EXTRACTING =
      RagProgress_RagPhase._(2, _omitEnumNames ? '' : 'RAG_PHASE_EXTRACTING');

  /// Chunking, embedding and storing. done/total count chunks.
  static const RagProgress_RagPhase RAG_PHASE_EMBEDDING =
      RagProgress_RagPhase._(3, _omitEnumNames ? '' : 'RAG_PHASE_EMBEDDING');

  static const $core.List<RagProgress_RagPhase> values = <RagProgress_RagPhase>[
    RAG_PHASE_UNSPECIFIED,
    RAG_PHASE_RECEIVING,
    RAG_PHASE_EXTRACTING,
    RAG_PHASE_EMBEDDING,
  ];

  static final $core.List<RagProgress_RagPhase?> _byValue =
      $pb.ProtobufEnum.$_initByValueList(values, 3);
  static RagProgress_RagPhase? valueOf($core.int value) =>
      value < 0 || value >= _byValue.length ? null : _byValue[value];

  const RagProgress_RagPhase._(super.value, super.name);
}

const $core.bool _omitEnumNames =
    $core.bool.fromEnvironment('protobuf.omit_enum_names');
