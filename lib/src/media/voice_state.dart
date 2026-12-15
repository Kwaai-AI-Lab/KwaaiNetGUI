import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/chat_message.dart';
import '../chat/chat_state.dart';
import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';
import '../settings.dart';
import 'voice_input.dart';
import 'voice_output.dart';

/// The daemon's speech state, or null while disconnected or when the daemon
/// predates speech.
final mediaStatusProvider = FutureProvider.autoDispose<pb.MediaStatus?>((
  ref,
) async {
  final client = ref.watch(kwaaiRpcClientProvider);
  final conn = ref.watch(kwaaiRpcConnectionProvider).valueOrNull;
  if (conn != RpcConnection.connected) return null;
  try {
    return await client.mediaStatus();
  } catch (_) {
    return null;
  }
});

/// Whether to show the voice buttons: only for a daemon built with speech.
final voiceAvailableProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(mediaStatusProvider).valueOrNull?.available ?? false,
);

/// Model download progress for one file.
class ModelDownload {
  const ModelDownload(this.file, this.done, this.total);
  final String file;
  final int done;
  final int total;
  double? get fraction => total > 0 ? done / total : null;
}

class VoiceState {
  const VoiceState({
    this.listening = false,
    this.speaking,
    this.download,
    this.notice,
  });

  final bool listening;

  /// The message being read aloud, if any.
  final ChatMessage? speaking;

  /// Set while models download.
  final ModelDownload? download;

  /// Latest failure worth showing; the UI clears it once shown.
  final String? notice;

  VoiceState copyWith({
    bool? listening,
    ChatMessage? Function()? speaking,
    ModelDownload? Function()? download,
    String? Function()? notice,
  }) => VoiceState(
    listening: listening ?? this.listening,
    speaking: speaking != null ? speaking() : this.speaking,
    download: download != null ? download() : this.download,
    notice: notice != null ? notice() : this.notice,
  );
}

/// Which models a voice action needs.
enum VoiceNeed { stt, tts }

/// Thrown when the models for an action are not on the daemon yet.
class VoiceModelsMissing implements Exception {
  const VoiceModelsMissing(this.need);
  final VoiceNeed need;
}

/// Half-duplex: starting to listen silences speech, and speech never starts
/// while listening.
class VoiceController extends Notifier<VoiceState> {
  Dictation? _dictation;
  SpeechPlayback? _playback;

  // Auto-read: the reply being followed and how much of it was handed over.
  ChatMessage? _autoMsg;
  int _autoSent = 0;

  @override
  VoiceState build() {
    ref.listen(chatTranscriptProvider(ChatPath.shardRun), (_, next) {
      _followTranscript(next);
    });
    ref.onDispose(() {
      unawaited(_dictation?.cancel());
      unawaited(_playback?.stop());
    });
    return const VoiceState();
  }

  KwaaiRpcClient get _client => ref.read(kwaaiRpcClientProvider);

  /// Throws [VoiceModelsMissing] when [need]'s models are absent.
  Future<void> _requireModels(VoiceNeed need) async {
    final s = await _client.mediaStatus();
    final ok = switch (need) {
      VoiceNeed.stt => s.sttModelsPresent,
      VoiceNeed.tts => s.ttsModelsPresent,
    };
    if (!ok) throw VoiceModelsMissing(need);
  }

  void clearNotice() => state = state.copyWith(notice: () => null);

  /// Download every missing model, reporting progress through state.
  Future<void> fetchModels() async {
    state = state.copyWith(download: () => const ModelDownload('', 0, 0));
    try {
      await _client.mediaStatus(
        fetchModels: true,
        onProgress: (file, done, total) => state = state.copyWith(
          download: () => ModelDownload(file, done, total),
        ),
      );
      ref.invalidate(mediaStatusProvider);
    } finally {
      state = state.copyWith(download: () => null);
    }
  }

  /// Start dictating into the composer. [base] is the text already there.
  Future<void> startListening({
    required String base,
    required void Function(String text) onText,
    void Function(String text)? onFinal,
  }) async {
    if (_dictation != null) return;
    await stopSpeaking();
    await _requireModels(VoiceNeed.stt);
    final d = await Dictation.start(
      _client,
      base: base,
      onText: onText,
      onFinal: onFinal,
    );
    _dictation = d;
    state = state.copyWith(listening: true);
    d.done.then(
      (_) => _dictationEnded(d, null),
      onError: (Object e) => _dictationEnded(d, e),
    );
  }

  /// Stop the mic; the last utterance is still transcribed.
  Future<void> stopListening() async {
    final d = _dictation;
    if (d == null) return;
    state = state.copyWith(listening: false);
    await d.stop().catchError((Object _) {});
  }

  /// Stop the mic and drop anything not transcribed yet.
  Future<void> cancelListening() async {
    final d = _dictation;
    if (d == null) return;
    _dictation = null;
    state = state.copyWith(listening: false);
    await d.cancel();
  }

  void _dictationEnded(Dictation d, Object? error) {
    if (!identical(_dictation, d)) return;
    _dictation = null;
    state = state.copyWith(
      listening: false,
      notice: error == null || isCancelled(error) ? null : () => '$error',
    );
  }

  /// Read [m] aloud from the start; again on the same message stops it.
  Future<void> toggleSpeak(ChatMessage m) async {
    if (identical(state.speaking, m)) return stopSpeaking();
    await stopSpeaking();
    await _requireModels(VoiceNeed.tts);
    final p = await _startPlayback(m);
    p?.add(m.text);
    p?.finish();
  }

  Future<void> stopSpeaking() async {
    final p = _playback;
    _playback = null;
    _autoMsg = null;
    if (state.speaking != null) state = state.copyWith(speaking: () => null);
    await p?.stop();
  }

  Future<SpeechPlayback?> _startPlayback(ChatMessage m) async {
    if (_dictation != null) return null;
    final SpeechPlayback p;
    try {
      p = await SpeechPlayback.start(_client);
    } catch (e) {
      state = state.copyWith(notice: () => '$e');
      return null;
    }
    _playback = p;
    state = state.copyWith(speaking: () => m);
    p.done.then(
      (_) => _playbackEnded(p, null),
      onError: (Object e) => _playbackEnded(p, e),
    );
    return p;
  }

  void _playbackEnded(SpeechPlayback p, Object? error) {
    if (!identical(_playback, p)) return;
    _playback = null;
    _autoMsg = null;
    state = state.copyWith(
      speaking: () => null,
      notice: error == null || isCancelled(error) ? null : () => '$error',
    );
  }

  void _followTranscript(List<ChatMessage> msgs) {
    final last = msgs.isEmpty ? null : msgs.last;
    final followed = _autoMsg;
    if (followed != null && !msgs.any((m) => identical(m, followed))) {
      // New chat or another conversation opened.
      unawaited(stopSpeaking());
      return;
    }
    if (last == null || last.role != 'assistant') return;
    if (!identical(last, followed)) {
      if (!last.streaming || !ref.read(voiceAutoReadProvider)) return;
      unawaited(_followNew(last));
      return;
    }
    _pushAuto();
  }

  Future<void> _followNew(ChatMessage m) async {
    await stopSpeaking();
    _autoMsg = m;
    _autoSent = 0;
    final p = await _startPlayback(m);
    if (p == null || !identical(_autoMsg, m)) {
      if (identical(_autoMsg, m)) _autoMsg = null;
      return;
    }
    _pushAuto();
  }

  void _pushAuto() {
    final m = _autoMsg;
    final p = _playback;
    if (m == null || p == null || !identical(state.speaking, m)) return;
    if (m.text.length > _autoSent) {
      p.add(m.text.substring(_autoSent));
      _autoSent = m.text.length;
    }
    if (!m.streaming) p.finish();
  }
}

final voiceControllerProvider = NotifierProvider<VoiceController, VoiceState>(
  VoiceController.new,
);
