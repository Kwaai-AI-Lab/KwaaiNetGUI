import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/daemon/block_coverage_state.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_chat_composer.dart';

pb.BlockPeer _peer(int start, int end) => pb.BlockPeer()
  ..peerId = 'p$start-$end'
  ..startBlock = start
  ..endBlock = end;

pb.BlockPeer _self(int start, int end) => _peer(start, end)..isSelf = true;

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
    ProviderContainer containerWith(CoverageSnapshot snap) {
      final c = ProviderContainer(
        overrides: [
          blockCoverageProvider.overrideWith((ref) => Stream.value(snap)),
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
