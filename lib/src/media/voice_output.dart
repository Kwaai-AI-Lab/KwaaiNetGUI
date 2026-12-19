import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';
import '../chat/session_client.dart';

void _log(String msg) => stderr.writeln('[voice] $msg');

Future<void>? _engine;

/// Starts the audio engine once; later callers share the first attempt.
Future<void> ensureAudioEngine() {
  if (SoLoud.instance.isInitialized) return Future.value();
  return _engine ??= SoLoud.instance.init().catchError((Object e) {
    _engine = null;
    throw e;
  });
}

/// Text in, speech out: what auto-read drives.
abstract interface class SpeechSink {
  void add(String text);
  void finish();

  /// [finish] or [stop] was called; later text is ignored.
  bool get ended;
  Future<void> stop();
  Future<void> get done;
}

/// One spoken reply: text goes in with [add], audio plays as the daemon
/// synthesises it, sentence by sentence.
class SpeechPlayback implements SpeechSink {
  SpeechPlayback._(this._op) {
    _sub = _op.frames.listen(_onFrame, onError: _onError, onDone: _onDone);
  }

  static Future<SpeechPlayback> start(
    KwaaiRpcClient client, {
    String? voice,
    bool? quickStart,
  }) async {
    await ensureAudioEngine();
    final op = await client.openMedia(
      pb.MediaOpen(
        tts: pb.TtsTask(voice: voice, quickStart: quickStart),
      ),
    );
    return SpeechPlayback._(op);
  }

  final MediaOperation _op;
  late final StreamSubscription<pb.ServerFrame> _sub;
  final _done = Completer<void>();
  AudioSource? _source;
  SoundHandle? _handle;
  bool _ended = false;

  /// Completes when the audio has finished, been stopped, or failed; a
  /// failure completes with the error.
  @override
  Future<void> get done => _done.future;

  bool get isFinished => _done.isCompleted;

  @override
  bool get ended => _ended;

  @override
  void add(String text) {
    if (!_ended && text.isNotEmpty) _op.sendText(text);
  }

  /// No more text: speak what is left, then end.
  @override
  void finish() {
    if (_ended) return;
    _ended = true;
    _op.sendText('', end: true);
  }

  @override
  Future<void> stop() async {
    if (_done.isCompleted) return;
    _ended = true;
    await _sub.cancel();
    unawaited(_op.cancel().catchError((Object _) {}));
    await _release();
    _complete();
  }

  void _onFrame(pb.ServerFrame f) {
    if (f.whichBody() != pb.ServerFrame_Body.mediaChunk) return;
    final c = f.mediaChunk;
    if (c.data.isEmpty) return;
    try {
      final source = _source ??= SoLoud.instance.setBufferStream(
        sampleRate: c.sampleRate,
        channels: Channels.mono,
        format: BufferType.s16le,
        bufferingType: BufferingType.released,
        bufferingTimeNeeds: 0.2,
      );
      SoLoud.instance.addAudioDataStream(source, Uint8List.fromList(c.data));
      if (_handle == null) {
        _handle = SoLoud.instance.play(source);
        source.allInstancesFinished.first.then((_) => _finishPlayback());
      }
    } catch (e) {
      _onError(e);
    }
  }

  void _onDone() {
    final source = _source;
    if (source == null) {
      _complete();
      return;
    }
    try {
      SoLoud.instance.setDataIsEnded(source);
    } catch (e) {
      _onError(e);
    }
  }

  void _onError(Object e, [StackTrace? _]) {
    if (_done.isCompleted) return;
    _log('speech failed: $e');
    unawaited(_release());
    _done.completeError(e);
  }

  Future<void> _finishPlayback() async {
    await _release();
    _complete();
  }

  Future<void> _release() async {
    final source = _source;
    final handle = _handle;
    _source = null;
    _handle = null;
    try {
      if (handle != null) await SoLoud.instance.stop(handle);
      if (source != null) await SoLoud.instance.disposeSource(source);
    } catch (_) {
      // Already gone: the engine disposes finished handles itself.
    }
  }

  void _complete() {
    if (!_done.isCompleted) _done.complete();
  }
}
