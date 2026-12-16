import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../daemon/config_file.dart';
import '../../daemon/features_state.dart';
import '../theme/kwaai_theme.dart';
import 'kwaai_button.dart';
import 'kwaai_heading.dart';

/// Open the raw config.yaml editor.
Future<void> showConfigEditor(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const ConfigEditorDialog(),
);

/// Where this app's config.yaml lives, and a way to edit it as text.
/// [external] disables editing: that daemon may read another file.
class ConfigFileSection extends StatelessWidget {
  const ConfigFileSection({super.key, required this.external});

  final bool external;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Configuration file'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SelectableText(
                ConfigFile.path,
                style: muted?.copyWith(
                  fontFamily: kwaaiMonoFamily,
                  fontFamilyFallback: kwaaiMonoFallback,
                ),
              ),
            ),
            const SizedBox(width: 12),
            KwaaiButton(
              label: 'Edit Config…',
              icon: Icons.edit_note,
              onPressed: external ? null : () => showConfigEditor(context),
            ),
          ],
        ),
        if (external) ...[
          const SizedBox(height: 8),
          Text(
            'The service is managed externally, so it may not read this '
            'file. Edit the config wherever its supervisor points it.',
            style: muted,
          ),
        ],
      ],
    );
  }
}

/// Edits config.yaml as text. Saving refreshes the settings tabs from disk
/// and asks for a restart, the same as Apply does.
class ConfigEditorDialog extends ConsumerStatefulWidget {
  const ConfigEditorDialog({super.key});

  @override
  ConsumerState<ConfigEditorDialog> createState() => _ConfigEditorDialogState();
}

class _ConfigEditorDialogState extends ConsumerState<ConfigEditorDialog> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  /// The file as it was when loaded, to spot a write by someone else.
  String _original = '';
  String? _error;
  bool _changedOnDisk = false;

  bool get _dirty => _controller.text != _original;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _load() {
    try {
      _original = ConfigFile.readRaw();
      _error = null;
    } catch (e) {
      _original = '';
      _error = 'Could not read ${ConfigFile.path}: $e';
    }
    // Caret at the start, so the field opens scrolled to the top.
    _controller.value = TextEditingValue(
      text: _original,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _changedOnDisk = false;
  }

  Future<void> _save() async {
    final text = _controller.text;
    final invalid = ConfigFile.validateRaw(text);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    try {
      if (ConfigFile.readRaw() != _original) {
        setState(() {
          _changedOnDisk = true;
          _error =
              'config.yaml changed on disk since it was opened. Reload to '
              'see the new contents (your edits here will be lost).';
        });
        return;
      }
      ConfigFile.writeRaw(text);
    } catch (e) {
      setState(() => _error = 'Could not save config: $e');
      return;
    }
    // Set the draft before refreshing: while featuresProvider reloads, the
    // mounted tabs still see the old snapshot and would seed a null draft
    // with it, letting Apply write the old values back over this edit.
    ref.read(featuresDraftProvider.notifier).reset(await ConfigFile.load());
    ref.invalidate(featuresProvider);
    ref.invalidate(chatConfigProvider);
    ref.invalidate(voiceConfigProvider);
    ref.read(restartNeededProvider.notifier).mark();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _close() async {
    if (!_dirty || await _confirmDiscard()) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your edits to config.yaml have not been saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  /// Tab indents with two spaces instead of moving focus: YAML forbids tabs.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.tab ||
        _modifierHeld()) {
      return KeyEventResult.ignored;
    }
    final sel = _controller.selection;
    if (!sel.isValid) return KeyEventResult.ignored;
    setState(() {
      _controller.value = _controller.value.replaced(sel, '  ');
    });
    return KeyEventResult.handled;
  }

  static bool _modifierHeld() {
    final k = HardwareKeyboard.instance;
    return k.isShiftPressed ||
        k.isControlPressed ||
        k.isAltPressed ||
        k.isMetaPressed;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final mono = TextStyle(
      fontFamily: kwaaiMonoFamily,
      fontFamilyFallback: kwaaiMonoFallback,
      fontSize: 13,
      height: 1.4,
      color: theme.colorScheme.onSurface,
    );
    final draftDirty = _settingsDraftDirty();

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(32),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit config', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Changes apply after a service restart.', style: muted),
              if (draftDirty) ...[
                const SizedBox(height: 8),
                Text(
                  'Unsaved changes in the settings tabs will be discarded '
                  'when you save here.',
                  style: muted,
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: Focus(
                  onKeyEvent: _onKey,
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    autofocus: true,
                    expands: true,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    keyboardType: TextInputType.multiline,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: mono,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.all(12),
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 120),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _error!,
                      style: mono.copyWith(
                        fontSize: 12,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      ConfigFile.path,
                      style: mono.merge(muted),
                      maxLines: 1,
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (_changedOnDisk) ...[
                    KwaaiButton(
                      label: 'Reload',
                      variant: KwaaiButtonVariant.secondary,
                      onPressed: () => setState(_load),
                    ),
                    const SizedBox(width: 8),
                  ],
                  KwaaiButton(
                    label: 'Cancel',
                    variant: KwaaiButtonVariant.secondary,
                    onPressed: _close,
                  ),
                  const SizedBox(width: 8),
                  KwaaiButton(label: 'Save', onPressed: _dirty ? _save : null),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _settingsDraftDirty() {
    final snapshot = ref.watch(featuresProvider).valueOrNull;
    ref.watch(featuresDraftProvider);
    return snapshot != null &&
        ref.read(featuresDraftProvider.notifier).isDirty(snapshot);
  }
}
