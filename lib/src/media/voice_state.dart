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
import 'voice_commands.dart';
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

/// Whether the daemon was built with speech.
final voiceAvailableProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(mediaStatusProvider).valueOrNull?.available ?? false,
);

/// Whether Chat shows the speaker buttons, and the microphone.
final ttsAvailableProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(voiceTtsOnProvider) && ref.watch(voiceAvailableProvider),
);
final sttAvailableProvider = Provider.autoDispose<bool>(
  (ref) => ref.watch(voiceSttOnProvider) && ref.watch(voiceAvailableProvider),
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
    this.micArmed = false,
    this.speaking,
    this.download,
    this.notice,
  });

  /// The microphone is capturing.
  final bool listening;

  /// Dictation was asked for and the microphone is not capturing yet.
  final bool micStarting;

  /// The microphone is off and turns back on once the reply is over.
  final bool micArmed;

  /// The message being read aloud, if any.
  final ChatMessage? speaking;

  /// Set while models download.
  final ModelDownload? download;

  /// Latest failure worth showing; the UI clears it once shown.
  final String? notice;

  VoiceState copyWith({
    bool? listening,
    bool? micStarting,
    bool? micArmed,
    ChatMessage? Function()? speaking,
    ModelDownload? Function()? download,
    String? Function()? notice,
  }) => VoiceState(
    listening: listening ?? this.listening,
    micStarting: micStarting ?? this.micStarting,
    micArmed: micArmed ?? this.micArmed,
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
/// while listening. [MicRearm.always] lifts the second half, and words heard
/// then interrupt the reply.
class VoiceController extends Notifier<VoiceState> {
  MicSession? _dictation;
  SpeechSink? _playback;

  // Auto-read: the reply being followed and how much of it was handed over.
  ChatMessage? _autoMsg;
  int _autoSent = 0;

  // A reply with no text yet, while the voice is not to load before it has.
  ChatMessage? _awaitingText;

  @override
  VoiceState build() {
    ref.listen(chatTranscriptProvider(ChatPath.shardRun), (_, next) {
      followTranscript(next);
    });
    // How an open mic behaves is fixed when it opens.
    ref.listen(voiceMicRearmProvider, (_, _) => unawaited(cancelListening()));
    ref.listen(voiceMicTimeoutProvider, (_, _) => _watchSilence());
    ref.listen(voiceAutoReadProvider, (_, on) {
      if (!on) unawaited(stopSpeaking().then((_) => _maybeRearm()));
    });
    ref.listen(voiceSttOnProvider, (_, on) {
      if (!on) unawaited(cancelListening());
    });
    ref.listen(voiceTtsOnProvider, (_, on) {
      if (!on) unawaited(stopReading());
    });
    ref.onDispose(() {
      _silence?.cancel();
      unawaited(_dictation?.cancel());
      unawaited(_playback?.stop());
      _playback = null; // its end is no longer ours to handle
    });
    return const VoiceState();
  }

  KwaaiRpcClient get _client => ref.read(kwaaiRpcClientProvider);

  // Set before the first await of a start, so a second press, or the other
  // direction, sees the slot taken while permission prompts and op opens run.
  bool _listenPending = false;

  // Bumped when the mic is cancelled: transcripts still in flight are dropped.
  int _micRun = 0;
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

  // The open mic keeps listening while replies are written and read.
  bool _duplex = false;

  bool get _micBlocksSpeech => _micBusy && !_duplex;

  bool get _autoRead =>
      ref.read(voiceAutoReadProvider) && ref.read(voiceTtsOnProvider);

  // Ends a conversation once nobody is talking.
  Timer? _silence;
  late DateTime _silenceEnds;
  bool _hearing = false;

  // Shows text in the composer the mic was opened for.
  void Function(String text)? _showText;

  // Reopens the mic as it was last opened, and the reply it waits for.
  Future<void> Function()? _reopenMic;
  ChatMessage? _armedReply;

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

  /// Start dictating into the composer. [draft] reads the text already
  /// there; [onSend] sends it once an utterance ends, when that is wanted.
  Future<void> startListening({
    required String Function() draft,
    required void Function(String text) onText,
    required void Function() onSend,
  }) async {
    if (_micBusy) return;
    _listenPending = true;
    final run = ++_micRun;
    bool live() => run == _micRun;
    _duplex = ref.read(voiceMicRearmProvider) == MicRearm.always;
    _showText = onText;
    _reopenMic = () =>
        startListening(draft: draft, onText: onText, onSend: onSend);
    state = state.copyWith(micStarting: true, micArmed: false);
    try {
      // An open conversation would otherwise read the reply on.
      await (_duplex ? stopReading() : stopSpeaking());
      await _requireModels(VoiceNeed.stt);
      final d = await startDictation(
        _client,
        draft: draft,
        onText: (t) {
          if (live()) onText(t);
        },
        onFinal: (utterance) {
          if (!live()) return;
          if (_duplex && _obey(utterance)) return;
          if (_duplex || ref.read(voiceAutoSendProvider) == true) onSend();
        },
        onWords: () {
          if (!live()) return;
          if (_duplex) _interrupt();
          _watchSilence();
        },
        onSpeech: (speaking) {
          if (live()) _heard(speaking);
        },
        cancelEcho: _duplex,
        // Red only once audio flows: words spoken earlier would be lost.
        onCapturing: () {
          if (live() && _listenPending) {
            state = state.copyWith(micStarting: false, listening: true);
            _hearing = false;
            _watchSilence();
          }
        },
      );
      if (!live() || !_listenPending) {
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
      if (live()) {
        state = state.copyWith(listening: false, micStarting: false);
      }
      rethrow;
    } finally {
      if (live()) _listenPending = false;
    }
  }

  /// Stop the mic; the last utterance is still transcribed.
  Future<void> stopListening() async {
    final d = _dictation;
    _listenPending = false;
    state = state.copyWith(
      listening: false,
      micStarting: false,
      micArmed: false,
    );
    await d?.stop().catchError((Object _) {});
  }

  /// Stop the mic and drop anything not transcribed yet.
  Future<void> cancelListening() async {
    final d = _dictation;
    _dictation = null;
    _listenPending = false;
    _micRun++;
    _silence?.cancel();
    _silence = null;
    if (state.listening || state.micStarting || state.micArmed) {
      state = state.copyWith(
        listening: false,
        micStarting: false,
        micArmed: false,
      );
    }
    await d?.cancel();
  }

  /// The composer was emptied, by sending it ([sent]) or by a new chat.
  void composerCleared({required bool sent}) {
    final d = _dictation;
    if (_duplex && d != null) {
      d.restart();
      return;
    }
    // A mic the user already switched off stays off.
    final rearm =
        sent &&
        (ref.read(voiceMicRearmProvider) ?? MicRearm.never) != MicRearm.never &&
        (state.listening || state.micStarting || state.micArmed);
    // Anything still being transcribed would land in the cleared field.
    unawaited(cancelListening());
    if (!rearm) return;
    _armedReply = null;
    state = state.copyWith(micArmed: true);
  }

  bool get _writing => ref.read(chatStreamingProvider(ChatPath.shardRun));

  bool get _replying => _writing || state.speaking != null || _autoMsg != null;

  /// The user spoke over the reply.
  void _interrupt() {
    if (!_replying) return;
    final msgs = ref.read(chatTranscriptProvider(ChatPath.shardRun));
    // Nothing answered yet: this is the same question after a pause.
    if (_writing && msgs.last.text.trim().isEmpty && msgs.length > 1) {
      _dictation?.carry(msgs[msgs.length - 2].text);
    }
    _stopReply();
  }

  /// Stop writing the reply and reading it.
  void _stopReply() {
    unawaited(stopReading());
    if (!_writing) return;
    ref.read(chatTranscriptProvider(ChatPath.shardRun).notifier).cancel();
  }

  /// Acts on a spoken command. False when [utterance] is a message.
  bool _obey(String utterance) {
    switch (parseVoiceCommand(utterance)) {
      case null:
        return false;
      case VoiceCommand.quiet:
        // Its words already interrupted the reply.
        _forgetDictated();
      case VoiceCommand.end:
        unawaited(endConversation());
    }
    return true;
  }

  void _forgetDictated() {
    final typed = _dictation?.forget();
    if (typed != null) _showText?.call(typed);
  }

  /// Whether the mic is open in [MicRearm.always].
  bool get inConversation => _duplex && state.listening;

  /// Close the mic and stop the reply; anything half-heard is not sent.
  Future<void> endConversation() async {
    _forgetDictated();
    final closed = cancelListening();
    _stopReply();
    await closed;
  }

  // Long enough for the last words to be transcribed.
  static const _transcribing = Duration(seconds: 3);

  /// Restarts the silence timeout. Replies do not count as silence.
  void _watchSilence() {
    _silence?.cancel();
    _silence = null;
    if (!inConversation) return;
    final secs = ref.read(voiceMicTimeoutProvider) ?? defaultMicTimeoutSecs;
    if (secs == 0) return;
    _silenceEnds = DateTime.now().add(Duration(seconds: secs));
    _silence = Timer(Duration(seconds: secs), _onSilence);
  }

  void _onSilence() {
    if (!inConversation || _hearing) return; // [_heard] takes over
    if (_replying) {
      _watchSilence();
    } else {
      unawaited(cancelListening());
    }
  }

  /// Speech, words or not, began or ended. Noise only defers the timeout.
  void _heard(bool speaking) {
    _hearing = speaking;
    if (speaking || _silence == null) return;
    final left = _silenceEnds.difference(DateTime.now());
    _silence!.cancel();
    _silence = Timer(left > _transcribing ? left : _transcribing, _onSilence);
  }

  void _trackArmedReply(List<ChatMessage> msgs) {
    if (!state.micArmed) return;
    final reply = _armedReply;
    if (reply == null) {
      final last = msgs.isEmpty ? null : msgs.last;
      if (last != null && last.role == 'assistant' && last.streaming) {
        _armedReply = last;
      }
    } else if (reply.error != null || !msgs.any((m) => identical(m, reply))) {
      // Failed, or another conversation is open.
      state = state.copyWith(micArmed: false);
    }
  }

  /// Opens the mic again once the awaited reply is written and read.
  void _maybeRearm() {
    final reply = _armedReply;
    if (!state.micArmed ||
        reply == null ||
        reply.streaming ||
        state.speaking != null ||
        _autoMsg != null ||
        _speakPending ||
        _micBusy) {
      return;
    }
    state = state.copyWith(micArmed: false);
    unawaited(
      _reopenMic?.call().catchError((Object e) {
        state = state.copyWith(notice: () => '$e');
      }),
    );
  }

  void _dictationEnded(MicSession d, Object? error) {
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
    try {
      await _requireModels(VoiceNeed.tts);
      final p = await _startPlayback(m);
      p?.add(m.text);
      p?.finish();
    } finally {
      _maybeRearm(); // if nothing is being read after all
    }
  }

  /// The chat's Stop: ends speech, and auto-read leaves this reply alone
  /// even while its last tokens arrive.
  Future<void> stopReading() async {
    final m = state.speaking ?? _autoMsg;
    if (m != null) _noAuto[m] = true;
    await stopSpeaking();
    _maybeRearm();
    _watchSilence();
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
    if (_micBlocksSpeech || _speakPending) return null;
    _speakPending = true;
    state = state.copyWith(speaking: () => m);
    final SpeechSink p;
    try {
      final config = await ConfigFile.loadVoice();
      p = await startSpeech(
        _client,
        voice: config.ttsVoice ?? defaultTtsVoice.id,
        quickStart: config.quickStart ?? false,
      );
    } catch (e) {
      _speakPending = false;
      _noAuto[m] = true;
      if (identical(state.speaking, m)) {
        state = state.copyWith(speaking: () => null, notice: () => '$e');
      }
      return null;
    }
    // Stopped, or the mic opened, while starting.
    if (!_speakPending || _micBlocksSpeech || !identical(state.speaking, m)) {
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
        _autoRead &&
        !_micBlocksSpeech &&
        !_speakPending) {
      unawaited(_followNew(m));
      return;
    }
    _maybeRearm();
    _watchSilence();
  }

  @visibleForTesting
  void followTranscript(List<ChatMessage> msgs) {
    _trackArmedReply(msgs);
    _readTranscript(msgs);
    _maybeRearm();
    _watchSilence();
  }

  void _readTranscript(List<ChatMessage> msgs) {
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
      // Opening speech is what loads the voice.
      if (last.streaming &&
          last.text.isEmpty &&
          !(ref.read(voicePreloadProvider) ?? true)) {
        _awaitingText = last;
        return;
      }
      final awaited = identical(_awaitingText, last);
      _awaitingText = null;
      final skip =
          (!last.streaming && (!awaited || last.text.isEmpty)) ||
          !_autoRead ||
          _noAuto[last] == true ||
          _speakPending ||
          _micBlocksSpeech;
      if (!skip) unawaited(_followNew(last));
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
      _maybeRearm();
      return;
    }
    // Stopped or interrupted while checking.
    if (!identical(_autoMsg, m)) return;
    final p = await _startPlayback(m);
    if (p == null || !identical(_autoMsg, m)) {
      if (identical(_autoMsg, m)) _autoMsg = null;
      _maybeRearm();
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
Future<SpeechSink> Function(
  KwaaiRpcClient client, {
  String? voice,
  bool? quickStart,
})
startSpeech = SpeechPlayback.start;

/// Opens the microphone; tests swap in a fake.
@visibleForTesting
Future<MicSession> Function(
  KwaaiRpcClient client, {
  required String Function() draft,
  required void Function(String text) onText,
  void Function(String utterance)? onFinal,
  void Function()? onCapturing,
  void Function()? onWords,
  void Function(bool speaking)? onSpeech,
  bool cancelEcho,
})
startDictation = Dictation.start;

final voiceControllerProvider = NotifierProvider<VoiceController, VoiceState>(
  VoiceController.new,
);
