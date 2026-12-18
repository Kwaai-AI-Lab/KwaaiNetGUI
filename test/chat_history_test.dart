import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kwaainet_gui/src/chat/chat_history.dart';
import 'package:kwaainet_gui/src/chat/chat_message.dart';
import 'package:kwaainet_gui/src/chat/chat_state.dart';
import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/kwaai_rpc_client.dart';
import 'package:kwaainet_gui/src/chat/session_client.dart';
import 'package:kwaainet_gui/src/settings.dart';
import 'package:kwaainet_gui/src/ui/theme/theme_variants.dart';
import 'package:kwaainet_gui/src/ui/widgets/chat_history_pane.dart';

/// Opens a session that waits on [gate], the way the real client awaits
/// `_sessionOrInit()` before it sends the request.
class _SlowOpenClient extends _Client {
  final gate = Completer<void>();
  final slow = StreamController<SessionSlowNotice>.broadcast();

  @override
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
    await gate.future;
    onOperationId(9);
    onSlow?.call(slow.stream);
    yield 'late';
  }
}

/// Answers each send from [next], or with "answer N" when it is null.
class _Client extends KwaaiRpcClient {
  _Client() {
    setProbingEnabled(false);
  }

  StreamController<String>? next;

  /// Reported through `onFinish` when a stream ends cleanly, if set.
  String? finishReason;
  final cancelled = <int>[];
  final sent = <List<pb.ChatTurn>>[];
  var _n = 0;

  @override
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
  }) {
    sent.add(messages);
    onOperationId(7);
    final c = next;
    next = null;
    final tokens = c?.stream ?? Stream.value('answer ${++_n}');
    final reason = finishReason;
    if (reason == null || onFinish == null) return tokens;
    return tokens.transform(
      StreamTransformer.fromHandlers(
        handleDone: (sink) {
          onFinish(reason);
          sink.close();
        },
      ),
    );
  }

  @override
  Future<void> cancelOperation(int operationId) async =>
      cancelled.add(operationId);
}

void main() {
  late _Client client;
  late ProviderContainer container;
  late Directory dir;
  late ChatHistoryStore store;

  ChatTranscriptNotifier chat() =>
      container.read(chatTranscriptProvider(ChatPath.shardRun).notifier);
  List<ChatMessage> transcript() =>
      container.read(chatTranscriptProvider(ChatPath.shardRun));
  List<ChatConversation> history() => container.read(chatHistoryProvider);
  String? active() => container.read(activeConversationIdProvider);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('chat_history_test');
    client = _Client();
    container = ProviderContainer(
      overrides: [
        kwaaiRpcClientProvider.overrideWithValue(client),
        chatHistoryStoreProvider.overrideWithValue(
          store = ChatHistoryStore(dir),
        ),
      ],
    );
  });

  tearDown(() async {
    await store.idle;
    container.dispose();
    await dir.delete(recursive: true);
  });

  test('a send saves the conversation, titled by its first question', () async {
    await chat().send('What is   a\nshard?');
    expect(history(), hasLength(1));
    expect(history().single.id, active());
    expect(history().single.title, 'What is a shard?');
    expect(history().single.messages.last.text, 'answer 1');

    await store.idle;
    final saved = await ChatHistoryStore(dir).loadAll();
    expect(saved.single.messages.map((m) => m.text), [
      'What is   a\nshard?',
      'answer 1',
    ]);
  });

  test('new chat keeps the old one and starts another', () async {
    await chat().send('first');
    final firstId = active();
    chat().newChat();
    expect(active(), isNull);
    expect(transcript(), isEmpty);

    await chat().send('second');
    expect(active(), isNot(firstId));
    expect(history().map((c) => c.title), ['second', 'first']);
  });

  test('open restores a conversation and its context', () async {
    await chat().send('first');
    final firstId = active()!;
    chat().newChat();
    await chat().send('second');

    chat().open(firstId);
    expect(active(), firstId);
    expect(transcript().map((m) => m.text), ['first', 'answer 1']);

    await chat().send('follow-up');
    expect(client.sent.last.map((t) => t.content), [
      'first',
      'answer 1',
      'follow-up',
    ]);
    expect(history().first.id, firstId);
  });

  test('open mid-stream stops the daemon and saves the partial', () async {
    await chat().send('first');
    final firstId = active()!;
    chat().newChat();

    client.next = StreamController<String>();
    unawaited(chat().send('second'));
    final secondId = active()!;
    await pumpEventQueue();

    chat().open(firstId);
    expect(client.cancelled, [7]);
    final second = history().firstWhere((c) => c.id == secondId);
    expect(second.messages.last.streaming, isFalse);
  });

  test(
    'a cut-off reply is still continuable after switching away and back',
    () async {
      client.finishReason = 'length';
      await chat().send('first');
      final firstId = active()!;
      client.finishReason = 'stop';
      chat().newChat();
      await chat().send('second');
      expect(canContinue(transcript()), isFalse);

      chat().open(firstId);
      expect(transcript().last.finishReason, 'length');
      expect(canContinue(transcript()), isTrue);

      await store.idle;
      final saved = await ChatHistoryStore(dir).loadAll();
      final first = saved.firstWhere((c) => c.id == firstId);
      expect(first.messages.last.continuable, isTrue);
    },
  );

  test('switching away mid-reply leaves it continuable', () async {
    await chat().send('first');
    final firstId = active()!;
    chat().newChat();

    client.next = StreamController<String>()..add('part');
    unawaited(chat().send('second'));
    final secondId = active()!;
    await pumpEventQueue();

    chat().open(firstId);
    chat().open(secondId);
    expect(transcript().last.text, 'part');
    expect(transcript().last.finishReason, ChatMessage.stopped);
    expect(canContinue(transcript()), isTrue);
  });

  test('a send abandoned before its session opens is cancelled', () async {
    final slowClient = _SlowOpenClient();
    container.dispose();
    container = ProviderContainer(
      overrides: [kwaaiRpcClientProvider.overrideWithValue(slowClient)],
    );
    unawaited(chat().send('first'));
    chat().newChat();

    slowClient.gate.complete();
    await pumpEventQueue();
    expect(slowClient.cancelled, [9]);
    slowClient.slow.add(
      const SessionSlowNotice(elapsed: Duration(seconds: 30), active: false),
    );
    await pumpEventQueue();
    expect(container.read(chatSlowNoticeProvider(ChatPath.shardRun)), isNull);
    expect(transcript(), isEmpty);
  });

  test('deleting the open conversation clears the transcript', () async {
    await chat().send('first');
    chat().deleteConversation(active()!);
    expect(history(), isEmpty);
    expect(active(), isNull);
    expect(transcript(), isEmpty);
    await store.idle;
    expect(await ChatHistoryStore(dir).loadAll(), isEmpty);
  });

  test('history loads from disk and skips an unreadable file', () async {
    await store.save(
      ChatConversation(
        id: 'a',
        updatedAt: DateTime(2026, 12, 1),
        messages: [
          ChatMessage(role: 'user', text: 'old'),
          ChatMessage(
            role: 'assistant',
            text: '',
            error: ChatError(code: 3, message: 'no route'),
          ),
        ],
      ),
    );
    File('${dir.path}/broken.json').writeAsStringSync('{not json');

    // The load does real file I/O, which a fixed pumpEventQueue can outrun.
    final loaded = Completer<void>();
    container.listen<List<ChatConversation>>(chatHistoryProvider, (_, next) {
      if (next.isNotEmpty && !loaded.isCompleted) loaded.complete();
    }, fireImmediately: true);
    await loaded.future.timeout(const Duration(seconds: 10));
    expect(history().single.title, 'old');
    expect(history().single.messages.last.error?.message, 'no route');
  });

  test('the window start round-trips, and older files read as 0', () {
    final c = ChatConversation(
      id: 'x',
      updatedAt: DateTime.utc(2026),
      messages: [],
      windowStart: 4,
    );
    expect(ChatConversation.fromJson(c.toJson()).windowStart, 4);
    final old = c.toJson()..remove('windowStart');
    expect(ChatConversation.fromJson(old).windowStart, 0);
  });

  test('titles elide and fall back', () {
    expect(conversationTitle([]), 'New chat');
    final long = conversationTitle([ChatMessage(role: 'user', text: 'x' * 80)]);
    expect(long, '${'x' * 60}…');
  });

  test('timestamps read relative to today', () {
    final now = DateTime(2026, 12, 10, 18);
    expect(historyTimestamp(DateTime(2026, 12, 10, 9, 5), now), '09:05');
    expect(historyTimestamp(DateTime(2026, 12, 9, 23), now), 'Yesterday');
    expect(historyTimestamp(DateTime(2026, 12, 7), now), 'Mon');
    expect(historyTimestamp(DateTime(2026, 11, 2), now), '2026-11-02');
  });

  /// Widget tests run in fake async, where real file I/O never settles,
  /// so they keep history in memory.
  Future<void> inMemory() async {
    container.dispose();
    SharedPreferences.setMockInitialValues({});
    final settings = await Settings.load();
    container = ProviderContainer(
      overrides: [
        kwaaiRpcClientProvider.overrideWithValue(client),
        settingsProvider.overrideWithValue(settings),
      ],
    );
  }

  Future<void> pumpPane(WidgetTester tester) => tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildKwaaiTheme(ThemeVariantKey.kwaai, Brightness.dark),
        home: const Scaffold(
          body: ChatHistoryLayer(
            enabled: true,
            topBarHeight: 52,
            topBar: Row(children: [SizedBox(width: 120), ChatHistoryToggle()]),
            body: SizedBox.expand(),
          ),
        ),
      ),
    ),
  );

  bool paneShown() => find.text('Chats').evaluate().isNotEmpty;

  testWidgets('the pane lists chats and opens one on tap', (tester) async {
    await inMemory();
    await tester.runAsync(() async {
      await chat().send('x' * 200);
      chat().newChat();
      await chat().send('second question');
    });
    final firstId = history().last.id;

    await pumpPane(tester);
    expect(find.text('second question'), findsOneWidget);
    await tester.tap(find.textContaining('xxxx'));
    await tester.pump();
    expect(active(), firstId);
  });

  testWidgets('delete asks first, and Cancel keeps the chat', (tester) async {
    await inMemory();
    await tester.runAsync(() => chat().send('keep me'));
    await pumpPane(tester);

    await tester.tap(find.byTooltip('Delete chat'));
    await tester.pumpAndSettle();
    expect(find.text('Delete chat?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(history(), hasLength(1));

    await tester.tap(find.byTooltip('Delete chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(history(), isEmpty);
  });

  testWidgets('hovering the toggle peeks; leaving the pane ends it', (
    tester,
  ) async {
    await inMemory();
    container.read(chatHistoryPaneOpenProvider.notifier).state = false;
    await pumpPane(tester);
    expect(paneShown(), isFalse);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(500, 300));
    await mouse.moveTo(tester.getCenter(find.byType(ChatHistoryToggle)));
    await tester.pumpAndSettle();
    expect(paneShown(), isTrue);

    // Down into the pane: still up.
    await mouse.moveTo(const Offset(100, 300));
    await tester.pumpAndSettle();
    expect(paneShown(), isTrue);

    await mouse.moveTo(Offset(kChatHistoryPaneWidth + 20, 300));
    await tester.pumpAndSettle();
    expect(paneShown(), isFalse);
  });

  testWidgets('leaving the window ends a peek', (tester) async {
    await inMemory();
    container.read(chatHistoryPaneOpenProvider.notifier).state = false;
    await pumpPane(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(500, 300));
    await mouse.moveTo(tester.getCenter(find.byType(ChatHistoryToggle)));
    await tester.pumpAndSettle();
    await mouse.moveTo(const Offset(100, 300));
    await tester.pumpAndSettle();
    expect(paneShown(), isTrue);

    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(paneShown(), isFalse);
  });

  testWidgets('deleting from a peek keeps the pane up through the dialog', (
    tester,
  ) async {
    await inMemory();
    await tester.runAsync(() => chat().send('doomed'));
    container.read(chatHistoryPaneOpenProvider.notifier).state = false;
    await pumpPane(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(500, 300));
    await mouse.moveTo(tester.getCenter(find.byType(ChatHistoryToggle)));
    await tester.pumpAndSettle();
    await mouse.moveTo(tester.getCenter(find.text('doomed')));
    await tester.pumpAndSettle();

    await tester.tap(
      find.byTooltip('Delete chat'),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete chat?'), findsOneWidget);
    expect(paneShown(), isTrue);

    await tester.tap(find.text('Delete'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(history(), isEmpty);
  });

  testWidgets('picking a chat from a peek dismisses it', (tester) async {
    await inMemory();
    await tester.runAsync(() => chat().send('pick me'));
    container.read(chatHistoryPaneOpenProvider.notifier).state = false;
    chat().newChat();
    await pumpPane(tester);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(500, 300));
    await mouse.moveTo(tester.getCenter(find.byType(ChatHistoryToggle)));
    await tester.pumpAndSettle();
    await mouse.moveTo(tester.getCenter(find.text('pick me')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pick me'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(active(), history().single.id);
    expect(paneShown(), isFalse);
  });

  testWidgets('clicking pins the pane, and clicking again unpins it', (
    tester,
  ) async {
    await inMemory();
    container.read(chatHistoryPaneOpenProvider.notifier).state = false;
    await pumpPane(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(500, 300));
    final toggle = tester.getCenter(find.byType(ChatHistoryToggle));
    await mouse.moveTo(toggle);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(IconButton), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(container.read(chatHistoryPaneOpenProvider), isTrue);
    // Pinned, leaving the pane leaves it up.
    await mouse.moveTo(Offset(kChatHistoryPaneWidth + 20, 300));
    await tester.pumpAndSettle();
    expect(paneShown(), isTrue);

    await mouse.moveTo(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(container.read(chatHistoryPaneOpenProvider), isFalse);
    expect(paneShown(), isFalse);
  });

  test('the pane fits only beside a usable transcript', () {
    expect(chatHistoryPaneFits(600, withPanel: false), isTrue);
    expect(chatHistoryPaneFits(560, withPanel: false), isFalse);
    expect(chatHistoryPaneFits(900, withPanel: true), isFalse);
    expect(chatHistoryPaneFits(940, withPanel: true), isTrue);
  });
}
