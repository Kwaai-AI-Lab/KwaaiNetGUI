import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/chat_message.dart';
import 'package:kwaainet_gui/src/chat/chat_state.dart';
import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/chat/kwaai_rpc_client.dart';
import 'package:kwaainet_gui/src/media/voice_input.dart';
import 'package:kwaainet_gui/src/media/voice_output.dart';
import 'package:kwaainet_gui/src/media/voice_state.dart';
import 'package:kwaainet_gui/src/settings.dart';

class _Client extends KwaaiRpcClient {
  _Client() {
    setProbingEnabled(false);
  }

  @override
  Future<pb.MediaStatus> mediaStatus({
    bool fetchModels = false,
    String? ttsVoice,
    void Function(String file, int done, int total)? onProgress,
  }) async => pb.MediaStatus(
    available: true,
    workerRunning: true,
    sttModelsPresent: true,
    ttsModelsPresent: true,
    ttsVoice: ttsVoice,
  );
}

class _Transcript extends ChatTranscriptNotifier {
  int cancels = 0;

  @override
  List<ChatMessage> build(ChatPath arg) => [];

  void show(List<ChatMessage> msgs) => state = [...msgs];

  @override
  void cancel() {
    cancels++;
    state.last.streaming = false;
    show(state);
  }
}

class _Sink implements SpeechSink {
  final _done = Completer<void>();
  @override
  bool ended = false;
  @override
  void add(String t) {}
  @override
  void finish() => ended = true;
  @override
  Future<void> stop() async {
    ended = true;
    played();
  }

  @override
  Future<void> get done => _done.future;
  void played() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// The microphone, with the daemon's transcripts spoken by the test.
class _Mic implements MicSession {
  _Mic(
    String Function() draft,
    this.onText,
    this.onFinal,
    this.onWords,
    this.onSpeech,
    this.cancelEcho,
  ) : text = DictationText(draft);

  final DictationText text;
  final void Function(String) onText;
  final void Function(String)? onFinal;
  final void Function()? onWords;
  final void Function(bool)? onSpeech;
  final bool cancelEcho;
  final _done = Completer<void>();
  bool get open => !_done.isCompleted;

  void hear(String words) {
    onWords?.call();
    text.partial(words);
    onText(text.text);
  }

  void pause(String words) {
    onWords?.call();
    text.finalText(words);
    onText(text.text);
    onFinal?.call(words);
  }

  @override
  Future<void> get done => _done.future;
  @override
  void restart() => text.restart();
  @override
  String? forget() => text.forget();
  @override
  void carry(String earlier) => text.carry(earlier);
  @override
  Future<void> stop() async => cancel();
  @override
  Future<void> cancel() async {
    if (open) _done.complete();
  }
}

void main() {
  late ProviderContainer c;
  late VoiceController voice;
  late _Transcript chat;
  late List<_Mic> mics;
  late List<_Sink> sinks;
  late String composer;
  late List<String> sent;
  late ChatMessage reply;

  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void start({MicRearm? rearm, bool autoRead = false}) {
    c = ProviderContainer(
      overrides: [
        kwaaiRpcClientProvider.overrideWithValue(_Client()),
        chatTranscriptProvider.overrideWith(_Transcript.new),
        voiceAutoReadProvider.overrideWith((_) => autoRead),
        voiceAutoSendProvider.overrideWith((_) => true),
        voiceMicRearmProvider.overrideWith((_) => rearm),
      ],
    );
    voice = c.read(voiceControllerProvider.notifier);
    chat = c.read(
      chatTranscriptProvider(ChatPath.shardRun).notifier,
    ) as _Transcript;
  }

  VoiceState state() => c.read(voiceControllerProvider);

  // What the composer does on Send.
  void send() {
    sent.add(composer);
    final question = ChatMessage(role: 'user', text: composer);
    composer = '';
    voice.composerCleared(sent: true);
    reply = ChatMessage(role: 'assistant', text: '', streaming: true);
    chat.show([question, reply]);
  }

  Future<void> listen() => voice.startListening(
    draft: () => composer,
    onText: (t) => composer = t,
    onSend: send,
  );

  Future<void> finishReply() async {
    reply
      ..text += 'Answer.'
      ..streaming = false;
    chat.show(c.read(chatTranscriptProvider(ChatPath.shardRun)));
    await settle();
  }

  setUp(() {
    mics = [];
    sinks = [];
    sent = [];
    composer = '';
    startSpeech = (_, {voice, quickStart}) async {
      sinks.add(_Sink());
      return sinks.last;
    };
    startDictation =
        (
          _, {
          required draft,
          required onText,
          onFinal,
          onCapturing,
          onWords,
          onSpeech,
          cancelEcho = false,
        }) async {
          mics.add(_Mic(draft, onText, onFinal, onWords, onSpeech, cancelEcho));
          onCapturing?.call();
          return mics.last;
        };
  });

  tearDown(() {
    c.dispose();
    startSpeech = SpeechPlayback.start;
    startDictation = Dictation.start;
  });

  test('unset: the mic stays off after a dictated message', () async {
    start();
    await listen();
    expect(mics.single.cancelEcho, isFalse);
    mics.single.pause('Hi.');
    await finishReply();
    expect(sent, ['Hi.']);
    expect(mics, hasLength(1));
    expect(mics.single.open, isFalse);
    expect(state().micArmed, isFalse);
  });

  group('after the reply', () {
    test('the mic waits for the reply to be read', () async {
      start(rearm: MicRearm.afterReply, autoRead: true);
      await listen();
      mics.single.pause('Hi.');
      await settle();
      expect(state().micArmed, isTrue);
      expect(state().listening, isFalse);

      await finishReply();
      expect(mics, hasLength(1), reason: 'still being read');
      sinks.single.played();
      await settle();
      expect(mics, hasLength(2));
      expect(state().listening, isTrue);
      expect(state().micArmed, isFalse);

      mics.last.pause('And you?');
      expect(sent, ['Hi.', 'And you?'], reason: 'nothing left over');
    });

    test('without reading aloud it waits for the text', () async {
      start(rearm: MicRearm.afterReply);
      await listen();
      mics.single.pause('Hi.');
      await settle();
      expect(mics, hasLength(1));
      await finishReply();
      expect(mics, hasLength(2));
    });

    test('a typed message leaves the mic off', () async {
      start(rearm: MicRearm.afterReply);
      composer = 'typed';
      send();
      await finishReply();
      expect(mics, isEmpty);
    });

    test('switching the mic off while it waits is respected', () async {
      start(rearm: MicRearm.afterReply);
      await listen();
      mics.single.pause('Hi.');
      await voice.cancelListening();
      await finishReply();
      expect(mics, hasLength(1));
    });

    test('a transcript still in flight when sending is dropped', () async {
      start(rearm: MicRearm.afterReply);
      await listen();
      mics.single.hear('hello wor');
      send();
      mics.single.hear('hello world'); // the op is still closing
      expect(composer, '');
      await finishReply();
      mics.last.pause('Next.');
      expect(sent, ['hello wor', 'Next.']);
    });

    test('turning reading off mid-reply still turns the mic on', () async {
      start(rearm: MicRearm.afterReply, autoRead: true);
      await listen();
      mics.single.pause('Hi.');
      await settle();
      await finishReply();
      expect(state().speaking, isNotNull);
      c.read(voiceAutoReadProvider.notifier).state = false;
      await settle();
      expect(sinks.single.ended, isTrue);
      expect(mics, hasLength(2));
    });

    test('a speaker button that fails still turns the mic on', () async {
      start(rearm: MicRearm.afterReply, autoRead: true);
      await listen();
      mics.single.pause('Hi.');
      await settle();
      await finishReply();
      startSpeech = (_, {voice, quickStart}) async => throw 'no voice';
      await voice.speak(reply);
      await settle();
      expect(state().speaking, isNull);
      expect(mics, hasLength(2));
    });

    test('a failed reply or another conversation disarms it', () async {
      start(rearm: MicRearm.afterReply);
      await listen();
      mics.single.pause('Hi.');
      chat.show([
        ChatMessage(role: 'user', text: 'old'),
        ChatMessage(role: 'assistant', text: 'old answer'),
      ]);
      await settle();
      expect(mics, hasLength(1));
      expect(state().micArmed, isFalse);

      await listen();
      mics.last.pause('Hi.');
      reply.error = ChatError(code: 3, message: 'gone');
      await finishReply();
      expect(mics, hasLength(2));
      expect(state().micArmed, isFalse);
    });
  });

  group('always on', () {
    test('one mic session carries several messages', () async {
      start(rearm: MicRearm.always);
      c.read(voiceAutoSendProvider.notifier).state = false;
      await listen();
      expect(mics.single.cancelEcho, isTrue);
      mics.single.pause('One.');
      await finishReply();
      mics.single.pause('Two.');
      await finishReply();
      expect(sent, ['One.', 'Two.']);
      expect(mics, hasLength(1));
      expect(mics.single.open, isTrue);
      expect(chat.cancels, 0);
    });

    test('speaking over the reply stops reading and writing it', () async {
      start(rearm: MicRearm.always, autoRead: true);
      await listen();
      mics.single.pause('Tell me a story.');
      reply.text = 'Once upon a time.';
      chat.show(c.read(chatTranscriptProvider(ChatPath.shardRun)));
      await settle();
      expect(state().speaking, same(reply), reason: 'read with the mic open');

      mics.single.hear('Make it');
      await settle();
      expect(state().speaking, isNull);
      expect(sinks.single.ended, isTrue);
      expect(chat.cancels, 1);
      mics.single.pause('Make it shorter.');
      expect(sent.last, 'Make it shorter.');
    });

    test('interrupting before reading starts leaves nothing playing', () async {
      start(rearm: MicRearm.always, autoRead: true);
      await listen();
      mics.single.pause('Hi.');
      await Future<void>.microtask(() {});
      mics.single.hear('wait');
      await settle();
      expect(state().speaking, isNull);
      expect(sinks.where((s) => !s.ended), isEmpty);
    });

    test('going on before any answer extends the question', () async {
      start(rearm: MicRearm.always);
      await listen();
      mics.single.pause('What is the weather');
      mics.single.hear('in');
      mics.single.pause('in Paris?');
      expect(sent.last, 'What is the weather in Paris?');
    });

    test('a command silences the reply and is not sent', () async {
      start(rearm: MicRearm.always, autoRead: true);
      await listen();
      mics.single.pause('Tell me a story.');
      reply.text = 'Once upon a time.';
      chat.show(c.read(chatTranscriptProvider(ChatPath.shardRun)));
      await settle();

      mics.single.hear('Stop');
      mics.single.pause('Stop.');
      await settle();
      expect(sent, ['Tell me a story.']);
      expect(chat.cancels, 1);
      expect(state().speaking, isNull);
      expect(composer, '');
      expect(state().listening, isTrue);

      mics.single.pause('Another one.');
      expect(sent.last, 'Another one.');
    });

    test('a command right after a question drops the question too', () async {
      start(rearm: MicRearm.always);
      await listen();
      mics.single.pause('What is the weather');
      mics.single.pause('Never mind.');
      expect(sent, ['What is the weather']);
      expect(chat.cancels, 1);
      expect(composer, '');
    });

    test('goodbye ends it', () async {
      start(rearm: MicRearm.always);
      await listen();
      mics.single.pause("That's all, thanks.");
      await settle();
      expect(sent, isEmpty);
      expect(composer, '');
      expect(mics.single.open, isFalse);
      expect(state().listening, isFalse);
    });

    test('ending it drops what was half-heard, not what was typed', () async {
      start(rearm: MicRearm.always);
      composer = 'typed';
      await listen();
      mics.single.hear('and then');
      expect(composer, 'typed and then');
      await voice.endConversation();
      expect(composer, 'typed');
      expect(sent, isEmpty);
      expect(mics.single.open, isFalse);
    });

    test('ending it stops the reply', () async {
      start(rearm: MicRearm.always);
      await listen();
      mics.single.pause('Hi.');
      expect(voice.inConversation, isTrue);
      await voice.endConversation();
      expect(chat.cancels, 1);
      expect(voice.inConversation, isFalse);
    });

    test('text typed meanwhile is sent with the speech', () async {
      start(rearm: MicRearm.always);
      await listen();
      composer = 'https://x.y';
      mics.single.hear('summarise');
      mics.single.pause('Summarise this.');
      expect(sent, ['https://x.y Summarise this.']);
    });

    test('nothing is sent once it has ended', () async {
      start(rearm: MicRearm.always);
      await listen();
      final ended = voice.endConversation();
      mics.single.pause('Too late.'); // transcribed while closing
      await ended;
      expect(sent, isEmpty);
      expect(composer, '');
    });

    test('opening it silences the reply being read', () async {
      start(rearm: MicRearm.always, autoRead: true);
      composer = 'typed';
      send();
      reply.text = 'Once upon';
      chat.show(c.read(chatTranscriptProvider(ChatPath.shardRun)));
      await settle();
      expect(state().speaking, isNotNull);
      await listen();
      reply.text += ' a time';
      chat.show(c.read(chatTranscriptProvider(ChatPath.shardRun)));
      await settle();
      expect(state().speaking, isNull);
      expect(sinks, hasLength(1));
    });

    test('ending it before the reply has text loads no voice', () async {
      start(rearm: MicRearm.always, autoRead: true);
      c.read(voicePreloadProvider.notifier).state = false;
      await listen();
      mics.single.pause('Hi.');
      await settle();
      await voice.endConversation();
      await settle();
      expect(sinks, isEmpty);
      expect(state().speaking, isNull);
    });

    test('changing the setting closes the mic', () async {
      start(rearm: MicRearm.always);
      await listen();
      c.read(voiceMicRearmProvider.notifier).state = null;
      await settle();
      expect(mics.single.open, isFalse);
      expect(state().listening, isFalse);
    });
  });

  test('a cancelled start does not replace the next one', () async {
    start();
    final open = startDictation;
    final opened = [Completer<void>(), Completer<void>()];
    startDictation =
        (
          client, {
          required draft,
          required onText,
          onFinal,
          onCapturing,
          onWords,
          onSpeech,
          cancelEcho = false,
        }) async {
          final mic = await open(client, draft: draft, onText: onText);
          await opened[mics.length - 1].future;
          return mic;
        };
    final first = listen();
    await settle();
    await voice.cancelListening();
    final second = listen();
    await settle();
    opened.first.complete();
    await first;
    opened.last.complete();
    await second;
    expect(mics.first.open, isFalse);
    expect(mics.last.open, isTrue);
  });

  group('silence', () {
    const overASecond = Duration(milliseconds: 1200);

    Future<void> open(MicRearm? rearm, {int secs = 1}) async {
      start(rearm: rearm);
      c.read(voiceMicTimeoutProvider.notifier).state = secs;
      await listen();
    }

    test('closes a conversation, but not during a reply', () async {
      await open(MicRearm.always);
      mics.single.pause('Hi.');
      await Future<void>.delayed(overASecond);
      expect(state().listening, isTrue, reason: 'the reply is being written');
      await finishReply();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      mics.single.hear('so');
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(state().listening, isTrue, reason: 'speech starts it over');
      await Future<void>.delayed(overASecond);
      expect(state().listening, isFalse);
      expect(mics.single.open, isFalse);
    });

    test('does not cut off someone speaking', () async {
      await open(MicRearm.always);
      mics.single.onSpeech!(true); // no words transcribed yet
      await Future<void>.delayed(overASecond);
      expect(state().listening, isTrue);
      mics.single.onSpeech!(false);
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(state().listening, isTrue, reason: 'still being transcribed');
      await Future<void>.delayed(overASecond);
      expect(state().listening, isFalse, reason: 'it was only noise');
    });

    test('follows the setting while it runs', () async {
      await open(MicRearm.always);
      c.read(voiceMicTimeoutProvider.notifier).state = 0;
      await Future<void>.delayed(overASecond);
      expect(state().listening, isTrue);
      c.read(voiceMicTimeoutProvider.notifier).state = 1;
      await Future<void>.delayed(overASecond);
      expect(state().listening, isFalse);
    });

    for (final (rearm, secs) in [
      (MicRearm.always, 0),
      (MicRearm.afterReply, 1),
      (null, 1),
    ]) {
      test('leaves the mic open with $rearm and $secs s', () async {
        await open(rearm, secs: secs);
        await Future<void>.delayed(overASecond);
        expect(state().listening, isTrue);
      });
    }
  });

  test('turning a direction off stops it', () async {
    start(autoRead: true);
    await listen();
    c.read(voiceSttEnabledProvider.notifier).state = false;
    await settle();
    expect(mics.single.open, isFalse);

    composer = 'typed';
    send();
    await settle();
    expect(sinks, hasLength(1));
    c.read(voiceTtsEnabledProvider.notifier).state = false;
    await settle();
    expect(sinks.single.ended, isTrue);
    composer = 'again';
    send();
    await settle();
    expect(sinks, hasLength(1), reason: 'auto-read is off too');
  });

  group('DictationText.restart', () {
    test('drops the rest of an utterance that was already sent', () {
      final t = DictationText(() => '')..partial('hello wor');
      t.restart();
      expect(t.dropping, isTrue);
      expect(t.text, '');
      t.utteranceEnded();
      t.finalText('next');
      expect(t.text, 'next');
    });

    test('between utterances drops nothing', () {
      final t = DictationText(() => 'draft')..finalText('done');
      t.restart();
      expect(t.dropping, isFalse);
      expect(t.text, '');
    });
  });
}
