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
    if (!context.mounted) return;
    final fetched = await showDialog<bool>(
      context: context,
      builder: (_) => _ModelDownloadDialog(need: e.need),
    );
    if (fetched == true && context.mounted) {
      await runVoiceAction(context, ref, action);
    }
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

  /// Sends the composer; used when auto-send is on.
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
    return IconButton(
      tooltip: listening ? 'Stop dictation' : 'Dictate',
      isSelected: listening,
      style: _compact(
        listening ? context.kwaai.buttonDestructive : scheme.onSurfaceVariant,
      ),
      icon: Icon(listening ? Icons.mic : Icons.mic_none, size: 20),
      onPressed: () => listening
          ? voice.stopListening()
          : runVoiceAction(
              context,
              ref,
              () => voice.startListening(
                base: controller.text,
                onText: _setText,
                onFinal: ref.read(voiceAutoSendProvider)
                    ? (_) => onAutoSend()
                    : null,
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
          await showDialog<bool>(
            context: context,
            builder: (_) => const _ModelDownloadDialog(need: VoiceNeed.tts),
          );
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

/// Offers the one-time model download, then shows its progress. Pops true
/// once the models are in place.
class _ModelDownloadDialog extends ConsumerStatefulWidget {
  const _ModelDownloadDialog({required this.need});

  final VoiceNeed need;

  @override
  ConsumerState<_ModelDownloadDialog> createState() =>
      _ModelDownloadDialogState();
}

class _ModelDownloadDialogState extends ConsumerState<_ModelDownloadDialog> {
  bool _started = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Reopened while a download runs: follow it.
    if (ref.read(voiceControllerProvider).download != null) {
      _started = true;
      _follow();
    }
  }

  Future<void> _fetch() async {
    setState(() {
      _started = true;
      _error = null;
    });
    await _follow();
  }

  Future<void> _follow() async {
    try {
      await ref.read(voiceControllerProvider.notifier).fetchModels();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final download = ref.watch(
      voiceControllerProvider.select((s) => s.download),
    );
    final what = switch (widget.need) {
      VoiceNeed.stt => 'Dictation',
      VoiceNeed.tts => 'Reading replies aloud',
    };
    final busy = _started && _error == null;
    return AlertDialog(
      title: const Text('Download voice models?'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$what runs in the KwaaiNet service and needs its speech '
              'models (about 500 MB, downloaded once from Hugging Face).',
            ),
            if (busy) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: download?.fraction),
              const SizedBox(height: 6),
              Text(
                download == null || download.file.isEmpty
                    ? 'Starting…'
                    : download.file,
                style: Theme.of(context).textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        // Hiding leaves the download running in the service.
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(busy ? 'Hide' : 'Not now'),
        ),
        FilledButton(
          onPressed: busy ? null : _fetch,
          child: Text(_error == null ? 'Download' : 'Retry'),
        ),
      ],
    );
  }
}
