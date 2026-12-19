import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';
import 'config_file.dart';
import 'features_state.dart';

/// How long without an update before coverage is treated as stale.
///
/// The daemon suppresses unchanged snapshots but still sends one every
/// HEARTBEAT (60 s, grpc_server.rs); past this, it has missed a beat it
/// promised. The relationship is pinned in `test/coverage_staleness_test.dart`.
const staleAfter = Duration(seconds: 100);

/// One coverage update and when it arrived here.
///
/// Local arrival time rather than `server_time`: the question is how long
/// since this daemon last told us anything, which clock skew shouldn't distort.
class CoverageSnapshot {
  const CoverageSnapshot(this.update, this.arrived);

  final pb.BlockCoverageUpdate update;
  final DateTime arrived;

  bool isStaleAt(DateTime now) => now.difference(arrived) > staleAfter;
}

/// How often the daemon re-reads the DHT for the background feed — the one
/// the send button and peer names read. Each read dials the bootstrap peers,
/// so this stays slow; changes still arrive within one interval.
const coverageBackgroundInterval = Duration(seconds: 30);

/// How often it re-reads while the Sharding grid is on screen.
const coverageDetailInterval = Duration(seconds: 5);

/// First and longest wait before resubscribing after the feed ends.
const coverageRetryMin = Duration(seconds: 2);
const coverageRetryMax = Duration(seconds: 60);

/// How many views want the fast [coverageDetailInterval]. Views call
/// [acquire] and [release] outside build — see [ShardingTab].
class CoverageDetailNotifier extends Notifier<int> {
  var _disposed = false;

  @override
  int build() {
    ref.onDispose(() => _disposed = true);
    return 0;
  }

  void acquire() {
    if (!_disposed) state++;
  }

  void release() {
    if (!_disposed && state > 0) state--;
  }
}

final coverageDetailProvider = NotifierProvider<CoverageDetailNotifier, int>(
  CoverageDetailNotifier.new,
);

/// Live block-coverage feed for the daemon's model, held for the app's
/// lifetime so the chat's send button and the Sharding tab read it at once.
///
/// Rebuilds — and so resubscribes — when the daemon connection or the
/// wanted interval changes; the last snapshot survives the gap as the
/// provider's previous value. The feed can also end with the daemon still
/// up (a chat error resets the shared channel, which closes this op too,
/// without any connection change), so an ended or failed subscription is
/// reopened after a backoff.
final blockCoverageProvider = StreamProvider<CoverageSnapshot>((ref) async* {
  final client = ref.watch(kwaaiRpcClientProvider);
  final conn = ref.watch(kwaaiRpcConnectionProvider).valueOrNull;
  if (conn != RpcConnection.connected) {
    return;
  }
  final interval = ref.watch(coverageDetailProvider.select((n) => n > 0))
      ? coverageDetailInterval
      : coverageBackgroundInterval;
  var disposed = false;
  ref.onDispose(() => disposed = true);
  var retry = coverageRetryMin;
  while (!disposed) {
    try {
      await for (final u in client.blockCoverageStream(
        intervalSecs: interval.inSeconds,
      )) {
        retry = coverageRetryMin;
        yield CoverageSnapshot(u, DateTime.now());
      }
    } catch (_) {
      // Ended by a channel reset; reopened below. The last snapshot
      // stays, and goes stale on its own if the retries keep failing.
    }
    if (disposed) return;
    await Future<void>.delayed(retry);
    final doubled = retry * 2;
    retry = doubled > coverageRetryMax ? coverageRetryMax : doubled;
  }
});

/// Whether a peer's announcement covers no shard.
///
/// A node that never loaded one still announces its nominal range so it
/// appears on the map — one block wide, `[0, 1)` by default. A real
/// assignment is snapped to 4, 8, 16 or 32 blocks (`VALID_BLOCK_COUNTS` in
/// kwaai-cli's `shard_cmd.rs`), so nothing serving announces this narrow.
bool isEmptyPeer(pb.BlockPeer p) => p.endBlock <= p.startBlock + 1;

/// Number of peers serving each block index.
List<int> peerCounts(Iterable<pb.BlockPeer> peers, int totalBlocks) {
  final counts = List<int>.filled(totalBlocks, 0);
  for (final p in peers) {
    final start = p.startBlock.clamp(0, totalBlocks);
    final end = p.endBlock.clamp(0, totalBlocks);
    for (var b = start; b < end; b++) {
      counts[b]++;
    }
  }
  return counts;
}

/// How likely a distributed inference is to succeed, judged by the block
/// with the fewest peers serving it. A block this node serves needs no peer.
enum ReadinessLevel {
  /// No current coverage: not connected yet, or the feed has gone stale.
  unknown,

  /// Every block is served here or by at least two peers.
  ready,

  /// Some block has exactly one peer — it works until that peer drops.
  fragile,

  /// Some block has no peer, so the chain cannot be built.
  blocked,
}

class InferenceReadiness {
  const InferenceReadiness(
    this.level, {
    this.worstBlock,
    this.worstCount,
    this.localBlocks = 0,
    this.totalBlocks = 0,
  });

  static const unknown = InferenceReadiness(ReadinessLevel.unknown);

  final ReadinessLevel level;

  /// The first block with the fewest peers, and that count. Null when
  /// [level] is unknown.
  final int? worstBlock;
  final int? worstCount;

  /// Blocks this node serves itself, and the model's total.
  final int localBlocks;
  final int totalBlocks;

  /// Readiness from one coverage update. Empty peers are left out, as the
  /// Sharding tab does by default: they announce block 0 without serving it.
  ///
  /// A block this node serves is ready whoever else does: it needs no
  /// network. [useSelf] and [usePeers] leave this node, or everyone else,
  /// out — for routing that will not use them.
  factory InferenceReadiness.of(
    pb.BlockCoverageUpdate update, {
    bool useSelf = true,
    bool usePeers = true,
  }) {
    final total = update.totalBlocks;
    if (total <= 0) return unknown;
    final serving = update.peers.where((p) => !isEmptyPeer(p));
    final local = peerCounts(
      useSelf ? serving.where((p) => p.isSelf) : const <pb.BlockPeer>[],
      total,
    );
    final counts = peerCounts(
      usePeers ? serving.where((p) => !p.isSelf) : const <pb.BlockPeer>[],
      total,
    );
    final localBlocks = local.where((n) => n > 0).length;
    // The first block with the fewest peers, among those not served here.
    int? worst;
    for (var b = 0; b < total; b++) {
      if (local[b] > 0) continue;
      if (worst == null || counts[b] < counts[worst]) worst = b;
    }
    if (worst == null) {
      return InferenceReadiness(
        ReadinessLevel.ready,
        localBlocks: localBlocks,
        totalBlocks: total,
      );
    }
    final n = counts[worst];
    final level = switch (n) {
      0 => ReadinessLevel.blocked,
      1 => ReadinessLevel.fragile,
      _ => ReadinessLevel.ready,
    };
    return InferenceReadiness(
      level,
      worstBlock: worst,
      worstCount: n,
      localBlocks: localBlocks,
      totalBlocks: total,
    );
  }

  /// One line for the send button's tooltip.
  String describe() => switch (level) {
    ReadinessLevel.unknown => 'Block coverage unknown',
    ReadinessLevel.ready when localBlocks == totalBlocks =>
      'This node serves every block',
    ReadinessLevel.ready when localBlocks > 0 =>
      'This node serves $localBlocks blocks; every other block has at '
          'least $worstCount peers',
    ReadinessLevel.ready => 'Every block has at least $worstCount peers',
    ReadinessLevel.fragile =>
      'Block $worstBlock has a single peer — a dropout fails the request',
    ReadinessLevel.blocked =>
      'No peer serves block $worstBlock — see Settings › Sharding',
  };
}

/// Readiness of the daemon's model, from the cached coverage feed, judged
/// the way `shard.local_route` routes. Drops to unknown once the feed goes
/// stale, without waiting for another update.
final inferenceReadinessProvider = Provider<InferenceReadiness>((ref) {
  final snap = ref.watch(blockCoverageProvider).valueOrNull;
  if (snap == null) return InferenceReadiness.unknown;
  final now = DateTime.now();
  if (snap.isStaleAt(now)) return InferenceReadiness.unknown;
  final remaining = staleAfter - now.difference(snap.arrived);
  // +1 ms: isStaleAt is strict, so firing exactly on the edge would re-arm.
  final timer = Timer(
    remaining + const Duration(milliseconds: 1),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  final route =
      ref.watch(chatConfigProvider).valueOrNull?.localRoute ??
      LocalRoute.prefer;
  return InferenceReadiness.of(
    snap.update,
    useSelf: route != LocalRoute.never,
    usePeers: route != LocalRoute.only,
  );
});
