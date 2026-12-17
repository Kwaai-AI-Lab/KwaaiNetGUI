import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/chat_message.dart';
import '../../media/voice_input.dart';
import '../../media/voice_state.dart';
import '../../settings.dart';
import '../theme/kwaai_theme.dart';
import 'kwaai_chat_composer.dart';

ButtonStyle _compact(Color? fg) => IconButton.styleFrom(
  foregroundColor: fg,
  minimumSize: const Size(kComposerButtonDiameter, kComposerButtonDiameter),
  padding: EdgeInsets.zero,
  shape: const CircleBorder(),
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

/// Runs [action]; when models are missing, offers to download them and
/// retries once they arrive. Other failures show as a snack bar.
Future<void> runVoiceAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on VoiceModelsMissing catch (e) {
    if (context.mounted) await offerModelDownload(context, ref, e.need);
  } on MicPermissionDenied {
    if (context.mounted) {
      showVoiceNotice(
        context,
        'Microphone access is off. Allow KwaaiNet in your system '
        'privacy settings, then try again. If you started KwaaiNet from '
        'VS Code or Terminal, macOS asks on behalf of that app instead.',
      );
    }
  } catch (e) {
    if (context.mounted) showVoiceNotice(context, '$e');
  }
}

void showVoiceNotice(BuildContext context, String text) {
  ScaffoldMessenger.maybeOf(context)
      ?.showSnackBar(SnackBar(content: Text(text)));
}

/// Mic toggle inside the composer: dictation fills the field.
class MicButton extends ConsumerWidget {
  const MicButton({
    super.key,
    required this.controller,
    required this.onAutoSend,
  });

  final TextEditingController controller;

  /// Sends the composer once an utterance ends, when the settings ask for it.
  final VoidCallback onAutoSend;

  void _setText(String t) {
    controller.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listening = ref.watch(
      voiceControllerProvider.select((s) => s.listening),
    );
    final starting = ref.watch(
      voiceControllerProvider.select((s) => s.micStarting),
    );
    final armed = ref.watch(voiceControllerProvider.select((s) => s.micArmed));
    final voice = ref.read(voiceControllerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    if (starting) {
      return IconButton(
        tooltip: 'Starting the microphone…',
        style: _compact(scheme.onSurfaceVariant),
        icon: const SizedBox.square(
          dimension: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        onPressed: voice.cancelListening,
      );
    }
    if (armed) {
      return IconButton(
        tooltip: 'Listening again after the reply — click to leave it off',
        style: _compact(context.kwaai.accentPrimary),
        icon: const Icon(Icons.mic_none, size: 20),
        onPressed: voice.cancelListening,
      );
    }
    final conversation = ref.watch(voiceMicRearmProvider) == MicRearm.always;
    return IconButton(
      tooltip: switch ((listening, conversation)) {
        (true, true) => 'End the conversation (Esc)',
        (true, false) => 'Stop dictation',
        (false, true) => 'Start a conversation',
        (false, false) => 'Dictate',
      },
      isSelected: listening,
      style: _compact(
        listening ? context.kwaai.buttonDestructive : scheme.onSurfaceVariant,
      ),
      icon: Icon(listening ? Icons.mic : Icons.mic_none, size: 20),
      onPressed: () => listening
          ? (conversation ? voice.endConversation() : voice.stopListening())
          : runVoiceAction(
              context,
              ref,
              () => voice.startListening(
                draft: () => controller.text,
                onText: _setText,
                onSend: onAutoSend,
              ),
            ),
    );
  }
}

/// Speaker toggle beside the composer: read each new reply aloud.
class AutoReadToggle extends ConsumerWidget {
  const AutoReadToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(voiceAutoReadProvider);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return IconButton(
      tooltip: on ? 'Stop reading replies aloud' : 'Read replies aloud',
      isSelected: on,
      style: _compact(
        on ? context.kwaai.accentPrimary : onSurface.withValues(alpha: 0.85),
      ),
      icon: Icon(on ? Icons.volume_up : Icons.volume_off_outlined, size: 22),
      onPressed: () async {
        final next = !on;
        await ref.read(settingsProvider).setVoiceAutoRead(next);
        ref.read(voiceAutoReadProvider.notifier).state = next;
        if (!next) {
          await ref.read(voiceControllerProvider.notifier).stopSpeaking();
          return;
        }
        final status = await ref.read(mediaStatusProvider.future);
        if (status != null && !status.ttsModelsPresent && context.mounted) {
          await offerModelDownload(context, ref, VoiceNeed.tts);
        }
      },
    );
  }
}

/// Small speaker under an assistant reply: read it aloud from the start.
/// Stopping is the chat's Stop button.
class SpeakMessageButton extends ConsumerWidget {
  const SpeakMessageButton({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speaking = ref.watch(
      voiceControllerProvider.select((s) => identical(s.speaking, message)),
    );
    final fg = Theme.of(context).colorScheme.onSurfaceVariant;
    return IconButton(
      tooltip: 'Read aloud',
      visualDensity: VisualDensity.compact,
      iconSize: 16,
      style: IconButton.styleFrom(
        foregroundColor: speaking ? context.kwaai.accentPrimary : fg,
        minimumSize: const Size(24, 24),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: const Icon(Icons.volume_up),
      onPressed: () => runVoiceAction(
        context,
        ref,
        () => ref.read(voiceControllerProvider.notifier).speak(message),
      ),
    );
  }
}

/// Asks before the one-time model download, then runs it in the background;
/// its progress shows in the app's downloads bar.
Future<void> offerModelDownload(
  BuildContext context,
  WidgetRef ref,
  VoiceNeed need,
) async {
  final voice = ref.read(voiceControllerProvider.notifier);
  if (ref.read(voiceControllerProvider).download != null) {
    showVoiceNotice(context, 'Voice models are still downloading.');
    return;
  }
  final what = switch (need) {
    VoiceNeed.stt => 'Dictation',
    VoiceNeed.tts => 'Reading replies aloud',
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Download voice models?'),
      content: Text(
        '$what runs in the KwaaiNet service and needs its speech models '
        '(about 500 MB, downloaded once from Hugging Face).',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Download'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await voice.fetchModels();
    messenger?.showSnackBar(
      const SnackBar(content: Text('Voice models are ready.')),
    );
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('$e')));
  }
}
