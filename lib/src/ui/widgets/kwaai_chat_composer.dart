import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/kwaai_theme.dart';

/// Gap between the trailing send/stop button and the composer pill's
/// edge, applied on the top, bottom and right.
///
/// Also drives the pill's corner radius (button radius + this), which is
/// what makes the two curves concentric — an equal gap the whole way
/// around the corner rather than only at the sides.
///
/// Public because callers that put their own controls alongside the
/// composer need to inset them by the same amount to line up with the
/// send button — see the New Chat button on the chat input bar.
const double kComposerButtonInset = 6;

/// Diameter of the circular send/stop button. Both buttons use it so
/// swapping between them can't shift the layout.
///
/// Public for the same reason as [kComposerButtonInset]: a sibling
/// control left at Material's default 48x48 tap target would be taller
/// than the collapsed pill and would drive the row's height instead.
const double kComposerButtonDiameter = 32;

// Short aliases so the geometry reads compactly in this file's layout
// code, which references them a dozen times.
const double _kButtonInset = kComposerButtonInset;
const double _kButtonDiameter = kComposerButtonDiameter;

/// Multi-line chat composer. Distinct primitive from [KwaaiTextField]:
/// pill-rounded, grows upward as the user types or wraps, no
/// InputDecorator chrome (so Material's `hoverColor` doesn't grey
/// the fill), and an inline circular Send affordance.
///
/// Keyboard:
///   Enter             — send (if [onSend] is non-null)
///   Shift-Enter       — newline
///   Cmd / Ctrl-Enter  — send (kept for muscle memory)
///
/// State:
///   [enabled]     — pure visual / interaction gate. When false the
///                   field doesn't accept input and Send is muted.
///   [onSend]      — non-null to enable Send; null disables it even
///                   when the field accepts text (e.g. mid-stream).
///
/// The widget owns no draft state — the caller's [controller] /
/// [focusNode] are the source of truth, so the parent can clear /
/// refocus from outside (e.g. clear on submit, refocus after stream
/// completion).
class KwaaiChatComposer extends StatelessWidget {
  const KwaaiChatComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
    this.onStop,
    this.onNewChat,
    this.canNewChat = true,
    this.beforeSend,
    this.hintText,
    this.sendColor,
    this.sendTooltip,
    this.continues = false,
    this.minLines = 1,
    this.maxLines = 6,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;

  /// Tap target for Send. Null disables Send (mid-stream, daemon
  /// down, empty input — caller's choice). When non-null and the
  /// user hits Cmd/Ctrl-Enter, this fires too.
  final VoidCallback? onSend;

  /// Stop the in-flight response. When non-null the send button becomes
  /// a stop button — they occupy the same slot because they're mutually
  /// exclusive: you can't send while a response is streaming, and
  /// there's nothing to stop when it isn't.
  ///
  /// Stop stays enabled regardless of [enabled] or draft contents; a
  /// stop you can't press is worse than no stop at all.
  final VoidCallback? onStop;

  /// Optional "New chat" affordance, rendered to the right of Send.
  /// Hidden entirely when null so the composer collapses back to
  /// just input + send for callers that don't track transcripts.
  final VoidCallback? onNewChat;

  /// Gates the New Chat button without hiding it — set to false when
  /// the transcript is empty so the button stays discoverable but
  /// reads as inert. Ignored when [onNewChat] is null (button is
  /// already hidden in that case).
  final bool canNewChat;

  /// Extra control inside the pill, just left of Send (the mic). Sized by
  /// the caller to [kComposerButtonDiameter].
  final Widget? beforeSend;

  final String? hintText;

  /// Status colour for Send in place of the accent. It tints Send while
  /// disabled too, so a disabled red reads as "blocked", not just inert.
  final Color? sendColor;

  /// Replaces Send's default keyboard-hint tooltip.
  final String? sendTooltip;

  /// Send continues the last reply while nothing is typed; Send then shows
  /// an ellipsis instead of the arrow.
  final bool continues;

  /// Initial visual rows; the composer never renders shorter than
  /// this. Defaults to 1 so it looks like a single-line input until
  /// the user wraps.
  final int minLines;

  /// Cap on growth. Beyond this the composer scrolls internally
  /// rather than pushing the surrounding layout further upward.
  /// Defaults to 6 — enough for a reasonable prompt without
  /// crowding the transcript.
  final int maxLines;

  bool get _canSend => enabled && onSend != null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ext = context.kwaai;

    // Background tint. Same in idle/hover/focus — Material's default
    // InputDecorator hoverColor would grey the fill on mouse-over,
    // which reads as "this control is half-disabled". We're using a
    // bare Container so the only state-driven change is the disabled
    // wash below.
    final fill = enabled
        ? ext.inputBackground
        : Color.alphaBlend(
            scheme.onSurface.withValues(alpha: 0.06),
            ext.inputBackground,
          );

    return Container(
      decoration: BoxDecoration(
        color: fill,
        // Concentric with the trailing send/stop button: that button is
        // inset by _kButtonInset on the top, bottom and right, so the
        // pill's radius must be the button's radius plus that inset for
        // the gap to stay uniform around the curve rather than only at
        // the sides.
        borderRadius: BorderRadius.circular(
          _kButtonDiameter / 2 + _kButtonInset,
        ),
      ),
      // Asymmetric on purpose: the text needs breathing room from the
      // left edge, while the right side is sized to the button's inset
      // rather than the text's.
      padding: const EdgeInsets.fromLTRB(
        14,
        _kButtonInset,
        _kButtonInset,
        _kButtonInset,
      ),
      child: Row(
        // `end` so a wrapping field grows upward while the trailing
        // controls stay put at the bottom.
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            // The field's own height is whatever the platform font's
            // line metrics make it — it does NOT reliably equal
            // _kButtonDiameter, and every scheme that assumed it would
            // (padding tuned to the line height, textAlignVertical
            // against a min-height constraint) left the text riding
            // high or low once the real font's metrics differed from
            // the test font's. So don't assume: give the field a box
            // at least as tall as the button and centre it in that box.
            // Collapsed, the surplus splits evenly above and below the
            // text — centred by construction. Wrapped past one line,
            // the child is taller than the minimum, the alignment has
            // nothing left to distribute, and the box grows upward
            // exactly as before.
            //
            // heightFactor: 1.0 matters: a bare Align (or Container
            // with `alignment:`) *fills* bounded height constraints,
            // so the pill would balloon inside any fixed-height parent
            // and only accidentally work in the chat page's unbounded
            // Column. The factor forces child-based sizing everywhere,
            // and the ConstrainedBox then imposes the button-height
            // floor for the alignment to distribute.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _kButtonDiameter),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                heightFactor: 1.0,
                child: _ComposerField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  onSend: _canSend ? onSend : null,
                  hintText: hintText,
                  minLines: minLines,
                  maxLines: maxLines,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (beforeSend != null) ...[
            SizedBox(height: _kButtonDiameter, child: beforeSend),
            const SizedBox(width: 4),
          ],
          // The field is a little taller than the button at one line, and
          // the Row is `end`-aligned so the field can grow upward. That
          // would bottom-align the button and dump the surplus height
          // above it, breaking the equal gap the concentric corner needs.
          // Sizing the slot to the button and centring it puts the
          // surplus on both sides instead.
          SizedBox(
            height: _kButtonDiameter,
            width: _kButtonDiameter,
            // Send and Stop share this slot — see [onStop].
            child: onStop != null
                ? _StopButton(onPressed: onStop, accent: ext.accentPrimary)
                : ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (context, value, _) {
                      final cont = continues && value.text.trim().isEmpty;
                      Widget button([double fillAlpha = 1]) => _SendButton(
                        onPressed: _canSend ? onSend : null,
                        accent: ext.accentPrimary,
                        mutedFg: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                        statusColor: sendColor,
                        tooltip: cont
                            ? 'Continue the reply (Enter)'
                            : sendTooltip,
                        icon: cont ? Icons.more_horiz : Icons.arrow_upward,
                        fillAlpha: fillAlpha,
                      );
                      return cont && _canSend
                          ? _Breathing(builder: button)
                          : button();
                    },
                  ),
          ),
          if (onNewChat != null) ...[
            const SizedBox(width: 4),
            _NewChatButton(
              onPressed: canNewChat ? onNewChat : null,
              fg: scheme.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
  }
}

/// Borderless icon button that clears the transcript / starts a fresh
/// conversation. Sized to match [_SendButton] so the trailing edge of
/// the composer reads as a coherent action group.
class _NewChatButton extends StatelessWidget {
  const _NewChatButton({required this.onPressed, required this.fg});

  final VoidCallback? onPressed;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'New chat',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: fg,
        minimumSize: const Size(_kButtonDiameter, _kButtonDiameter),
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: const Icon(Icons.add_comment_outlined, size: 18),
    );
  }
}

/// The actual text field. Pulled out so [KwaaiChatComposer] can keep
/// its build readable; this is where the multiline + cmd-enter
/// plumbing lives.
class _ComposerField extends StatelessWidget {
  const _ComposerField({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
    required this.hintText,
    required this.minLines,
    required this.maxLines,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback? onSend;
  final String? hintText;
  final int minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // The theme's bodyMedium sets height: 1.25 (see _macOSTextTheme).
    // Flutter's default leading distribution is proportional to the
    // font's ascent/descent, and system faces are ascent-heavy — so the
    // extra quarter-line of leading lands mostly above the baseline's
    // headroom, reading as text that rides low. `even` splits the
    // leading symmetrically so the glyphs sit in the middle of their
    // line box. Kept as a copyWith on the theme style: the macOS theme
    // leaves fontFamily null and lets the engine supply the system
    // face, so a standalone TextStyle would silently swap fonts and
    // change the very metrics being tuned.
    final baseStyle = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(leadingDistribution: TextLeadingDistribution.even);
    final hintStyle = baseStyle?.copyWith(
      color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
    );

    // Plain Enter sends; Shift-Enter inserts a newline (handled by
    // the TextField's default newline action since we don't bind it
    // here). Cmd/Ctrl-Enter also send — kept for muscle memory from
    // the prior binding.
    final shortcuts = <ShortcutActivator, Intent>{
      const SingleActivator(LogicalKeyboardKey.enter): const _SendIntent(),
      const SingleActivator(LogicalKeyboardKey.enter, meta: true):
          const _SendIntent(),
      const SingleActivator(LogicalKeyboardKey.enter, control: true):
          const _SendIntent(),
    };

    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          _SendIntent: CallbackAction<_SendIntent>(
            onInvoke: (_) {
              final fn = onSend;
              if (fn != null) fn();
              return null;
            },
          ),
        },
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          minLines: minLines,
          maxLines: maxLines,
          style: baseStyle,
          decoration: InputDecoration(
            isCollapsed: true,
            // Zero: with isCollapsed the field is exactly its text
            // lines, and the parent's aligned min-height box (see
            // KwaaiChatComposer.build) centres that block in the pill.
            // Padding here would just inflate the block the parent has
            // to centre, for no visual gain.
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            focusedBorder: InputBorder.none,
            enabledBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            hintText: hintText,
            hintStyle: hintStyle,
            // Material would otherwise tint the field's *parent*
            // Material widget on hover; with isCollapsed + no border
            // we don't see that tint, but be explicit anyway.
            hoverColor: Colors.transparent,
            filled: false,
          ),
        ),
      ),
    );
  }
}

class _SendIntent extends Intent {
  const _SendIntent();
}

/// Circular Stop button shown in the Send slot while a response
/// streams. Deliberately identical in geometry to [_SendButton] (same
/// 32x32 circle, same accent fill) so swapping between them doesn't
/// shift the composer's layout — only the glyph changes.
///
/// Always enabled: it appears only while there is something to stop.
class _StopButton extends StatelessWidget {
  const _StopButton({required this.onPressed, required this.accent});

  final VoidCallback? onPressed;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Stop generating',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(_kButtonDiameter, _kButtonDiameter),
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      // Filled square reads as "stop" at this size where a glyph with
      // interior detail would blur.
      icon: const Icon(Icons.stop_rounded, size: 20),
    );
  }
}

/// The LED "breathing" curve, e^sin: dim most of the cycle, a brief swell
/// to full. Starts and ends at its minimum.
class _BreathCurve extends Curve {
  const _BreathCurve();

  @override
  double transformInternal(double t) =>
      (math.exp(math.sin(2 * math.pi * t - math.pi / 2)) - 1 / math.e) /
      (math.e - 1 / math.e);
}

/// Slowly pulses [builder]'s fill opacity between [_kBreathMin] and 1.
/// Still under the platform's reduce-motion setting.
class _Breathing extends StatefulWidget {
  const _Breathing({required this.builder});

  final Widget Function(double fillAlpha) builder;

  @override
  State<_Breathing> createState() => _BreathingState();
}

const _kBreathMin = 0.45;

class _BreathingState extends State<_Breathing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.builder(1);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final v = const _BreathCurve().transform(_controller.value);
        return widget.builder(_kBreathMin + (1 - _kBreathMin) * v);
      },
    );
  }
}

/// Circular Send button. Accent (or [statusColor]) fill when active; when
/// not, muted — or a faded [statusColor] if one is set.
class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.onPressed,
    required this.accent,
    required this.mutedFg,
    this.statusColor,
    this.tooltip,
    this.icon = Icons.arrow_upward,
    this.fillAlpha = 1,
  });

  final VoidCallback? onPressed;
  final IconData icon;

  /// Scales the enabled fill's opacity; [_Breathing] drives it.
  final double fillAlpha;
  final Color accent;
  final Color mutedFg;
  final Color? statusColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final status = statusColor;
    return IconButton(
      tooltip: tooltip ?? 'Send (Enter — Shift+Enter for newline)',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: fillAlpha == 1
            ? status ?? accent
            : (status ?? accent).withValues(
                alpha: (status ?? accent).a * fillAlpha,
              ),
        foregroundColor: Colors.white,
        disabledBackgroundColor:
            status?.withValues(alpha: 0.4) ?? Colors.transparent,
        disabledForegroundColor: status == null
            ? mutedFg
            : Colors.white.withValues(alpha: 0.75),
        minimumSize: const Size(_kButtonDiameter, _kButtonDiameter),
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 18),
    );
  }
}
