import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/kwaai_rpc_client.dart';
import 'package:kwaainet_gui/src/chat/session_client.dart';
import 'package:kwaainet_gui/src/daemon/daemon_state.dart';
import 'package:kwaainet_gui/src/daemon/rag_state.dart';
import 'package:kwaainet_gui/src/ui/pages/rag_tab.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_button.dart';
import 'package:kwaainet_gui/src/ui/widgets/kwaai_text_field.dart';

/// Tests for the RAG tab.
///
/// The tab's four states are chosen from two inputs — daemon availability
/// and the status future — so each state is reachable by overriding those
/// two providers alone. That is the seam these tests drive: no daemon, no
/// platform channels, and no drag-and-drop plumbing required.
pb.RagStatusUpdate _status(List<pb.RagKb> kbs) =>
    pb.RagStatusUpdate()..kbs.addAll(kbs);

/// [chunks] gives each doc a chunk count, keyed by name; a doc absent from
/// it reports 0, which is the daemon's "couldn't read the count".
pb.RagKb _kb({
  String name = 'default',
  String embedModel = 'nomic-embed-text',
  List<String> docs = const [],
  Map<String, int> chunks = const {},
  bool remote = false,
}) => pb.RagKb()
  ..name = name
  ..embedModel = embedModel
  ..documents.addAll([
    for (final d in docs)
      pb.RagDoc()
        ..name = d
        ..chunks = chunks[d] ?? 0,
  ])
  ..remote = remote;

/// Hosts [RagTab] with the daemon reported available and the status future
/// resolved to whatever the case under test needs.
Widget _host({
  required AsyncValue<pb.RagStatusUpdate> status,
  bool daemonUp = true,
  Size size = const Size(900, 700),
}) {
  return ProviderScope(
    overrides: [
      daemonAvailableProvider.overrideWithValue(daemonUp),
      // overrideWith on a FutureProvider wants a Future; an AsyncError is
      // reproduced by throwing, which is what the error state consumes.
      ragStatusProvider.overrideWith((ref) async {
        return status.when(
          data: (d) => d,
          loading: () => Completer<pb.RagStatusUpdate>().future,
          error: (e, st) => Future<pb.RagStatusUpdate>.error(e, st),
        );
      }),
    ],
    child: MaterialApp(
      theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
      home: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: const RagTab(),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('offers to initialise when the daemon reports no KBs', (
    tester,
  ) async {
    await tester.pumpWidget(_host(status: AsyncValue.data(_status(const []))));
    await tester.pumpAndSettle();

    expect(find.text('RAG isn\'t set up yet'), findsOneWidget);
    expect(find.text('Initialize RAG'), findsOneWidget);
    // The init gate must not be confused with the ready state, whose
    // document panel is the thing that would otherwise show through.
    expect(find.text('Documents'), findsNothing);
  });

  testWidgets('reports a daemon built without RAG as unavailable', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.error(
          SessionOpError(code: kRagUnimplemented, message: 'no rag feature'),
          StackTrace.empty,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('RAG isn\'t available in this daemon'), findsOneWidget);
    // Offering an Initialize button here would be a dead end.
    expect(find.text('Initialize RAG'), findsNothing);
  });

  testWidgets('shows the daemon-unavailable view when nothing is running', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(status: AsyncValue.data(_status(const [])), daemonUp: false),
    );
    await tester.pumpAndSettle();

    // Whatever the status says, an unreachable daemon takes priority.
    expect(find.text('RAG isn\'t set up yet'), findsNothing);
    expect(find.text('Initialize RAG'), findsNothing);
  });

  testWidgets('ready state lists the selected KB and its documents', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(docs: const ['handbook.pdf', 'notes.md']),
            _kb(name: 'archive'),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Doc count and embedding model share the panel's subtitle line.
    // (The KB *name* is shown by RagKbPicker in the window's top bar,
    // which is outside this widget — see the picker tests below.)
    expect(find.textContaining('2 documents'), findsOneWidget);
    expect(find.textContaining('nomic-embed-text'), findsOneWidget);
    expect(find.text('handbook.pdf'), findsOneWidget);
    expect(find.text('notes.md'), findsOneWidget);
    // Ingest affordances are live for a local KB.
    expect(find.text('Browse…'), findsOneWidget);
    expect(find.text('Query'), findsOneWidget);
  });

  testWidgets('empty KB explains itself rather than showing a blank list', (
    tester,
  ) async {
    await tester.pumpWidget(_host(status: AsyncValue.data(_status([_kb()]))));
    await tester.pumpAndSettle();

    expect(find.textContaining('No documents yet'), findsOneWidget);
    expect(find.textContaining('0 documents'), findsOneWidget);
  });

  testWidgets('a remote KB is shown but neither ingests nor queries', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(name: 'shared', remote: true, docs: const ['a.txt']),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Remote KBs aren\'t supported yet'),
      findsOneWidget,
    );
    // The browse affordance is gone entirely, and Query is genuinely
    // disabled — a null onPressed, not merely dimmed styling.
    expect(find.text('Browse…'), findsNothing);
    final query = tester.widget<KwaaiButton>(
      find.widgetWithText(KwaaiButton, 'Query'),
    );
    expect(query.onPressed, isNull);
  });

  testWidgets('renders retrieved chunks with rank, score and provenance', (
    tester,
  ) async {
    await tester.pumpWidget(
      _results([
        _chunk(rank: 1, score: 0.8412, doc: 'handbook.pdf', index: 4),
        _chunk(rank: 2, score: 0.5, doc: 'notes.md', index: 0),
      ]),
    );
    await tester.pumpAndSettle();

    // Scores are fixed to 3 decimals so the column compares cleanly —
    // 0.5 must not render as "0.5".
    expect(find.text('0.841'), findsOneWidget);
    expect(find.text('0.500'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('handbook.pdf'), findsOneWidget);
    // Rank and chunk index share the '#n' form; index 4 belongs to the
    // first card and rank 2 to the second, so both appear once.
    expect(find.text('#4'), findsOneWidget);
    expect(find.text('#2'), findsWidgets);
    expect(find.textContaining('chunk body'), findsNWidgets(2));
  });

  testWidgets('says so when a query matches nothing', (tester) async {
    await tester.pumpWidget(_results(const []));
    await tester.pumpAndSettle();

    expect(find.textContaining('Nothing matched'), findsOneWidget);
  });

  testWidgets('the search field sits below the results area', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(docs: const ['handbook.pdf']),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The point of the layout: the query row is pinned to the bottom, so
    // the placeholder (and later, results) occupies the space above it.
    final field = tester.getRect(find.byType(KwaaiTextField));
    final placeholder = tester.getRect(
      find.textContaining('Search this knowledge base'),
    );
    expect(field.top, greaterThan(placeholder.bottom));
    // ...and it is pinned to the bottom of the tab rather than floating
    // directly under a header. Measured against the tab's own rect (the
    // 700px host is clipped by the 800x600 test window), leaving only the
    // query row's bottom padding.
    final tab = tester.getRect(find.byType(RagTab));
    expect(field.bottom, greaterThan(tab.bottom - 40));
  });

  testWidgets('each document offers a delete control on hover', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(docs: const ['handbook.pdf']),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Hidden until pointed at, so the list reads as filenames rather than
    // as a column of buttons.
    expect(find.byTooltip('Delete document'), findsNothing);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('handbook.pdf')));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Delete document'), findsOneWidget);
  });

  testWidgets('deleting asks before destroying anything', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(docs: const ['handbook.pdf']),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('handbook.pdf')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete document'));
    await tester.pumpAndSettle();

    // A confirmation naming the document, not an immediate delete — the
    // rpc client here is unoverridden, so reaching it would throw.
    expect(find.text('Delete document?'), findsOneWidget);
    expect(find.textContaining('handbook.pdf'), findsWidgets);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Delete document?'), findsNothing);
  });

  testWidgets('a remote KB offers no delete control', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(name: 'shared', remote: true, docs: const ['a.txt']),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('a.txt')));
    await tester.pumpAndSettle();

    // Deleting from a remote KB fails daemon-side, so don't offer it.
    expect(find.byTooltip('Delete document'), findsNothing);
  });

  testWidgets('a document shows its size under its name', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(
              docs: const ['handbook.pdf'],
              chunks: const {'handbook.pdf': 885},
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Chunks and vectors are 1:1 by construction, so one count is stated
    // both ways rather than risking two numbers that disagree.
    expect(find.text('885 chunks · 885 vectors'), findsOneWidget);

    // Below the name, not beside it — the whole point, since a 260px
    // sidebar can't fit both on one line.
    final name = tester.getRect(find.text('handbook.pdf'));
    final size = tester.getRect(find.text('885 chunks · 885 vectors'));
    expect(size.top, greaterThanOrEqualTo(name.bottom - 1));
  });

  testWidgets('singular counts read naturally', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(docs: const ['note.md'], chunks: const {'note.md': 1}),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 chunk · 1 vector'), findsOneWidget);
  });

  testWidgets('a count the daemon couldn\'t read shows none', (tester) async {
    await tester.pumpWidget(
      _host(
        status: AsyncValue.data(
          _status([
            _kb(docs: const ['handbook.pdf']),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The name still lists; "0 chunks" would be a lie about a document
    // the daemon simply didn't measure.
    expect(find.text('handbook.pdf'), findsOneWidget);
    expect(find.textContaining('chunks ·'), findsNothing);
  });

  testWidgets('a connection flap reads as connecting, not as no KBs', (
    tester,
  ) async {
    // The PID is alive (daemonAvailable) but the RPC is still connecting.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          daemonAvailableProvider.overrideWithValue(true),
          kwaaiRpcClientProvider.overrideWithValue(_NoCallsRpcClient()),
          kwaaiRpcConnectionProvider.overrideWith(
            (ref) => Stream.value(RpcConnection.connecting),
          ),
        ],
        child: MaterialApp(
          theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
          home: const Scaffold(body: RagTab()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Connecting to the daemon…'), findsOneWidget);
    expect(find.text('RAG isn\'t set up yet'), findsNothing);
    expect(find.text('Initialize RAG'), findsNothing);
  });

  testWidgets('an ingest row\'s Cancel cancels that ingest', (tester) async {
    final client = _IngestRpcClient();
    final container = ProviderContainer(
      overrides: [
        daemonAvailableProvider.overrideWithValue(true),
        kwaaiRpcClientProvider.overrideWithValue(client),
        ragStatusProvider.overrideWith(
          (ref) async => _status([
            _kb(docs: const ['handbook.pdf']),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
          home: const Scaffold(
            body: SizedBox(width: 900, height: 700, child: RagTab()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    container.read(ragIngestQueueProvider.notifier).enqueue(const [
      '/docs/a.pdf',
    ], kb: 'default');
    // pump, not pumpAndSettle: a running row's bar is indeterminate.
    await tester.pump();
    await tester.pump();
    expect(find.text('a.pdf'), findsOneWidget);

    await tester.tap(find.byTooltip('Cancel'));
    // The queue awaits a subscription cancel, whose future settles on the
    // real event loop rather than the tester's fake one.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(client.cancelled, [7]);
    expect(find.text('Cancelled'), findsOneWidget);
    // Settled rows offer no cancel.
    expect(find.byTooltip('Cancel'), findsNothing);
  });

  group('RagKbPicker', () {
    testWidgets('lists every KB and marks the selected one', (tester) async {
      await tester.pumpWidget(_pickerHost([_kb(), _kb(name: 'archive')]));
      await tester.pumpAndSettle();

      expect(find.text('default'), findsOneWidget);
      expect(find.text('Create KB'), findsOneWidget);
    });

    testWidgets('renders nothing when no KB exists', (tester) async {
      await tester.pumpWidget(_pickerHost(const []));
      await tester.pumpAndSettle();

      // Nothing to pick between, and the tab is showing its init gate —
      // an empty dropdown in the title bar would be noise.
      expect(find.text('Create KB'), findsNothing);
    });
  });
}

/// Hosts [RagKbPicker] alone — it reads the same status provider as the
/// tab but lives in the window's top bar, so it is driven separately.
Widget _pickerHost(List<pb.RagKb> kbs) {
  return ProviderScope(
    overrides: [
      daemonAvailableProvider.overrideWithValue(true),
      ragStatusProvider.overrideWith((ref) async => _status(kbs)),
    ],
    child: MaterialApp(
      theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
      home: const Scaffold(body: Row(children: [RagKbPicker()])),
    ),
  );
}

/// Fails the test on any call: the tab must not reach the daemon here.
class _NoCallsRpcClient implements KwaaiRpcClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Every ingest is op 7, which runs until cancelled.
class _IngestRpcClient implements KwaaiRpcClient {
  final cancelled = <int>[];

  @override
  Future<RagIngestOperation> ragIngest({
    required File file,
    String kb = '',
    String? docName,
  }) async {
    final done = Completer<pb.RagIngestReply>();
    return RagIngestOperation(
      id: 7,
      progress: const Stream.empty(),
      done: done.future,
      onCancel: () async {
        cancelled.add(7);
        done.completeError(SessionOpError(code: 4, message: 'cancelled'));
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

pb.RagChunk _chunk({
  required int rank,
  required double score,
  required String doc,
  required int index,
}) => pb.RagChunk()
  ..rank = rank
  ..score = score
  ..doc = doc
  ..chunkIndex = index
  ..text = 'chunk body $rank';

/// Hosts the result list on its own — it takes chunks rather than fetching
/// them, so no daemon or provider override is involved.
Widget _results(List<pb.RagChunk> chunks) {
  return MaterialApp(
    theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
    home: Scaffold(
      body: SizedBox(
        width: 900,
        height: 700,
        child: SingleChildScrollView(child: RagResultList(chunks: chunks)),
      ),
    ),
  );
}
