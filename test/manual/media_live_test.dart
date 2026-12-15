@Tags(['manual'])
library;

// Speech end to end: the GUI's media client against a daemon built with
// `--features voice` and its models fetched. TTS output is fed back to STT.
//
//   KWAAINET_GRPC_PORT=18094 KWAAINET_GRPC_TOKEN_FILE=<home>/run/kwaainet.token \
//   flutter test test/manual/media_live_test.dart --tags manual --run-skipped

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/kwaai_rpc_client.dart';
import 'package:kwaainet_gui/src/chat/session_client.dart';
import 'package:kwaainet_gui/src/media/voice_input.dart';

/// Linear resample of mono s16le.
Uint8List resample(Uint8List s16le, int from, int to) {
  final src = ByteData.sublistView(s16le);
  final n = s16le.length ~/ 2;
  final outN = n * to ~/ from;
  final out = ByteData(outN * 2);
  for (var i = 0; i < outN; i++) {
    final pos = i * from / to;
    final j = pos.floor();
    final a = src.getInt16(j * 2, Endian.little);
    final b = j + 1 < n ? src.getInt16((j + 1) * 2, Endian.little) : a;
    out.setInt16(i * 2, (a + (b - a) * (pos - j)).round(), Endian.little);
  }
  return out.buffer.asUint8List();
}

void main() {
  final client = KwaaiRpcClient();
  tearDownAll(client.close);

  Future<(Uint8List, int, List<String>)> say(String text) async {
    final op = await client.openMedia(pb.MediaOpen(tts: pb.TtsTask()));
    op.sendText(text, end: true);
    final audio = BytesBuilder();
    final segments = <String>[];
    var rate = 0;
    await for (final f in op.frames.timeout(const Duration(seconds: 60))) {
      if (f.hasMediaChunk()) {
        audio.add(f.mediaChunk.data);
        rate = f.mediaChunk.sampleRate;
      } else if (f.hasMediaEvent() &&
          f.mediaEvent.kind == pb.MediaEventKind.SEGMENT_START) {
        segments.add(f.mediaEvent.text);
      }
    }
    return (audio.takeBytes(), rate, segments);
  }

  test('status reports a running worker with models', () async {
    final s = await client.mediaStatus();
    // ignore: avoid_print
    print('status: $s');
    expect(s.available, isTrue);
    expect(s.sttModelsPresent && s.ttsModelsPresent, isTrue);
  });

  test('speech round trip: TTS audio transcribes back', () async {
    const text = 'The quick brown fox jumps over the lazy dog. It was sunny.';
    final (audio, rate, segments) = await say(text);
    expect(rate, 24000);
    expect(segments, hasLength(2));
    expect(audio.length, greaterThan(rate * 2)); // > 1 s

    final pcm16k = resample(audio, rate, kSttSampleRate);
    final op = await client.openMedia(
      pb.MediaOpen(stt: pb.SttTask(partials: true)),
    );
    final kinds = <pb.MediaEventKind>[];
    final finals = <String>[];
    final done = op.frames.forEach((f) {
      if (!f.hasMediaEvent()) return;
      kinds.add(f.mediaEvent.kind);
      if (f.mediaEvent.kind == pb.MediaEventKind.FINAL) {
        finals.add(f.mediaEvent.text);
      }
    });
    final chunker = PcmChunker();
    var samples = 0;
    for (final c in chunker.add(pcm16k)) {
      op.sendAudio(
        c,
        sampleRate: kSttSampleRate,
        captureTsUs: samples * 1000000 ~/ kSttSampleRate,
      );
      samples += c.length ~/ 2;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    op.sendAudio(
      chunker.flush(),
      sampleRate: kSttSampleRate,
      captureTsUs: samples * 1000000 ~/ kSttSampleRate,
      end: true,
    );
    await done.timeout(const Duration(seconds: 60));
    // ignore: avoid_print
    print('events: $kinds\nfinals: $finals');
    expect(kinds.first, pb.MediaEventKind.SPEECH_START);
    expect(finals.join(' ').toLowerCase(), contains('quick brown fox'));
  });

  test('cancel mid-speech ends the op with CANCELLED', () async {
    final op = await client.openMedia(pb.MediaOpen(tts: pb.TtsTask()));
    op.sendText(List.filled(12, 'This sentence is long enough. ').join());
    op.sendText('', end: true);
    final first = Completer<void>();
    Object? error;
    final done = op.frames
        .forEach((f) {
          if (f.hasMediaChunk() && !first.isCompleted) first.complete();
        })
        .catchError((Object e) => error = e);
    await first.future.timeout(const Duration(seconds: 30));
    await op.cancel();
    await done.timeout(const Duration(seconds: 10));
    expect(error, isA<SessionOpError>());
    expect(isCancelled(error!), isTrue);
  });

  test('wrong audio format is refused', () async {
    final op = await client.openMedia(pb.MediaOpen(stt: pb.SttTask()));
    op.sendAudio(Uint8List(640), sampleRate: 44100, captureTsUs: 0, end: true);
    await expectLater(
      op.frames.drain<void>(),
      throwsA(
        isA<SessionOpError>().having(
          (e) => e.code,
          'code',
          pb.Error_Code.INVALID_ARGUMENT.value,
        ),
      ),
    );
  });
}
