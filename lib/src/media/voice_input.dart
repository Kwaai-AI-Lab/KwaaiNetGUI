import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';
import '../chat/session_client.dart';

/// The daemon's speech-to-text rate; the recorder captures at it directly.
const kSttSampleRate = 16000;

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
  DictationText(this.base);
  final String base;
  final _finals = <String>[];
  String _partial = '';

  void partial(String t) => _partial = t.trim();

  void finalText(String t) {
    if (t.trim().isNotEmpty) _finals.add(t.trim());
    _partial = '';
  }

  bool get hasSpeech => _finals.isNotEmpty;

  String get text => [
    base.trimRight(),
    ..._finals,
    _partial,
  ].where((s) => s.isNotEmpty).join(' ');
}

/// The microphone streaming into one daemon speech-to-text op.
class Dictation {
  Dictation._(this._op, this._rec, this._text, this._onText, this._onFinal);

  /// Throws [MicPermissionDenied] when the OS refuses the microphone.
  static Future<Dictation> start(
    KwaaiRpcClient client, {
    required String base,
    required void Function(String text) onText,
    void Function(String text)? onFinal,
  }) async {
    final rec = AudioRecorder();
    try {
      if (!await rec.hasPermission()) throw const MicPermissionDenied();
      final op = await client.openMedia(
        pb.MediaOpen(stt: pb.SttTask(partials: true)),
      );
      try {
        final d = Dictation._(op, rec, DictationText(base), onText, onFinal);
        await d._run();
        return d;
      } catch (_) {
        await op.cancel();
        rethrow;
      }
    } catch (_) {
      await rec.dispose();
      rethrow;
    }
  }

  final MediaOperation _op;
  final AudioRecorder _rec;
  final DictationText _text;
  final void Function(String) _onText;
  final void Function(String)? _onFinal;
  final _chunker = PcmChunker();
  final _done = Completer<void>();
  StreamSubscription<Uint8List>? _mic;
  int _samples = 0;
  bool _stopping = false;
  bool _micClosed = false;

  /// Completes once the daemon has delivered the last transcript.
  Future<void> get done => _done.future;

  bool get isFinished => _done.isCompleted;

  Future<void> _run() async {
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
    final audio = await _rec.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: kSttSampleRate,
        numChannels: 1,
      ),
    );
    _mic = audio.listen((b) {
      for (final c in _chunker.add(b)) {
        _send(c);
      }
    });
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
    switch (e.kind) {
      case pb.MediaEventKind.PARTIAL:
        _text.partial(e.text);
        _onText(_text.text);
      case pb.MediaEventKind.FINAL:
        _text.finalText(e.text);
        _onText(_text.text);
        _onFinal?.call(_text.text);
      default:
        break;
    }
  }

  /// Stop listening; the transcript of the last utterance still arrives.
  Future<void> stop() async {
    if (_stopping) return done;
    _stopping = true;
    await _closeMic();
    _send(_chunker.flush(), end: true);
    return done;
  }

  /// Stop and drop whatever has not been transcribed yet.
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
