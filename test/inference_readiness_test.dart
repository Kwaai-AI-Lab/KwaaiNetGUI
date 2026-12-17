import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/kwaai_rpc_client.dart';
import 'package:kwaainet_gui/src/daemon/block_coverage_state.dart';
import 'package:kwaainet_gui/src/daemon/config_file.dart';
import 'package:kwaainet_gui/src/daemon/features_state.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_chat_composer.dart';

pb.BlockPeer _peer(int start, int end) => pb.BlockPeer()
  ..peerId = 'p$start-$end'
  ..startBlock = start
  ..endBlock = end;

pb.BlockPeer _self(int start, int end) => _peer(start, end)..isSelf = true;

/// Hands out one controllable feed per subscription. Probing is off so
/// nothing reaches a real daemon.
class _CoverageClient extends KwaaiRpcClient {
  _CoverageClient() {
    setProbingEnabled(false);
  }

  final feeds = <StreamController<pb.BlockCoverageUpdate>>[];
  final intervals = <int?>[];

  @override
  Stream<pb.BlockCoverageUpdate> blockCoverageStream({int? intervalSecs}) {
    intervals.add(intervalSecs);
    final feed = StreamController<pb.BlockCoverageUpdate>();
    feeds.add(feed);
    return feed.stream;
  }
}

pb.BlockCoverageUpdate _update(List<pb.BlockPeer> peers, {int total = 32}) =>
    pb.BlockCoverageUpdate()
      ..totalBlocks = total
      ..peers.addAll(peers);

void main() {
  group('InferenceReadiness.of', () {
    test('two peers on every block is ready', () {
      final r = InferenceReadiness.of(
        _update([_peer(0, 32), _peer(0, 16), _peer(16, 32)]),
      );
      expect(r.level, ReadinessLevel.ready);
      expect(r.worstCount, 2);
    });

    test('one single-peer block is fragile, and names that block', () {
      final r = InferenceReadiness.of(
        _update([_peer(0, 32), _peer(0, 8), _peer(16, 32)]),
      );
      expect(r.level, ReadinessLevel.fragile);
      expect(r.worstBlock, 8);
    });

    test('a gap is blocked, and the gap wins over single-peer blocks', () {
      final r = InferenceReadiness.of(_update([_peer(0, 8), _peer(16, 32)]));
      expect(r.level, ReadinessLevel.blocked);
      expect(r.worstBlock, 8);
      expect(r.worstCount, 0);
    });

    test('empty peers do not cover block 0', () {
      final r = InferenceReadiness.of(
        _update([_peer(0, 1), _peer(0, 1), _peer(1, 32), _peer(1, 32)]),
      );
      expect(r.level, ReadinessLevel.blocked);
      expect(r.worstBlock, 0);
    });

    test('a block this node serves is ready, even with no other peer', () {
      final r = InferenceReadiness.of(
        _update([_self(0, 16), _peer(16, 32), _peer(16, 32)]),
      );
      expect(r.level, ReadinessLevel.ready);
      expect(r.localBlocks, 16);
      expect(r.describe(), contains('This node serves 16 blocks'));

      final all = InferenceReadiness.of(_update([_self(0, 32)]));
      expect(all.level, ReadinessLevel.ready);
      expect(all.describe(), 'This node serves every block');
    });

    test('blocks not served here still need peers', () {
      final r = InferenceReadiness.of(_update([_self(0, 16), _peer(16, 32)]));
      expect(r.level, ReadinessLevel.fragile);
      expect(r.worstBlock, 16);
      // Our own entry is not a peer for the blocks it serves.
      final gap = InferenceReadiness.of(_update([_self(0, 16)]));
      expect(gap.level, ReadinessLevel.blocked);
      expect(gap.worstBlock, 16);
    });

    test('useSelf and usePeers leave this node or the others out', () {
      final u = _update([_self(0, 32), _peer(0, 16), _peer(16, 32)]);
      final never = InferenceReadiness.of(u, useSelf: false);
      expect(never.level, ReadinessLevel.fragile);
      expect(never.localBlocks, 0);

      final only = InferenceReadiness.of(
        _update([_self(0, 16), _peer(16, 32), _peer(16, 32)]),
        usePeers: false,
      );
      expect(only.level, ReadinessLevel.blocked);
      expect(only.worstBlock, 16);
      expect(
        InferenceReadiness.of(u, usePeers: false).level,
        ReadinessLevel.ready,
      );
    });

    test('no blocks reported is unknown', () {
      expect(
        InferenceReadiness.of(_update([], total: 0)).level,
        ReadinessLevel.unknown,
      );
    });
  });

  group('inferenceReadinessProvider', () {
    ProviderContainer containerWith(
      CoverageSnapshot snap, {
      LocalRoute? route,
    }) {
      final c = ProviderContainer(
        overrides: [
          blockCoverageProvider.overrideWith((ref) => Stream.value(snap)),
          chatConfigProvider.overrideWith(
            (ref) async => ChatConfig(localRoute: route),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('reads the cached snapshot', () async {
      final c = containerWith(
        CoverageSnapshot(_update([_peer(0, 32)]), DateTime.now()),
      );
      await c.read(blockCoverageProvider.future);
      expect(c.read(inferenceReadinessProvider).level, ReadinessLevel.fragile);
    });

    test(
      'shard.local_route decides whether this node or peers count',
      () async {
        final update = _update([_self(0, 16), _peer(16, 32), _peer(16, 32)]);
        Future<ReadinessLevel> levelFor(LocalRoute? route) async {
          final c = containerWith(
            CoverageSnapshot(update, DateTime.now()),
            route: route,
          );
          await c.read(blockCoverageProvider.future);
          await c.read(chatConfigProvider.future);
          return c.read(inferenceReadinessProvider).level;
        }

        expect(await levelFor(null), ReadinessLevel.ready);
        expect(await levelFor(LocalRoute.neutral), ReadinessLevel.ready);
        // Never: blocks 0-15 have no peer at all.
        expect(await levelFor(LocalRoute.never), ReadinessLevel.blocked);
        // Only: this node does not serve 16-31.
        expect(await levelFor(LocalRoute.only), ReadinessLevel.blocked);
      },
    );

    test('a stale snapshot is unknown, not its last colour', () async {
      final c = containerWith(
        CoverageSnapshot(
          _update([_peer(0, 8)]),
          DateTime.now().subtract(staleAfter + const Duration(seconds: 1)),
        ),
      );
      await c.read(blockCoverageProvider.future);
      expect(c.read(inferenceReadinessProvider).level, ReadinessLevel.unknown);
    });

    test('a fresh snapshot turns unknown when it goes stale', () async {
      final c = containerWith(
        CoverageSnapshot(
          _update([_peer(0, 32)]),
          DateTime.now().subtract(
            staleAfter - const Duration(milliseconds: 200),
          ),
        ),
      );
      await c.read(blockCoverageProvider.future);
      // Loaded first: its arrival would re-emit the same level.
      await c.read(chatConfigProvider.future);
      final levels = <ReadinessLevel>[];
      final sub = c.listen(
        inferenceReadinessProvider,
        (_, next) => levels.add(next.level),
        fireImmediately: true,
      );
      addTearDown(sub.close);
      expect(levels, [ReadinessLevel.fragile]);
      // No new update: the provider's own timer moves it on.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(levels, [ReadinessLevel.fragile, ReadinessLevel.unknown]);
    });
  });

  group('blockCoverageProvider', () {
    ProviderContainer feedWith(_CoverageClient client) {
      final c = ProviderContainer(
        overrides: [
          kwaaiRpcClientProvider.overrideWithValue(client),
          kwaaiRpcConnectionProvider.overrideWith(
            (ref) => Stream.value(RpcConnection.connected),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    // Its constructor schedules a probe, which a widget test must not
    // leave pending — and teardowns run after that check.
    void finish(ProviderContainer c, _CoverageClient client) {
      c.dispose();
      client.close();
    }

    // Riverpod schedules rebuilds on a zero timer, which pump() with no
    // duration does not run.
    const tick = Duration(milliseconds: 1);

    testWidgets('resubscribes after the feed ends with the daemon still up', (
      tester,
    ) async {
      final client = _CoverageClient();
      final c = feedWith(client);
      final sub = c.listen(blockCoverageProvider, (_, _) {});
      addTearDown(sub.close);
      await tester.pump(tick);
      expect(client.feeds, hasLength(1));

      client.feeds.last.add(_update([_peer(0, 32)]));
      await tester.pump(tick);
      // A chat error resets the shared channel: the op fails, and no
      // connection change follows.
      client.feeds.last.addError(StateError('session closed'));
      await tester.pump(tick);
      expect(client.feeds, hasLength(1), reason: 'waits before retrying');
      await tester.pump(coverageRetryMin);
      expect(client.feeds, hasLength(2));
      expect(c.read(blockCoverageProvider).valueOrNull, isNotNull);

      // A feed that simply ends is reopened too.
      // A feed that simply ends is reopened too, the wait doubling while
      // nothing arrives.
      await client.feeds.last.close();
      await tester.pump(tick);
      await tester.pump(coverageRetryMin);
      expect(client.feeds, hasLength(2));
      await tester.pump(coverageRetryMin);
      expect(client.feeds, hasLength(3));
      client.feeds.last.add(_update([_peer(0, 32), _peer(0, 32)]));
      await tester.pump(tick);
      expect(c.read(inferenceReadinessProvider).level, ReadinessLevel.ready);
      finish(c, client);
    });

    testWidgets('asks for a slow re-read unless a detail view wants it fast', (
      tester,
    ) async {
      final client = _CoverageClient();
      final c = feedWith(client);
      final sub = c.listen(blockCoverageProvider, (_, _) {});
      addTearDown(sub.close);
      await tester.pump(tick);
      expect(client.intervals, [coverageBackgroundInterval.inSeconds]);

      c.read(coverageDetailProvider.notifier).acquire();
      await tester.pump(tick);
      expect(client.intervals.last, coverageDetailInterval.inSeconds);

      c.read(coverageDetailProvider.notifier).release();
      await tester.pump(tick);
      expect(client.intervals.last, coverageBackgroundInterval.inSeconds);
      finish(c, client);
    });
  });

  group('send button status colour', () {
    Widget host({required bool enabled, Color? color}) => MaterialApp(
      theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
      home: Scaffold(
        body: KwaaiChatComposer(
          controller: TextEditingController(),
          focusNode: FocusNode(),
          enabled: enabled,
          onSend: enabled ? () {} : null,
          sendColor: color,
          sendTooltip: 'status',
        ),
      ),
    );

    Color? fill(WidgetTester tester) {
      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_upward),
      );
      final states = {if (button.onPressed == null) WidgetState.disabled};
      return button.style!.backgroundColor!.resolve(states);
    }

    testWidgets('enabled send fills with the status colour', (tester) async {
      await tester.pumpWidget(host(enabled: true, color: Colors.green));
      expect(fill(tester), Colors.green);
    });

    testWidgets('disabled send keeps a faded status colour', (tester) async {
      await tester.pumpWidget(host(enabled: false, color: Colors.red));
      expect(fill(tester), Colors.red.withValues(alpha: 0.4));
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
    });
  });
}
