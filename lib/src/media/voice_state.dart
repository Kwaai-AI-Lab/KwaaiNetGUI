import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/chat_message.dart';
import '../chat/chat_state.dart';
import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';
import '../daemon/config_file.dart';
import '../daemon/features_state.dart';
import '../settings.dart';
import 'voice_input.dart';
import 'voice_output.dart';
import 'voices.dart';

/// The daemon's speech state, or null while disconnected or when the daemon
/// predates speech.
final mediaStatusProvider = FutureProvider.autoDispose<pb.MediaStatus?>((
  ref,
) async {
  final client = ref.watch(kwaaiRpcClientProvider);
  final conn = ref.watch(kwaaiRpcConnectionProvider).valueOrNull;
  if (conn != RpcConnection.connected) return null;
  final voice = await ref.watch(voiceConfigProvider.future);
  try {
    return await client.mediaStatus(
      ttsVoice: voice.ttsVoice ?? defaultTtsVoice.id,
    );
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
    this.micStarting = false,
    this.speaking,
    this.download,
    this.notice,
  });

  /// The microphone is capturing.
  final bool listening;

  /// Dictation was asked for and the microphone is not capturing yet.
  final bool micStarting;

  /// The message being read aloud, if any.
  final ChatMessage? speaking;

  /// Set while models download.
  final ModelDownload? download;

  /// Latest failure worth showing; the UI clears it once shown.
  final String? notice;

  VoiceState copyWith({
    bool? listening,
    bool? micStarting,
    ChatMessage? Function()? speaking,
    ModelDownload? Function()? download,
    String? Function()? notice,
  }) => VoiceState(
    listening: listening ?? this.listening,
    micStarting: micStarting ?? this.micStarting,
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
  SpeechSink? _playback;

  // Auto-read: the reply being followed and how much of it was handed over.
  ChatMessage? _autoMsg;
  int _autoSent = 0;

  @override
  VoiceState build() {
    ref.listen(chatTranscriptProvider(ChatPath.shardRun), (_, next) {
      followTranscript(next);
    });
    ref.onDispose(() {
      unawaited(_dictation?.cancel());
      unawaited(_playback?.stop());
    });
    return const VoiceState();
  }

  KwaaiRpcClient get _client => ref.read(kwaaiRpcClientProvider);

  // Set before the first await of a start, so a second press, or the other
  // direction, sees the slot taken while permission prompts and op opens run.
  bool _listenPending = false;
  bool _speakPending = false;

  // Per reply: how much was handed to TTS, and replies auto-read leaves
  // alone (speech failed, or the user stopped it).
  final _spoken = Expando<int>();
  final _noAuto = Expando<bool>();

  // Replies seen finished, so one streaming again was continued; and a
  // continued reply waiting for its earlier part's speech to end.
  final _finished = Expando<bool>();
  ChatMessage? _resume;

  // The voice auto-read last reported as unusable.
  String? _autoNoticed;

  bool get _micBusy => _listenPending || _dictation != null;

  /// The reading voice, sent with each request: the speech worker reads its
  /// config only at start, so leaving it unset could read in a stale voice.
  Future<String> _ttsVoice() async =>
      (await ConfigFile.loadVoice()).ttsVoice ?? defaultTtsVoice.id;

  /// Throws [VoiceUnavailable] or [VoiceModelsMissing].
  Future<void> _requireModels(VoiceNeed need) async {
    final voice = await _ttsVoice();
    final s = await _client.mediaStatus(ttsVoice: voice);
    if (!s.available || !s.workerRunning) throw const VoiceUnavailable();
    // A daemon predating voice choice answers for its own voice.
    if (need == VoiceNeed.tts && s.ttsVoice != voice) {
      throw const VoiceUnavailable(
        'This KwaaiNet service cannot change voices; update it.',
      );
    }
    final ok = switch (need) {
      VoiceNeed.stt => s.sttModelsPresent,
      VoiceNeed.tts => s.ttsModelsPresent,
    };
    if (!ok) throw VoiceModelsMissing(need);
  }

  void clearNotice() => state = state.copyWith(notice: () => null);

  /// Download every missing model, reporting progress through state.
  Future<void> fetchModels() =>
      _fetching ??= _fetchModels().whenComplete(() => _fetching = null);

  // One download at a time; a reopened dialog joins the one in flight.
  Future<void>? _fetching;

  Future<void> _fetchModels() async {
    state = state.copyWith(download: () => const ModelDownload('', 0, 0));
    try {
      await _client.mediaStatus(
        fetchModels: true,
        ttsVoice: await _ttsVoice(),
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
    if (_micBusy) return;
    _listenPending = true;
    state = state.copyWith(micStarting: true);
    try {
      await stopSpeaking();
      await _requireModels(VoiceNeed.stt);
      final d = await Dictation.start(
        _client,
        base: base,
        onText: onText,
        onFinal: onFinal,
        // Red only once audio flows: words spoken earlier would be lost.
        onCapturing: () {
          if (_listenPending) {
            state = state.copyWith(micStarting: false, listening: true);
          }
        },
      );
      if (!_listenPending) {
        // Cancelled while starting.
        await d.cancel();
        return;
      }
      _dictation = d;
      d.done.then(
        (_) => _dictationEnded(d, null),
        onError: (Object e) => _dictationEnded(d, e),
      );
    } catch (_) {
      state = state.copyWith(listening: false, micStarting: false);
      rethrow;
    } finally {
      _listenPending = false;
    }
  }

  /// Stop the mic; the last utterance is still transcribed.
  Future<void> stopListening() async {
    final d = _dictation;
    _listenPending = false;
    state = state.copyWith(listening: false, micStarting: false);
    await d?.stop().catchError((Object _) {});
  }

  /// Stop the mic and drop anything not transcribed yet.
  Future<void> cancelListening() async {
    final d = _dictation;
    _dictation = null;
    _listenPending = false;
    if (state.listening || state.micStarting) {
      state = state.copyWith(listening: false, micStarting: false);
    }
    await d?.cancel();
  }

  void _dictationEnded(Dictation d, Object? error) {
    if (!identical(_dictation, d)) return;
    _dictation = null;
    state = state.copyWith(
      listening: false,
      notice: error == null || isCancelled(error) ? null : () => '$error',
    );
  }

  /// Read [m] aloud from the start.
  Future<void> speak(ChatMessage m) async {
    _noAuto[m] = null;
    await stopSpeaking();
    await _requireModels(VoiceNeed.tts);
    final p = await _startPlayback(m);
    p?.add(m.text);
    p?.finish();
  }

  /// The chat's Stop: ends speech, and auto-read leaves this reply alone
  /// even while its last tokens arrive.
  Future<void> stopReading() async {
    final m = state.speaking ?? _autoMsg;
    if (m != null) _noAuto[m] = true;
    await stopSpeaking();
  }

  Future<void> stopSpeaking() async {
    final p = _playback;
    _playback = null;
    _autoMsg = null;
    _resume = null;
    _speakPending = false;
    if (state.speaking != null) state = state.copyWith(speaking: () => null);
    await p?.stop();
  }

  Future<SpeechSink?> _startPlayback(ChatMessage m) async {
    if (_micBusy || _speakPending) return null;
    _speakPending = true;
    state = state.copyWith(speaking: () => m);
    final SpeechSink p;
    try {
      p = await startSpeech(_client, voice: await _ttsVoice());
    } catch (e) {
      _speakPending = false;
      _noAuto[m] = true;
      if (identical(state.speaking, m)) {
        state = state.copyWith(speaking: () => null, notice: () => '$e');
      }
      return null;
    }
    // Stopped, or the mic opened, while starting.
    if (!_speakPending || _micBusy || !identical(state.speaking, m)) {
      _speakPending = false;
      await p.stop();
      return null;
    }
    _speakPending = false;
    _playback = p;
    p.done.then(
      (_) => _playbackEnded(p, m, null),
      onError: (Object e) => _playbackEnded(p, m, e),
    );
    return p;
  }

  void _playbackEnded(SpeechSink p, ChatMessage m, Object? error) {
    if (error != null && !isCancelled(error)) _noAuto[m] = true;
    if (!identical(_playback, p)) return;
    _playback = null;
    _autoMsg = null;
    final resume = _resume;
    _resume = null;
    state = state.copyWith(
      speaking: () => null,
      notice: error == null || isCancelled(error) ? null : () => '$error',
    );
    if (identical(resume, m) &&
        error == null &&
        ref.read(voiceAutoReadProvider) &&
        !_micBusy &&
        !_speakPending) {
      unawaited(_followNew(m));
    }
  }

  @visibleForTesting
  void followTranscript(List<ChatMessage> msgs) {
    final last = msgs.isEmpty ? null : msgs.last;
    final followed = _autoMsg;
    if (followed != null && !msgs.any((m) => identical(m, followed))) {
      // New chat or another conversation opened.
      unawaited(stopSpeaking());
      return;
    }
    if (last == null || last.role != 'assistant') return;
    if (!last.streaming) {
      _finished[last] = true;
    } else if (_finished[last] == true) {
      // Continued: a new answer to read, even if the last part was stopped.
      _finished[last] = null;
      _noAuto[last] = null;
      // Its earlier part may still be playing; read on once that ends.
      if (identical(last, followed) && (_playback?.ended ?? false)) {
        _resume = last;
      }
    }
    if (identical(_resume, last)) return;
    if (!identical(last, followed)) {
      final start =
          !last.streaming ||
          !ref.read(voiceAutoReadProvider) ||
          _noAuto[last] == true ||
          _speakPending ||
          _micBusy;
      if (!start) unawaited(_followNew(last));
      return;
    }
    _pushAuto();
  }

  Future<void> _followNew(ChatMessage m) async {
    await stopSpeaking();
    _autoMsg = m;
    // A continued reply resumes after what was already spoken.
    _autoSent = _spoken[m] ?? 0;
    try {
      await _requireModels(VoiceNeed.tts);
    } catch (e) {
      _noAuto[m] = true;
      if (!identical(_autoMsg, m)) return;
      _autoMsg = null;
      // Once per voice, not on every reply.
      final voice = await _ttsVoice();
      if (_autoNoticed != voice) {
        _autoNoticed = voice;
        state = state.copyWith(
          notice: () => e is VoiceModelsMissing
              ? 'The reading voice is not downloaded yet. Use a reply\'s '
                    'speaker button to download it.'
              : '$e',
        );
      }
      return;
    }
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
    if (m == null || p == null || p.ended || !identical(state.speaking, m)) {
      return;
    }
    if (m.text.length > _autoSent) {
      p.add(m.text.substring(_autoSent));
      _autoSent = m.text.length;
      _spoken[m] = _autoSent;
    }
    if (!m.streaming) p.finish();
  }
}

/// The daemon has no speech service running: not built with voice, turned
/// off with `media.enabled`, or still starting.
class VoiceUnavailable implements Exception {
  const VoiceUnavailable([
    this.message = 'The speech service is not running on the node.',
  ]);
  final String message;
  @override
  String toString() => message;
}

/// Starts speech for one reply; tests swap in a fake.
@visibleForTesting
Future<SpeechSink> Function(KwaaiRpcClient client, {String? voice})
startSpeech = SpeechPlayback.start;

final voiceControllerProvider = NotifierProvider<VoiceController, VoiceState>(
  VoiceController.new,
);
