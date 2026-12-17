import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/media/voice_commands.dart';

void main() {
  test('commands, however they are dressed', () {
    for (final s in [
      'Stop.',
      'Stop, stop!',
      'OK, stop please.',
      'No, wait.',
      'Never mind.',
      'Hold on...',
    ]) {
      expect(parseVoiceCommand(s), VoiceCommand.quiet, reason: s);
    }
    for (final s in [
      'Goodbye!',
      'Bye-bye.',
      'That’s all, thank you.',
      "Okay, that's all for now.",
      'Thanks, bye.',
      'Stop listening.',
    ]) {
      expect(parseVoiceCommand(s), VoiceCommand.end, reason: s);
    }
  });

  test('anything more is a message', () {
    for (final s in [
      'Stop the server.',
      'How do I say goodbye in French?',
      'Wait for the build, then restart it.',
      'Thank you.',
      'No.',
      '停止。',
      '',
    ]) {
      expect(parseVoiceCommand(s), isNull, reason: s);
    }
  });
}
