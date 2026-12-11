import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'generated/kwaai.pb.dart' as pb;

/// Prefills at or above this many tokens get a "re-processing" status line.
const kCacheReprocessNoticeTokens = 512;

/// How early before the daemon's expiry estimate the composer hint appears.
const kCacheExpiryMargin = Duration(seconds: 5);

/// Final [pb.ConversationCache] report of each conversation's last completed
/// run. In memory only: the daemon's cache is losable.
class ConversationCacheNotifier
    extends Notifier<Map<String, pb.ConversationCache>> {
  @override
  Map<String, pb.ConversationCache> build() => const {};

  void record(String conversationId, pb.ConversationCache report) {
    state = {...state, conversationId: report};
  }

  /// Unknown state: no expiry, so no hint.
  void forget(String conversationId) {
    if (!state.containsKey(conversationId)) return;
    state = {...state}..remove(conversationId);
  }
}

final conversationCacheProvider =
    NotifierProvider<
      ConversationCacheNotifier,
      Map<String, pb.ConversationCache>
    >(ConversationCacheNotifier.new);

/// A cache report for the turn in flight; [firstTurn] when nothing preceded it.
class CacheDecision {
  const CacheDecision(this.report, {this.firstTurn = false});

  final pb.ConversationCache report;
  final bool firstTurn;
}

/// The latest cache report for the turn in flight, until its first token.
final chatCacheDecisionProvider = StateProvider<CacheDecision?>((_) => null);

/// Whether a cache reported to expire at [expiresAtUnixMs] is likely gone by
/// [now]. Null (no estimate) is never expired.
bool cacheLikelyExpired(
  int? expiresAtUnixMs,
  DateTime now, {
  Duration margin = kCacheExpiryMargin,
}) {
  if (expiresAtUnixMs == null) return false;
  return now.add(margin).millisecondsSinceEpoch >= expiresAtUnixMs;
}

/// [report]'s expiry, or null when it carries none or nothing is cached.
int? cacheExpiryMs(pb.ConversationCache? report) {
  if (report == null || report.cachedTokens == 0) return null;
  if (!report.hasExpiresAtUnixMs()) return null;
  return report.expiresAtUnixMs.toInt();
}

/// Status-bar line for a turn's cache decision, or null when not worth one.
String? cacheDecisionLine(
  pb.ConversationCache d, {
  bool firstTurn = false,
  int reprocessThreshold = kCacheReprocessNoticeTokens,
}) {
  switch (d.state) {
    case pb.ConversationCache_State.HIT:
    case pb.ConversationCache_State.PARTIAL:
      if (d.reusedTokens == 0) return null;
      return 'Reusing cached context (${_count(d.reusedTokens)} tokens)';
    default:
      if (d.prefillTokens < reprocessThreshold) return null;
      if (firstTurn && d.state == pb.ConversationCache_State.NONE) {
        return 'Processing conversation (${_count(d.prefillTokens)} tokens)…';
      }
      return 'Re-processing conversation (${_count(d.prefillTokens)} tokens)…';
  }
}

/// One-line summary for the inference panel.
String cachePanelLine(pb.ConversationCache d) {
  final state = switch (d.state) {
    pb.ConversationCache_State.HIT => 'hit',
    pb.ConversationCache_State.PARTIAL => 'partial',
    pb.ConversationCache_State.MISS => 'miss',
    pb.ConversationCache_State.EXPIRED => 'expired',
    _ => 'none',
  };
  final parts = [
    'cache $state',
    if (d.reusedTokens > 0) '${_count(d.reusedTokens)} reused',
    '${_count(d.prefillTokens)} prefilled',
    if (d.hasMissReason() && d.missReason.isNotEmpty) d.missReason,
  ];
  return parts.join(' · ');
}

String _count(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}
