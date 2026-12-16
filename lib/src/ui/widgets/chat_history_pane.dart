import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/chat_history.dart';
import '../../chat/chat_state.dart';
import '../../settings.dart';
import '../theme/kwaai_theme.dart';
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

/// Saved Chat conversations, left of the transcript. Shown or hidden from
/// the title bar's toggle; the caller leaves it out when it doesn't fit.
class ChatHistoryPane extends ConsumerWidget {
  const ChatHistoryPane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(chatHistoryProvider);
    final activeId = ref.watch(activeConversationIdProvider);
    return Container(
      width: kChatHistoryPaneWidth,
      color: context.kwaai.cardBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: KwaaiHeading('Chats'),
          ),
          Expanded(
            child: conversations.isEmpty
                ? Center(
                    child: Text(
                      'No chats yet.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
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

/// Title-bar button that shows or hides [ChatHistoryPane]. Disabled while
/// the window is too narrow for the pane.
class ChatHistoryToggle extends ConsumerWidget {
  const ChatHistoryToggle({super.key, required this.fits});

  final bool fits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(chatHistoryPaneOpenProvider);
    return IconButton(
      tooltip: !fits
          ? 'Widen the window to show chats'
          : open
          ? 'Hide chats'
          : 'Show chats',
      icon: const Icon(Icons.view_sidebar_outlined, size: 20),
      isSelected: open && fits,
      visualDensity: VisualDensity.compact,
      onPressed: fits
          ? () {
              ref.read(chatHistoryPaneOpenProvider.notifier).state = !open;
              ref.read(settingsProvider).setChatHistoryPaneOpen(!open);
            }
          : null,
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
    final confirmed = await showDialog<bool>(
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
          onTap: () => _transcript.open(c.id),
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
