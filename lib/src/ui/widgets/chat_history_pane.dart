import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/chat_history.dart';
import '../../chat/chat_state.dart';
import '../../settings.dart';
import '../../window/window_focus.dart';
import '../theme/kwaai_theme.dart';
import 'app_shell.dart';
import 'inference_panel.dart';
import 'kwaai_button.dart';
import 'kwaai_heading.dart';

/// Width of the pane.
const kChatHistoryPaneWidth = 240.0;

/// Narrowest the transcript may get before the pane gives way to it.
const _minTranscriptWidth = 360.0;

/// Whether the pane fits beside the transcript in [width], with the
/// inference panel taking its share when [withPanel].
bool chatHistoryPaneFits(double width, {required bool withPanel}) =>
    width - kChatHistoryPaneWidth - (withPanel ? kInferencePanelWidth : 0) >=
    _minTranscriptWidth;

/// Whether the pane is up because the pointer is on its toggle or on the
/// pane, as opposed to pinned by [chatHistoryPaneOpenProvider].
final chatHistoryPeekProvider = NotifierProvider<ChatHistoryPeek, bool>(
  ChatHistoryPeek.new,
);

class ChatHistoryPeek extends Notifier<bool> {
  bool _onToggle = false;
  bool _held = false;

  @override
  bool build() => false;

  void enterToggle() {
    _onToggle = true;
    state = true;
  }

  void leaveToggle() => _onToggle = false;

  /// Ends the peek, unless the pointer is on the toggle or a dialog the
  /// pane opened is up.
  void hide() {
    if (!_onToggle && !_held) state = false;
  }

  /// Ends the peek even with the pointer on the toggle (it was unpinned).
  void dismiss() => state = false;

  /// Keeps the pane up while [open] runs: a dialog's barrier covers it.
  Future<T> hold<T>(Future<T> Function() open) async {
    _held = true;
    try {
      return await open();
    } finally {
      _held = false;
    }
  }
}

/// Lays the history pane over [body] and under [topBar], from the window's
/// top edge. Pinned, it pushes [body] aside when the window is wide enough;
/// peeking, or pinned in a narrow window, it floats over it.
class ChatHistoryLayer extends ConsumerWidget {
  const ChatHistoryLayer({
    super.key,
    required this.enabled,
    required this.topBarHeight,
    required this.topBar,
    required this.body,
  });

  /// False off the Chat tab: no pane, and [body] keeps the full width.
  final bool enabled;
  final double topBarHeight;
  final Widget topBar;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = enabled && ref.watch(chatHistoryPaneOpenProvider);
    final peeking = enabled && ref.watch(chatHistoryPeekProvider);
    final docked =
        pinned &&
        chatHistoryPaneFits(
          MediaQuery.sizeOf(context).width,
          withPanel: ref.watch(inferencePanelVisibleProvider),
        );
    final peek = ref.read(chatHistoryPeekProvider.notifier);
    return MouseRegion(
      opaque: false,
      // The pane spans the full height and holds the toggle, so leaving it
      // sideways is leaving the pane/toggle area.
      onHover: peeking && !pinned
          ? (e) {
              if (e.localPosition.dx > kChatHistoryPaneWidth) peek.hide();
            }
          : null,
      onExit: (_) => peek.hide(),
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                top: topBarHeight,
                left: docked ? kChatHistoryPaneWidth : 0,
              ),
              child: body,
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: kChatHistoryPaneWidth,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 120),
              child: pinned || peeking
                  ? ChatHistoryPane(
                      key: const ValueKey('pane'),
                      topInset: topBarHeight,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: topBarHeight,
            child: topBar,
          ),
        ],
      ),
    );
  }
}

/// Saved Chat conversations on a raised card at the left edge, reaching up
/// under the traffic lights; [topInset] clears the title bar laid over it.
class ChatHistoryPane extends ConsumerWidget {
  const ChatHistoryPane({super.key, this.topInset = 0});

  final double topInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(chatHistoryProvider);
    final activeId = ref.watch(activeConversationIdProvider);
    final focused = WindowFocusScope.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final base = context.kwaai.elevatedSurface;
    // Same treatment as KwaaiCard: the lift goes when the window does.
    final fill = focused
        ? base
        : Color.alphaBlend(
            theme.colorScheme.onSurface.withValues(alpha: 0.04),
            base,
          );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: fill,
        // Flush with the shell card, inside its 1px border.
        borderRadius: BorderRadius.circular(
          concentricRadius(kShellOuterRadius, 1),
        ),
        border: Border.all(
          color: (dark ? Colors.white : Colors.black).withValues(
            alpha: focused ? (dark ? 0.12 : 0.08) : 0,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: focused ? 0.08 : 0),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14, topInset, 14, 6),
            child: const KwaaiHeading('Chats'),
          ),
          Expanded(
            child: conversations.isEmpty
                ? Center(
                    child: Text(
                      'No chats yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    itemCount: conversations.length,
                    itemBuilder: (_, i) => _ConversationRow(
                      key: ValueKey(conversations[i].id),
                      conversation: conversations[i],
                      selected: conversations[i].id == activeId,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Title-bar button for [ChatHistoryPane]: hovering it peeks the pane,
/// clicking pins or unpins it.
class ChatHistoryToggle extends ConsumerWidget {
  const ChatHistoryToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pinned = ref.watch(chatHistoryPaneOpenProvider);
    final peek = ref.read(chatHistoryPeekProvider.notifier);
    final accent = context.kwaai.accentPrimary;
    return MouseRegion(
      onEnter: (_) => peek.enterToggle(),
      onExit: (_) => peek.leaveToggle(),
      child: IconButton(
        tooltip: pinned ? 'Unpin chats' : 'Pin chats',
        icon: const Icon(Icons.view_sidebar_outlined, size: 20),
        isSelected: pinned,
        visualDensity: VisualDensity.compact,
        // Lit while pinned, like the inference panel toggle.
        style: IconButton.styleFrom(
          foregroundColor: pinned
              ? accent
              : Theme.of(context).colorScheme.onSurfaceVariant,
          backgroundColor: pinned ? accent.withValues(alpha: 0.18) : null,
        ),
        onPressed: () {
          ref.read(chatHistoryPaneOpenProvider.notifier).state = !pinned;
          ref.read(settingsProvider).setChatHistoryPaneOpen(!pinned);
          if (pinned) peek.dismiss();
        },
      ),
    );
  }
}

class _ConversationRow extends ConsumerStatefulWidget {
  const _ConversationRow({
    super.key,
    required this.conversation,
    required this.selected,
  });

  final ChatConversation conversation;
  final bool selected;

  @override
  ConsumerState<_ConversationRow> createState() => _ConversationRowState();
}

class _ConversationRowState extends ConsumerState<_ConversationRow> {
  bool _hover = false;

  ChatTranscriptNotifier get _transcript =>
      ref.read(chatTranscriptProvider(ChatPath.shardRun).notifier);

  Future<void> _delete() async {
    final id = widget.conversation.id;
    final confirmed = await ref
        .read(chatHistoryPeekProvider.notifier)
        .hold(
          () => showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Delete chat?'),
              content: Text(
                '"${widget.conversation.title}" will be removed from your chats. '
                'This can\'t be undone.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                KwaaiButton(
                  label: 'Delete',
                  variant: KwaaiButtonVariant.destructive,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            ),
          ),
        );
    if (confirmed == true && mounted) {
      _transcript.deleteConversation(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.conversation;
    final scheme = Theme.of(context).colorScheme;
    final accent = context.kwaai.accentPrimary;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: widget.selected
            ? accent.withValues(alpha: 0.18)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            _transcript.open(c.id);
            ref.read(chatHistoryPeekProvider.notifier).hide();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        historyTimestamp(c.updatedAt, DateTime.now()),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                // Kept in the layout so the title doesn't reflow on hover.
                Visibility.maintain(
                  visible: _hover || widget.selected,
                  child: IconButton(
                    tooltip: 'Delete chat',
                    icon: const Icon(Icons.delete_outline, size: 18),
                    visualDensity: VisualDensity.compact,
                    onPressed: _delete,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "14:02" today, "Yesterday", the weekday within a week, else the date.
String historyTimestamp(DateTime t, DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  // UTC midnights, so a DST change can't make a day 23 hours long.
  final day = DateTime.utc(t.year, t.month, t.day);
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(day).inDays;
  if (days <= 0) return '${two(t.hour)}:${two(t.minute)}';
  if (days == 1) return 'Yesterday';
  if (days < 7) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[t.weekday - 1];
  }
  return '${t.year}-${two(t.month)}-${two(t.day)}';
}
