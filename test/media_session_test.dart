import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc.dart';

import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/generated/kwaai.pbgrpc.dart' as pbgrpc;
import 'package:kwaainet_gui/src/chat/session_client.dart';
import 'package:kwaainet_gui/src/media/voice_input.dart';

/// Media ops against an in-process Session server that records every frame.
void main() {
  group('over Session', () {
    late Server server;
    late _MediaService service;
    late ClientChannel channel;
    late SessionClient session;

    setUp(() async {
      service = _MediaService();
      server = Server.create(services: [service]);
      await server.serve(address: InternetAddress.loopbackIPv4, port: 0);
      channel = ClientChannel(
        InternetAddress.loopbackIPv4,
        port: server.port!,
        options: const ChannelOptions(
          credentials: ChannelCredentials.insecure(),
        ),
      );
      session = SessionClient(pbgrpc.KwaaiNetClient(channel));
    });

    tearDown(() async {
      await session.close();
      await channel.shutdown();
      await server.shutdown();
    });

    test('text follows the open under its id; audio comes back', () async {
      final op = session.openMedia(pb.MediaOpen(tts: pb.TtsTask()));
      final frames = op.frames.toList();
      op.sendText('Hello. ');
      op.sendText('', end: true);

      final got = await frames.timeout(const Duration(seconds: 5));
      expect(got.map((f) => f.whichBody()), [
        pb.ServerFrame_Body.mediaChunk,
        pb.ServerFrame_Body.done,
      ]);
      expect(service.frames.map((f) => f.id.toInt()).toSet(), {op.id});
      expect(service.frames.map((f) => f.whichBody()), [
        pb.ClientFrame_Body.mediaOpen,
        pb.ClientFrame_Body.mediaText,
        pb.ClientFrame_Body.mediaText,
      ]);
      expect(service.frames.last.mediaText.end, isTrue);
    });

    test(
      'audio carries the stt format, and nothing is sent after Done',
      () async {
        final op = session.openMedia(pb.MediaOpen(stt: pb.SttTask()));
        final frames = op.frames.toList();
        op.sendAudio(
          Uint8List(kSttChunkBytes),
          sampleRate: kSttSampleRate,
          captureTsUs: 100000,
          end: true,
        );
        await frames.timeout(const Duration(seconds: 5));
        op.sendAudio(Uint8List(2), sampleRate: kSttSampleRate, captureTsUs: 0);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(service.frames, hasLength(2));
        final c = service.frames.last.mediaChunk;
        expect(c.kind, pb.MediaKind.MEDIA_KIND_AUDIO);
        expect(c.format, pb.MediaFormat.MEDIA_FORMAT_PCM_S16LE);
        expect(c.sampleRate, kSttSampleRate);
        expect(c.channels, 1);
        expect(c.captureTsUs.toInt(), 100000);
        expect(c.data, hasLength(kSttChunkBytes));
        expect(c.end, isTrue);
      },
    );
  });

  group('PcmChunker', () {
    test('regroups uneven buffers into whole chunks', () {
      final c = PcmChunker(4);
      expect(c.add(Uint8List.fromList([1, 2, 3])), isEmpty);
      final out = c.add(Uint8List.fromList([4, 5, 6, 7, 8, 9, 10]));
      expect(out.map((b) => b.toList()), [
        [1, 2, 3, 4],
        [5, 6, 7, 8],
      ]);
      expect(c.flush().toList(), [9, 10]);
    });

    test('flush drops a dangling half sample', () {
      final c = PcmChunker(4)..add(Uint8List.fromList([1, 2, 3]));
      expect(c.flush().toList(), [1, 2]);
      expect(c.flush(), isEmpty);
    });
  });

  group('DictationText', () {
    test('appends utterances after what was typed', () {
      var composer = 'Draft: ';
      final t = DictationText(() => composer);
      t.partial('hello wor');
      composer = t.text;
      expect(t.text, 'Draft: hello wor');
      t.finalText(' Hello world. ');
      composer = t.text;
      t.partial('next');
      composer = t.text;
      expect(t.text, 'Draft: Hello world. next');
      t.finalText('');
      expect(t.text, 'Draft: Hello world.');
    });

    test('text typed while listening is kept', () {
      var composer = '';
      final t = DictationText(() => composer);
      composer = 'https://x.y';
      composer = (t..partial('sum')).text;
      expect(composer, 'https://x.y sum');
      composer = 'See https://x.y sum';
      composer = (t..finalText('Summarise this.')).text;
      expect(composer, 'See https://x.y Summarise this.');
      composer = 'See https://x.y Summarise it.';
      composer = (t..partial('thanks')).text;
      expect(t.forget(), 'See https://x.y Summarise it.');
    });

    test('an empty draft gets no leading space', () {
      final t = DictationText(() => '')..finalText('Hi.');
      expect(t.text, 'Hi.');
    });
  });
}

class _MediaService extends pbgrpc.KwaaiNetServiceBase {
  final frames = <pb.ClientFrame>[];
  final _out = StreamController<pb.ServerFrame>();

  @override
  Stream<pb.ServerFrame> session(
    ServiceCall call,
    Stream<pb.ClientFrame> incoming,
  ) {
    incoming.listen(
      (f) {
        frames.add(f);
        final ended =
            (f.hasMediaText() && f.mediaText.end) ||
            (f.hasMediaChunk() && f.mediaChunk.end);
        if (!ended) return;
        if (f.hasMediaText()) {
          _out.add(
            pb.ServerFrame()
              ..id = f.id
              ..mediaChunk = pb.MediaChunk(sampleRate: 24000, data: [0, 0]),
          );
        }
        _out.add(
          pb.ServerFrame()
            ..id = f.id
            ..done = pb.Done(),
        );
      },
      onError: (Object _) => _out.close(),
      onDone: _out.close,
    );
    return _out.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
