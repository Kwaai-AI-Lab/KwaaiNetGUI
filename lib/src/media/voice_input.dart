import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';
import '../chat/session_client.dart';

/// The daemon's speech-to-text rate; the recorder captures at it directly.
const kSttSampleRate = 16000;

/// Whether the recorder can remove this app's own speech from the mic, so
/// that only the user interrupts a reply. Windows and Linux ignore the request.
final micCancelsEcho = Platform.isMacOS;

/// 100 ms of 16 kHz mono s16le.
const kSttChunkBytes = kSttSampleRate * 2 ~/ 10;

/// Regroups recorder buffers into fixed-size chunks.
class PcmChunker {
  PcmChunker([this.size = kSttChunkBytes]);
  final int size;
  final _pending = BytesBuilder(copy: false);

  List<Uint8List> add(Uint8List bytes) {
    _pending.add(bytes);
    if (_pending.length < size) return const [];
    final all = _pending.takeBytes();
    final whole = all.length - all.length % size;
    if (whole < all.length) _pending.add(Uint8List.sublistView(all, whole));
    return [
      for (var i = 0; i < whole; i += size)
        Uint8List.sublistView(all, i, i + size),
    ];
  }

  /// What is left, trimmed to whole samples.
  Uint8List flush() {
    final rest = _pending.takeBytes();
    return Uint8List.sublistView(rest, 0, rest.length & ~1);
  }
}

/// Composer text while dictating: what was typed before, then each finished
/// utterance, then the one still being spoken.
class DictationText {
  DictationText(this._draft)
    : base = _draft(),
      _typed = _draft(),
      _shown = _draft();

  /// Reads the composer, which the user may edit while the mic is open.
  final String Function() _draft;
  String base;
  String _typed;
  String _shown;
  final _finals = <String>[];
  String _partial = '';
  bool _dropping = false;

  /// The rest of an utterance that [restart] cut short is arriving; it was
  /// already used, so it must not reappear.
  bool get dropping => _dropping;

  /// The text was sent: start again from nothing.
  void restart() {
    _typed = '';
    _clear();
    _shown = '';
  }

  /// Keep what the user typed since the text was last shown: all of it but
  /// the words still being transcribed becomes the base.
  void _keepEdits() {
    final now = _draft();
    if (now == _shown) return;
    final at = _partial.isEmpty ? -1 : now.lastIndexOf(_partial);
    base = at < 0 ? now : now.replaceRange(at, at + _partial.length, '');
    _typed = base;
    _finals.clear();
    _shown = now;
  }

  /// Take back everything dictated, leaving what was typed. Returns that, or
  /// null when nothing was dictated.
  String? forget() {
    if (_finals.isEmpty && _partial.isEmpty) return null;
    _keepEdits();
    _clear();
    return _shown = base;
  }

  void _clear() {
    _dropping = _dropping || _partial.isNotEmpty;
    base = _typed;
    _finals.clear();
    _partial = '';
  }

  /// The utterance being dropped, if any, is over.
  void utteranceEnded() => _dropping = false;

  /// Put [earlier] ahead of everything dictated so far.
  void carry(String earlier) {
    _keepEdits();
    base = [earlier.trim(), base.trim()].where((s) => s.isNotEmpty).join(' ');
  }

  void partial(String t) {
    _keepEdits();
    _partial = t.trim();
    _shown = text;
  }

  void finalText(String t) {
    _keepEdits();
    if (t.trim().isNotEmpty) _finals.add(t.trim());
    _partial = '';
    _shown = text;
  }

  bool get hasSpeech => _finals.isNotEmpty;

  String get text => [
    base.trimRight(),
    ..._finals,
    _partial,
  ].where((s) => s.isNotEmpty).join(' ');
}

/// An open microphone and the text it has produced.
abstract interface class MicSession {
  /// Completes once the last transcript has been delivered.
  Future<void> get done;

  /// The text was sent; keep listening and start again from nothing.
  void restart();

  /// Take back everything dictated; see [DictationText.forget].
  String? forget();

  /// Put [earlier] ahead of what is being dictated.
  void carry(String earlier);

  /// Stop listening; the transcript of the last utterance still arrives.
  Future<void> stop();

  /// Stop and drop whatever has not been transcribed yet.
  Future<void> cancel();
}

/// The microphone streaming into one daemon speech-to-text op.
class Dictation implements MicSession {
  Dictation._(
    this._op,
    this._rec,
    this._text,
    this._onText,
    this._onFinal,
    this._onWords,
    this._onSpeech,
  );

  /// Throws [MicPermissionDenied] when the OS refuses the microphone.
  /// The microphone starts before the op opens and its audio is held until
  /// then, so nothing said after [onCapturing] is lost. [onWords] runs ahead
  /// of [onText] whenever words, not just noise, were heard. [onFinal] gets
  /// each finished utterance alone. [onSpeech] follows the voice detector.
  static Future<Dictation> start(
    KwaaiRpcClient client, {
    required String Function() draft,
    required void Function(String text) onText,
    void Function(String utterance)? onFinal,
    void Function()? onCapturing,
    void Function()? onWords,
    void Function(bool speaking)? onSpeech,
    bool cancelEcho = false,
  }) async {
    final rec = AudioRecorder();
    final chunker = PcmChunker();
    final early = <Uint8List>[];
    Dictation? d;
    StreamSubscription<Uint8List>? mic;
    try {
      if (!await rec.hasPermission()) throw const MicPermissionDenied();
      final audio = await rec.startStream(
        RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: kSttSampleRate,
          numChannels: 1,
          echoCancel: cancelEcho,
        ),
      );
      mic = audio.listen((b) {
        for (final c in chunker.add(b)) {
          final live = d;
          if (live == null) {
            early.add(c);
          } else {
            live._send(c);
          }
        }
      });
      onCapturing?.call();
      final op = await client.openMedia(
        pb.MediaOpen(stt: pb.SttTask(partials: true)),
      );
      try {
        final started =
            Dictation._(
                op,
                rec,
                DictationText(draft),
                onText,
                onFinal,
                onWords,
                onSpeech,
              )
              .._mic = mic
              .._chunker = chunker;
        started._listen();
        // No await between these two: later chunks go straight to the op.
        d = started;
        early.forEach(started._send);
        early.clear();
        return started;
      } catch (_) {
        await op.cancel();
        rethrow;
      }
    } catch (_) {
      await mic?.cancel();
      try {
        await rec.stop();
      } catch (_) {}
      await rec.dispose();
      rethrow;
    }
  }

  final MediaOperation _op;
  final AudioRecorder _rec;
  final DictationText _text;
  final void Function(String) _onText;
  final void Function(String)? _onFinal;
  final void Function()? _onWords;
  final void Function(bool)? _onSpeech;
  late PcmChunker _chunker;
  final _done = Completer<void>();
  StreamSubscription<Uint8List>? _mic;
  int _samples = 0;
  bool _stopping = false;
  bool _micClosed = false;

  @override
  Future<void> get done => _done.future;

  bool get isFinished => _done.isCompleted;

  void _listen() {
    _op.frames.listen(
      _onFrame,
      onError: (Object e) {
        unawaited(_closeMic());
        if (!_done.isCompleted) _done.completeError(e);
      },
      onDone: () {
        unawaited(_closeMic());
        if (!_done.isCompleted) _done.complete();
      },
    );
  }

  void _send(Uint8List bytes, {bool end = false}) {
    _op.sendAudio(
      bytes,
      sampleRate: kSttSampleRate,
      captureTsUs: _samples * 1000000 ~/ kSttSampleRate,
      end: end,
    );
    _samples += bytes.length ~/ 2;
  }

  void _onFrame(pb.ServerFrame f) {
    if (f.whichBody() != pb.ServerFrame_Body.mediaEvent) return;
    final e = f.mediaEvent;
    if (e.kind == pb.MediaEventKind.SPEECH_START) _onSpeech?.call(true);
    if (e.kind == pb.MediaEventKind.SPEECH_END) _onSpeech?.call(false);
    if (_text.dropping) {
      // A FINAL with no words is never sent, so the next start ends it too.
      if (e.kind == pb.MediaEventKind.FINAL ||
          e.kind == pb.MediaEventKind.SPEECH_START) {
        _text.utteranceEnded();
      }
      return;
    }
    final words =
        e.kind == pb.MediaEventKind.PARTIAL ||
        e.kind == pb.MediaEventKind.FINAL;
    if (words && e.text.trim().isNotEmpty) _onWords?.call();
    switch (e.kind) {
      case pb.MediaEventKind.PARTIAL:
        _text.partial(e.text);
        _onText(_text.text);
      case pb.MediaEventKind.FINAL:
        _text.finalText(e.text);
        _onText(_text.text);
        _onFinal?.call(e.text);
      default:
        break;
    }
  }

  @override
  void restart() => _text.restart();

  @override
  String? forget() => _text.forget();

  @override
  void carry(String earlier) => _text.carry(earlier);

  @override
  Future<void> stop() async {
    if (_stopping) return done;
    _stopping = true;
    await _closeMic();
    _send(_chunker.flush(), end: true);
    return done;
  }

  @override
  Future<void> cancel() async {
    _stopping = true;
    await _closeMic();
    await _op.cancel().catchError((Object _) {});
  }

  Future<void> _closeMic() async {
    if (_micClosed) return;
    _micClosed = true;
    final mic = _mic;
    _mic = null;
    await mic?.cancel();
    try {
      await _rec.stop();
    } catch (_) {}
    await _rec.dispose();
  }
}

class MicPermissionDenied implements Exception {
  const MicPermissionDenied();
  @override
  String toString() => 'Microphone access was denied.';
}

/// True for the error a cancelled op ends with.
bool isCancelled(Object e) =>
    e is SessionOpError && e.code == pb.Error_Code.CANCELLED.value;
