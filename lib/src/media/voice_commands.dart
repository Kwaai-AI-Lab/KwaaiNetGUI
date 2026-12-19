/// What a spoken command asks of a conversation.
enum VoiceCommand {
  /// Stop the reply and keep listening.
  quiet,

  /// End the conversation.
  end,
}

const _commands = {
  'stop': VoiceCommand.quiet,
  'stop talking': VoiceCommand.quiet,
  'wait': VoiceCommand.quiet,
  'hold on': VoiceCommand.quiet,
  'pause': VoiceCommand.quiet,
  'cancel': VoiceCommand.quiet,
  'quiet': VoiceCommand.quiet,
  'be quiet': VoiceCommand.quiet,
  'never mind': VoiceCommand.quiet,
  'nevermind': VoiceCommand.quiet,
  'goodbye': VoiceCommand.end,
  'good bye': VoiceCommand.end,
  'bye': VoiceCommand.end,
  "that's all": VoiceCommand.end,
  'thats all': VoiceCommand.end,
  'that is all': VoiceCommand.end,
  'stop listening': VoiceCommand.end,
  'end conversation': VoiceCommand.end,
  'end the conversation': VoiceCommand.end,
};

/// Courtesies around a command: "OK, stop please", "That's all, thanks".
final _before = RegExp(r'^(ok|okay|no|thanks|thank you|please) ');
final _after = RegExp(r' (please|thanks|thank you|for now|now)$');

/// The command [utterance] is, or null. Only a whole utterance counts, so
/// "stop the server" is still a message. English only.
VoiceCommand? parseVoiceCommand(String utterance) {
  final words = utterance
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r"[^\p{L}\p{N}']+", unicode: true), ' ')
      .trim()
      .split(' ');
  var text = [
    for (final (i, w) in words.indexed)
      if (i == 0 || w != words[i - 1]) w, // "Stop, stop!"
  ].join(' ');
  for (;;) {
    final command = _commands[text];
    if (command != null) return command;
    final bare = text.replaceFirst(_before, '').replaceFirst(_after, '');
    if (bare == text) return null;
    text = bare;
  }
}
