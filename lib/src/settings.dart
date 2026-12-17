import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DaemonMode { builtIn, system, custom, external }

DaemonMode _parse(String? s) => switch (s) {
  'system' => DaemonMode.system,
  'custom' => DaemonMode.custom,
  'external' => DaemonMode.external,
  _ => DaemonMode.builtIn,
};

String _serialize(DaemonMode m) => switch (m) {
  DaemonMode.builtIn => 'builtin',
  DaemonMode.system => 'system',
  DaemonMode.custom => 'custom',
  DaemonMode.external => 'external',
};

/// Whether [raw] — the value of `KWAAINET_EXTERNAL_DAEMON` — pins the app to
/// [DaemonMode.external].
///
/// Absent, empty, and the usual falsey spellings all mean "not forced", so
/// exporting the variable empty (a common shell accident, and what
/// `FOO=$UNSET` expands to) does not silently take over daemon management.
/// Anything else is true, on the reasoning that someone who sets this at all
/// is opting out of management.
///
/// Split from [Settings.externalDaemonForced] so it is testable — Dart cannot
/// mutate `Platform.environment` in-process. Mirrors `parseGrpcPort`.
bool isExternalDaemonForced(String? raw) {
  final v = raw?.trim().toLowerCase();
  if (v == null || v.isEmpty) return false;
  return v != '0' && v != 'false' && v != 'no' && v != 'off';
}

/// What the microphone does once a dictated message has been sent.
enum MicRearm {
  /// Off until the mic button is pressed again.
  never,

  /// On again once the reply, and reading it aloud, has ended.
  afterReply,

  /// Never off: speaking interrupts the reply.
  always,
}

class Settings {
  Settings._(this._prefs);

  static const _modeKey = 'daemon.mode';
  static const _pathKey = 'daemon.customPath';
  static const _keepInTrayKey = 'window.keepInTrayOnClose';
  static const _startOnStartupKey = 'daemon.startOnStartup';
  static const _localChatKey = 'dev.localChatEnabled';
  static const _inferencePanelKey = 'dev.inferencePanelEnabled';
  static const _ragKey = 'experimental.ragEnabled';
  static const _skippedVersionKey = 'app.skippedVersion';
  static const _autoDownloadKey = 'app.autoDownloadUpdates';
  static const _systemPromptKey = 'chat.systemPrompt';
  static const _contextExchangesKey = 'chat.contextExchanges';
  static const _historyPaneOpenKey = 'chat.historyPaneOpen';
  static const _inferencePanelOpenKey = 'chat.inferencePanelOpen';
  static const _ragTopKKey = 'rag.topK';
  static const _ragMinScoreKey = 'rag.minScore';
  static const _voiceAutoReadKey = 'voice.autoRead';
  static const _voiceAutoSendKey = 'voice.autoSend';
  static const _voiceTtsEnabledKey = 'voice.ttsEnabled';
  static const _voiceSttEnabledKey = 'voice.sttEnabled';
  static const _voiceMicTimeoutKey = 'voice.micTimeoutSecs';
  static const _voicePreloadKey = 'voice.preload';
  static const _voiceMicRearmKey = 'voice.micRearm';

  final SharedPreferences _prefs;

  static Future<Settings> load() async {
    return Settings._(await SharedPreferences.getInstance());
  }

  /// Env override that forces [DaemonMode.external] regardless of what is
  /// stored on disk. Set it to pin the app to "don't manage the daemon".
  static const externalDaemonEnvVar = 'KWAAINET_EXTERNAL_DAEMON';

  /// True when [externalDaemonEnvVar] pins external mode.
  static bool get externalDaemonForced =>
      isExternalDaemonForced(Platform.environment[externalDaemonEnvVar]);

  /// The effective daemon mode.
  ///
  /// [externalDaemonEnvVar] wins over the stored value so a throwaway run can
  /// disclaim daemon management without mutating the user's saved settings —
  /// which matters because the on-disk mode is shared with their normal
  /// desktop use of the app. Pointing the GUI at a containerised node with
  /// `KWAAINET_GRPC_PORT` and leaving the mode at its stored default means
  /// the app spawns a *local* daemon at startup that nothing is talking to,
  /// then reports that local process's state in the Status tab while the
  /// data tabs stream from the container.
  DaemonMode get mode =>
      externalDaemonForced ? DaemonMode.external : _storedMode;

  DaemonMode get _storedMode => _parse(_prefs.getString(_modeKey));
  String? get customPath => _prefs.getString(_pathKey);

  /// When true, closing the window hides it to the menu-bar tray and the
  /// app keeps running. When false, closing the window quits the app.
  /// Defaults to true (Slack/Discord/Docker Desktop convention).
  bool get keepInTrayOnClose => _prefs.getBool(_keepInTrayKey) ?? true;

  /// When true, the app starts the kwaainet service at boot if it's not
  /// already running. Defaults to true.
  bool get startServiceOnStartup => _prefs.getBool(_startOnStartupKey) ?? true;

  /// Developer preference — when true, the main page shows a second
  /// tab "Local chat" that drives `kwaainet generate` (single-node
  /// local inference). Off by default; meant for development /
  /// fallback when you want to bypass the shard mesh.
  bool get localChatEnabled => _prefs.getBool(_localChatKey) ?? false;

  /// Developer preference — when true, the main chat window shows a panel
  /// on the right streaming what the daemon is doing during a distributed
  /// run: chain discovery, the pinned route, and each block's peer as its
  /// activations pass through. Off by default; asking for it makes the
  /// daemon do extra work, so it is only requested while the panel is open.
  bool get inferencePanelEnabled => _prefs.getBool(_inferencePanelKey) ?? false;

  /// Experimental feature gate — when true, the main page shows the RAG
  /// tab (knowledge bases, document ingest, retrieval). Off by default
  /// while the feature is still settling.
  bool get ragEnabled => _prefs.getBool(_ragKey) ?? false;

  /// The app release version the user chose to "Skip" from the update
  /// banner (e.g. "0.1.3", normalized without a leading "v"). The banner
  /// stays hidden until a release strictly newer than this ships. Null
  /// when nothing has been skipped.
  String? get skippedVersion => _prefs.getString(_skippedVersionKey);

  /// When true, a detected update downloads and stages itself in the
  /// background; the user is only asked to restart. When false nothing is
  /// fetched until they click Update. Defaults to true.
  bool get autoDownloadUpdates => _prefs.getBool(_autoDownloadKey) ?? true;

  /// Instructions sent ahead of every Chat conversation. Empty = none.
  String get systemPrompt => _prefs.getString(_systemPromptKey) ?? '';

  /// Earlier question-and-answer pairs Chat resends as context.
  int get contextExchanges => contextExchangesSet ?? defaultContextExchanges;

  /// The saved value, or null when the default applies.
  int? get contextExchangesSet => _prefs.getInt(_contextExchangesKey);

  /// Whether Chat's history pane is expanded. Defaults to true.
  bool get chatHistoryPaneOpen => _prefs.getBool(_historyPaneOpenKey) ?? true;

  /// Whether the inference panel is shown, when enabled. Defaults to true.
  bool get inferencePanelOpen => _prefs.getBool(_inferencePanelOpenKey) ?? true;

  /// Chunks a RAG query asks for. Null = the node's default (20).
  int? get ragTopK => _prefs.getInt(_ragTopKKey);

  /// Lowest score a RAG chunk may have. 0 keeps everything.
  /// Null = unset, which keeps everything.
  double? get ragMinScore => _prefs.getDouble(_ragMinScoreKey);

  /// Speak each new reply aloud as it streams in.
  bool get voiceAutoRead => _prefs.getBool(_voiceAutoReadKey) ?? false;

  /// Send a dictated message as soon as the speaker pauses. Null = unset (off).
  bool? get voiceAutoSend => _prefs.getBool(_voiceAutoSendKey);

  /// Offer reading aloud, and dictation, in Chat. Null = unset (on).
  bool? get voiceTtsEnabled => _prefs.getBool(_voiceTtsEnabledKey);
  bool? get voiceSttEnabled => _prefs.getBool(_voiceSttEnabledKey);

  /// Seconds of silence that end a [MicRearm.always] conversation; 0 = never.
  /// Null = unset ([defaultMicTimeoutSecs]).
  int? get voiceMicTimeout => _prefs.getInt(_voiceMicTimeoutKey);

  /// Load the voice when a message is sent, not when its reply starts.
  /// Null = unset (on).
  bool? get voicePreload => _prefs.getBool(_voicePreloadKey);

  /// Null = unset ([MicRearm.never]).
  MicRearm? get voiceMicRearm =>
      MicRearm.values.asNameMap()[_prefs.getString(_voiceMicRearmKey)];

  Future<void> setVoiceAutoRead(bool v) async {
    await _prefs.setBool(_voiceAutoReadKey, v);
  }

  Future<void> setVoiceAutoSend(bool? v) => _setBool(_voiceAutoSendKey, v);
  Future<void> setVoiceTtsEnabled(bool? v) => _setBool(_voiceTtsEnabledKey, v);
  Future<void> setVoiceSttEnabled(bool? v) => _setBool(_voiceSttEnabledKey, v);

  Future<void> setVoiceMicTimeout(int? v) async {
    if (v == null) {
      await _prefs.remove(_voiceMicTimeoutKey);
    } else {
      await _prefs.setInt(_voiceMicTimeoutKey, v);
    }
  }

  Future<void> setVoicePreload(bool? v) => _setBool(_voicePreloadKey, v);

  Future<void> setVoiceMicRearm(MicRearm? v) async {
    if (v == null) {
      await _prefs.remove(_voiceMicRearmKey);
    } else {
      await _prefs.setString(_voiceMicRearmKey, v.name);
    }
  }

  /// Null clears the key, so the default applies again.
  Future<void> _setBool(String key, bool? v) async {
    if (v == null) {
      await _prefs.remove(key);
    } else {
      await _prefs.setBool(key, v);
    }
  }

  Future<void> setMode(DaemonMode m) async {
    await _prefs.setString(_modeKey, _serialize(m));
  }

  Future<void> setCustomPath(String? p) async {
    if (p == null || p.isEmpty) {
      await _prefs.remove(_pathKey);
    } else {
      await _prefs.setString(_pathKey, p);
    }
  }

  Future<void> setKeepInTrayOnClose(bool v) async {
    await _prefs.setBool(_keepInTrayKey, v);
  }

  Future<void> setStartServiceOnStartup(bool v) async {
    await _prefs.setBool(_startOnStartupKey, v);
  }

  Future<void> setLocalChatEnabled(bool v) async {
    await _prefs.setBool(_localChatKey, v);
  }

  Future<void> setInferencePanelEnabled(bool v) async {
    await _prefs.setBool(_inferencePanelKey, v);
  }

  Future<void> setRagEnabled(bool v) async {
    await _prefs.setBool(_ragKey, v);
  }

  Future<void> setAutoDownloadUpdates(bool v) async {
    await _prefs.setBool(_autoDownloadKey, v);
  }

  Future<void> setSystemPrompt(String v) async {
    await _prefs.setString(_systemPromptKey, v);
  }

  Future<void> setContextExchanges(int? v) async {
    if (v == null) {
      await _prefs.remove(_contextExchangesKey);
    } else {
      await _prefs.setInt(_contextExchangesKey, v);
    }
  }

  Future<void> setChatHistoryPaneOpen(bool v) async {
    await _prefs.setBool(_historyPaneOpenKey, v);
  }

  Future<void> setInferencePanelOpen(bool v) async {
    await _prefs.setBool(_inferencePanelOpenKey, v);
  }

  Future<void> setRagTopK(int? v) async {
    if (v == null) {
      await _prefs.remove(_ragTopKKey);
    } else {
      await _prefs.setInt(_ragTopKKey, v);
    }
  }

  Future<void> setRagMinScore(double? v) async {
    if (v == null) {
      await _prefs.remove(_ragMinScoreKey);
      return;
    }
    await _prefs.setDouble(_ragMinScoreKey, v);
  }

  Future<void> setSkippedVersion(String? v) async {
    if (v == null || v.isEmpty) {
      await _prefs.remove(_skippedVersionKey);
    } else {
      await _prefs.setString(_skippedVersionKey, v);
    }
  }
}

/// The single app-wide [Settings] instance. Overridden in the
/// [ProviderScope] at app start (see main.dart) so providers — e.g. the
/// update notifier persisting a skipped version — can reach it without
/// threading it through widget constructors.
final settingsProvider = Provider<Settings>((ref) {
  throw UnimplementedError(
    'settingsProvider must be overridden with the app-wide Settings '
    'instance via ProviderScope.overrides.',
  );
});

/// Riverpod-visible mirror of [Settings.localChatEnabled]. Widgets that
/// need to react to the toggle (e.g. the main page's tab bar) watch
/// this provider rather than re-reading the prefs object. Initial
/// value is seeded by main.dart at startup; the Settings UI both
/// writes through to Settings.setLocalChatEnabled() and updates this
/// provider so subscribers see the change immediately.
final localChatEnabledProvider = StateProvider<bool>((_) => false);

/// Riverpod-visible mirror of [Settings.inferencePanelEnabled]. The chat
/// tab watches this to decide whether to show the inference panel — and
/// [ChatTranscriptNotifier] reads it to decide whether to ask the daemon
/// for events at all. Seeded by main.dart at startup; the Settings UI
/// writes through to [Settings.setInferencePanelEnabled] and updates this
/// so the panel appears on the same frame.
final inferencePanelEnabledProvider = StateProvider<bool>((_) => false);

/// Title-bar quick hide/show of the panel. Seeded by main.dart.
final inferencePanelOpenProvider = StateProvider<bool>((_) => true);

/// Whether the panel is on screen: enabled in Settings and not hidden.
final inferencePanelVisibleProvider = Provider<bool>(
  (ref) =>
      ref.watch(inferencePanelEnabledProvider) &&
      ref.watch(inferencePanelOpenProvider),
);

/// Riverpod-visible mirror of [Settings.ragEnabled], same shape as
/// [localChatEnabledProvider]: seeded by main.dart, written through by
/// the Settings UI's Experimental tab, watched by the main page's tab bar.
final ragEnabledProvider = StateProvider<bool>((_) => false);

const defaultMicTimeoutSecs = 30;

/// Mirrors of the `voice*` settings, seeded by main.dart. Null = unset.
final voiceAutoReadProvider = StateProvider<bool>((_) => false);
final voiceAutoSendProvider = StateProvider<bool?>((_) => null);
final voiceTtsEnabledProvider = StateProvider<bool?>((_) => null);
final voiceSttEnabledProvider = StateProvider<bool?>((_) => null);
final voiceMicTimeoutProvider = StateProvider<int?>((_) => null);
final voicePreloadProvider = StateProvider<bool?>((_) => null);
final voiceMicRearmProvider = StateProvider<MicRearm?>((_) => null);

/// The same two with their default applied.
final voiceTtsOnProvider = Provider<bool>(
  (ref) => ref.watch(voiceTtsEnabledProvider) ?? true,
);
final voiceSttOnProvider = Provider<bool>(
  (ref) => ref.watch(voiceSttEnabledProvider) ?? true,
);

/// Riverpod-visible mirror of [Settings.skippedVersion]. The update
/// banner / tray watch this so a "Skip" takes effect immediately without
/// re-reading prefs. Seeded by main.dart at startup; the update notifier
/// writes through to [Settings.setSkippedVersion] and updates this
/// provider so the banner disappears on the same frame. Null = nothing
/// skipped.
final skippedVersionProvider = StateProvider<String?>((_) => null);

/// Riverpod-visible mirror of [Settings.autoDownloadUpdates]. The update
/// controller reads this when a pending release appears to decide whether to
/// start downloading on its own. Seeded by main.dart at startup; the Settings
/// UI writes through to both.
final autoDownloadUpdatesProvider = StateProvider<bool>((_) => true);

/// Earlier exchanges Chat resends by default — 20 messages, as
/// `kwaainet rag chat` keeps.
const defaultContextExchanges = 10;

/// Most exchanges the context setting accepts.
const maxContextExchanges = 50;

/// Riverpod-visible mirrors of the Chat and RAG preferences, read on each
/// send or query. Seeded by main.dart; the Settings UI writes through.
final systemPromptProvider = StateProvider<String>((_) => '');
final contextExchangesProvider = StateProvider<int>(
  (_) => defaultContextExchanges,
);
final ragTopKProvider = StateProvider<int?>((_) => null);
final ragMinScoreProvider = StateProvider<double?>((_) => null);

/// A whole number in [min, max], or null for empty when [allowEmpty]; else
/// the error to show beside the field.
({int? value, String? error}) parseBoundedInt(
  String raw, {
  required int min,
  required int max,
  bool allowEmpty = true,
}) {
  final t = raw.trim();
  if (t.isEmpty) {
    return allowEmpty
        ? (value: null, error: null)
        : (value: null, error: 'Required.');
  }
  final n = int.tryParse(t);
  if (n == null || n < min || n > max) {
    return (value: null, error: 'Must be a whole number from $min to $max.');
  }
  return (value: n, error: null);
}

/// Most chunks a RAG query may ask for.
const maxRagTopK = 200;

/// Parse the minimum-score field: empty is unset (keep everything).
({double? value, String? error}) parseMinScore(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return (value: null, error: null);
  final v = double.tryParse(t);
  if (v == null || v < 0 || !v.isFinite) {
    return (value: null, error: 'Must be a number, 0 or more.');
  }
  return (value: v, error: null);
}
