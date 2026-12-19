import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/chat_message.dart';
import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/kwaai_rpc_client.dart';
import 'package:kwaainet_gui/src/media/voice_output.dart';
import 'package:kwaainet_gui/src/media/voice_state.dart';
import 'package:kwaainet_gui/src/settings.dart';

class _Client extends KwaaiRpcClient {
  _Client() {
    setProbingEnabled(false);
  }

  /// Every voice is downloaded.
  @override
  Future<pb.MediaStatus> mediaStatus({
    bool fetchModels = false,
    String? ttsVoice,
    void Function(String file, int done, int total)? onProgress,
  }) async => pb.MediaStatus(
    available: true,
    workerRunning: true,
    ttsModelsPresent: true,
    ttsVoice: ttsVoice,
  );
}

/// Mirrors SpeechPlayback: text after finish or stop is dropped.
class _Sink implements SpeechSink {
  final text = StringBuffer();
  final _done = Completer<void>();
  @override
  bool ended = false;

  @override
  void add(String t) {
    if (!ended) text.write(t);
  }

  @override
  void finish() => ended = true;

  @override
  Future<void> stop() async {
    ended = true;
    if (!_done.isCompleted) _done.complete();
  }

  @override
  Future<void> get done => _done.future;

  /// The audio runs out.
  void played() => _done.complete();
}

void main() {
  late ProviderContainer c;
  late VoiceController voice;
  late List<_Sink> sinks;
  final user = ChatMessage(role: 'user', text: 'hi');

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() {
    sinks = [];
    startSpeech = (_, {voice, quickStart}) async {
      final s = _Sink();
      sinks.add(s);
      return s;
    };
    c = ProviderContainer(
      overrides: [
        kwaaiRpcClientProvider.overrideWithValue(_Client()),
        voiceAutoReadProvider.overrideWith((_) => true),
      ],
    );
    voice = c.read(voiceControllerProvider.notifier);
  });

  tearDown(() {
    c.dispose();
    startSpeech = SpeechPlayback.start;
  });

  Future<void> show(ChatMessage m) async {
    voice.followTranscript([user, m]);
    await settle();
  }

  test('a reply continued while its end still plays is read next', () async {
    final m = ChatMessage(role: 'assistant', text: 'One.', streaming: true);
    await show(m);
    await show(m..streaming = false); // the token limit
    m
      ..streaming = true
      ..text += ' Two.';
    await show(m);
    await show(m..streaming = false);
    expect(sinks, hasLength(1), reason: 'waits for the first part to end');

    sinks.single.played();
    await settle();
    expect(sinks.map((s) => '${s.text}'), ['One.', ' Two.']);
    expect(sinks.last.ended, isTrue);
  });

  test('a reply continued after Stop is read from the continuation', () async {
    final m = ChatMessage(role: 'assistant', text: 'One.', streaming: true);
    await show(m);
    await voice.stopReading();
    await show(m..streaming = false);

    m
      ..streaming = true
      ..text += ' Two.';
    await show(m);
    expect(sinks.map((s) => '${s.text}'), ['One.', ' Two.']);
  });

  test('a finished reply is not read again without a continue', () async {
    final m = ChatMessage(role: 'assistant', text: 'One.', streaming: true);
    await show(m);
    await show(m..streaming = false);
    sinks.single.played();
    await settle();
    await show(m);
    expect(sinks, hasLength(1));
  });

  group('loading the voice', () {
    test('starts with the send, before the reply has text', () async {
      await show(ChatMessage(role: 'assistant', text: '', streaming: true));
      expect(sinks, hasLength(1));
    });

    test('off: waits for text, even when it arrives all at once', () async {
      c.read(voicePreloadProvider.notifier).state = false;
      final m = ChatMessage(role: 'assistant', text: '', streaming: true);
      await show(m);
      expect(sinks, isEmpty);
      m
        ..text = 'Hi.'
        ..streaming = false;
      await show(m);
      expect('${sinks.single.text}', 'Hi.');
      expect(sinks.single.ended, isTrue);

      sinks.single.played();
      await settle();
      await show(m);
      expect(sinks, hasLength(1), reason: 'read once');
    });
  });
}
