import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chat_message.dart';

void _log(String msg) => stderr.writeln('[chat-history] $msg');

/// Longest title the pane shows before eliding.
const _maxTitleLength = 60;

/// One saved Chat conversation.
class ChatConversation {
  ChatConversation({
    required this.id,
    required this.updatedAt,
    required this.messages,
    this.windowStart = 0,
  });

  final String id;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  /// Transcript index the context window starts at; see contextWindowStart.
  final int windowStart;

  String get title => conversationTitle(messages);

  Map<String, Object?> toJson() => {
    'id': id,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'messages': [for (final m in messages) m.toJson()],
    if (windowStart > 0) 'windowStart': windowStart,
  };

  factory ChatConversation.fromJson(Map<String, Object?> json) =>
      ChatConversation(
        id: json['id'] as String,
        updatedAt: DateTime.parse(json['updatedAt'] as String).toLocal(),
        messages: [
          for (final m in json['messages'] as List)
            ChatMessage.fromJson(m as Map<String, Object?>),
        ],
        windowStart: (json['windowStart'] as int?) ?? 0,
      );
}

/// The first question, on one line and elided — what the pane lists.
String conversationTitle(List<ChatMessage> messages) {
  final first = messages.where((m) => m.role == 'user').firstOrNull;
  final flat = first?.text.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
  if (flat.isEmpty) return 'New chat';
  if (flat.length <= _maxTitleLength) return flat;
  return '${flat.substring(0, _maxTitleLength).trimRight()}…';
}

/// One JSON file per conversation under [dir].
class ChatHistoryStore {
  ChatHistoryStore(this.dir);

  final Directory dir;

  /// Writes run one at a time, so two saves of one conversation can't
  /// interleave on its temp file.
  Future<void> _queue = Future.value();

  /// Completes once every write queued so far has landed.
  Future<void> get idle => _queue;

  File _file(String id) => File('${dir.path}${Platform.pathSeparator}$id.json');

  /// Every readable conversation, newest first. An unreadable file is
  /// skipped, not fatal: one bad save must not hide the rest.
  Future<List<ChatConversation>> loadAll() async {
    if (!await dir.exists()) return [];
    final out = <ChatConversation>[];
    await for (final f in dir.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      try {
        final json = jsonDecode(await f.readAsString());
        out.add(ChatConversation.fromJson(json as Map<String, Object?>));
      } catch (e) {
        _log('skipping ${f.path}: $e');
      }
    }
    out.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return out;
  }

  Future<void> save(ChatConversation c) => _enqueue(() async {
    await dir.create(recursive: true);
    // Write-then-rename, so a crash mid-write leaves the old file intact.
    final tmp = File('${_file(c.id).path}.tmp');
    await tmp.writeAsString(jsonEncode(c.toJson()), flush: true);
    await tmp.rename(_file(c.id).path);
  });

  Future<void> delete(String id) => _enqueue(() async {
    final f = _file(id);
    if (await f.exists()) await f.delete();
  });

  Future<void> _enqueue(Future<void> Function() op) {
    final next = _queue.then((_) => op()).catchError((Object e) {
      _log('write failed: $e');
    });
    _queue = next;
    return next;
  }
}

/// Where conversations are saved. Null keeps history in memory only —
/// the default, so tests never touch disk; main.dart supplies the real one.
final chatHistoryStoreProvider = Provider<ChatHistoryStore?>((_) => null);

/// Saved conversations, newest first.
class ChatHistoryNotifier extends Notifier<List<ChatConversation>> {
  @override
  List<ChatConversation> build() {
    final store = ref.watch(chatHistoryStoreProvider);
    if (store != null) unawaited(_load(store));
    return [];
  }

  Future<void> _load(ChatHistoryStore store) async {
    final List<ChatConversation> loaded;
    try {
      loaded = await store.loadAll();
    } catch (e) {
      _log('load failed: $e');
      return;
    }
    // Anything saved while the load ran is newer than its file.
    final seen = {for (final c in state) c.id};
    state = _sorted([...state, ...loaded.where((c) => !seen.contains(c.id))]);
  }

  ChatConversation? byId(String id) =>
      state.where((c) => c.id == id).firstOrNull;

  void upsert(ChatConversation c) {
    state = _sorted([...state.where((o) => o.id != c.id), c]);
    unawaited(ref.read(chatHistoryStoreProvider)?.save(c));
  }

  void remove(String id) {
    state = state.where((c) => c.id != id).toList();
    unawaited(ref.read(chatHistoryStoreProvider)?.delete(id));
  }

  static List<ChatConversation> _sorted(List<ChatConversation> list) =>
      list..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
}

final chatHistoryProvider =
    NotifierProvider<ChatHistoryNotifier, List<ChatConversation>>(
      ChatHistoryNotifier.new,
    );

/// Id of the conversation the Chat tab is showing; null for a new chat
/// that has not been sent yet.
final activeConversationIdProvider = StateProvider<String?>((_) => null);

/// Whether the history pane is pinned open. Seeded by main.dart.
final chatHistoryPaneOpenProvider = StateProvider<bool>((_) => true);
