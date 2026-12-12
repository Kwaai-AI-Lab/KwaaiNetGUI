import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/conversation_cache_state.dart';
import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;

void main() {
  group('cacheLikelyExpired', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1000000);

    test('no estimate is never expired', () {
      expect(cacheLikelyExpired(null, now), isFalse);
    });

    test('past is expired', () {
      expect(cacheLikelyExpired(999000, now), isTrue);
    });

    test('within the margin counts as expired', () {
      expect(cacheLikelyExpired(1004000, now), isTrue);
      expect(cacheLikelyExpired(1005000, now), isTrue);
    });

    test('comfortably ahead is not expired', () {
      expect(cacheLikelyExpired(1006000, now), isFalse);
      expect(cacheLikelyExpired(1600000, now), isFalse);
    });
  });

  group('cacheExpiryMs', () {
    test('needs both an expiry and something cached', () {
      expect(cacheExpiryMs(null), isNull);
      expect(cacheExpiryMs(pb.ConversationCache()..cachedTokens = 10), isNull);
      expect(
        cacheExpiryMs(pb.ConversationCache()..expiresAtUnixMs = Int64(5)),
        isNull,
      );
      expect(
        cacheExpiryMs(
          pb.ConversationCache()
            ..cachedTokens = 10
            ..expiresAtUnixMs = Int64(5),
        ),
        5,
      );
    });
  });

  group('cacheDecisionLine', () {
    pb.ConversationCache d(
      pb.ConversationCache_State s, {
      int reused = 0,
      int prefill = 0,
    }) => pb.ConversationCache()
      ..state = s
      ..reusedTokens = reused
      ..prefillTokens = prefill;

    test('a hit or partial says how much was reused', () {
      expect(
        cacheDecisionLine(d(pb.ConversationCache_State.HIT, reused: 12345)),
        'Reusing cached context (12,345 tokens)',
      );
      expect(
        cacheDecisionLine(d(pb.ConversationCache_State.PARTIAL, reused: 800)),
        'Reusing cached context (800 tokens)',
      );
    });

    test('a large re-prefill is announced, a small one is not', () {
      for (final s in [
        pb.ConversationCache_State.MISS,
        pb.ConversationCache_State.EXPIRED,
        pb.ConversationCache_State.NONE,
      ]) {
        expect(
          cacheDecisionLine(d(s, prefill: 4000)),
          'Re-processing conversation (4,000 tokens)…',
        );
        expect(cacheDecisionLine(d(s, prefill: 100)), isNull);
      }
    });

    test('a first turn is processed, not re-processed', () {
      expect(
        cacheDecisionLine(
          d(pb.ConversationCache_State.NONE, prefill: 4000),
          firstTurn: true,
        ),
        'Processing conversation (4,000 tokens)…',
      );
      expect(
        cacheDecisionLine(
          d(pb.ConversationCache_State.MISS, prefill: 4000),
          firstTurn: true,
        ),
        startsWith('Re-processing'),
      );
    });
  });

  test('cachePanelLine names the state and the counts', () {
    expect(
      cachePanelLine(
        pb.ConversationCache()
          ..state = pb.ConversationCache_State.MISS
          ..prefillTokens = 1500
          ..missReason = 'hop unreachable',
      ),
      'cache miss · 1,500 prefilled · hop unreachable',
    );
    expect(
      cachePanelLine(
        pb.ConversationCache()
          ..state = pb.ConversationCache_State.HIT
          ..reusedTokens = 900
          ..prefillTokens = 40,
      ),
      'cache hit · 900 reused · 40 prefilled',
    );
  });
}
