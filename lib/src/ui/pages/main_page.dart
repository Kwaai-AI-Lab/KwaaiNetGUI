import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chat/chat_history.dart';
import '../../chat/chat_message.dart';
import '../../chat/chat_state.dart';
import '../../chat/conversation_cache_state.dart';
import '../../chat/generated/kwaai.pb.dart' as pb;
import '../../chat/kwaai_rpc_client.dart';
import '../../daemon/block_coverage_state.dart';
import '../../daemon/daemon_controller.dart';
import '../../daemon/daemon_state.dart';
import '../../daemon/features_state.dart';
import '../../media/voice_state.dart';
import '../../settings.dart';
import '../../tray/tray.dart';
import '../../update/release_checker.dart';
import '../../update/update_banner_spec.dart';
import '../../update/update_controller.dart';
import '../../window/window_focus.dart';
import '../../window/window_restore.dart';
import '../theme/kwaai_theme.dart';
import '../widgets/app_shell.dart';
import '../widgets/branded_title.dart';
import '../widgets/chat_history_pane.dart';
import '../widgets/inference_panel.dart';
import '../widgets/kwaai_chat_composer.dart';
import '../widgets/kwaai_markdown_body.dart';
import '../widgets/kwaai_status_bar.dart';
import '../widgets/service_status_view.dart';
import '../widgets/voice_controls.dart';
import 'rag_tab.dart';
import 'settings_page.dart';

class MainPage extends ConsumerStatefulWidget {
  const MainPage({
    super.key,
    required this.daemon,
    required this.settings,
    required this.tray,
  });

  final DaemonController daemon;
  final Settings settings;
  final TrayController tray;

  @override
  ConsumerState<MainPage> createState() => _MainPageState();
}

class _MainPageState extends ConsumerState<MainPage> {
  /// Label of the selected tab, or null for the first. By label rather than
  /// index, so toggling a tab on or off doesn't move the selection.
  String? _selectedLabel;

  /// Tabs that are visible based on current settings. The first entry
  /// is always the main chat (shard_run). Additional entries appear
  /// when developer/etc. toggles are on.
  List<_TabSpec> _visibleTabs(WidgetRef ref) {
    final localChatOn = ref.watch(localChatEnabledProvider);
    final ragOn = ref.watch(ragEnabledProvider);
    return [
      const _TabSpec(label: 'Chat', path: ChatPath.shardRun),
      if (ragOn) const _TabSpec(label: 'RAG'),
      if (localChatOn)
        const _TabSpec(label: 'Local chat', path: ChatPath.generateLocal),
    ];
  }

  void _openSettings() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => SettingsPage(
          daemon: widget.daemon,
          settings: widget.settings,
          tray: widget.tray,
          onSettingsChanged: () {},
        ),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  /// The tray's left click asks for "the window, at chat" — so drop anything
  /// pushed over this page (Settings) and select the first tab.
  void _onOpenAtChat() {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _selectedLabel = null);
  }

  @override
  Widget build(BuildContext context) {
    // Registered once and kept across rebuilds; MainPage stays mounted under
    // a pushed Settings route, so the request still lands there.
    ref.listen<int>(openAtChatProvider, (_, _) => _onOpenAtChat());
    final tabs = _visibleTabs(ref);
    // Fall back to the first tab if the user just turned off the one they
    // were on (e.g. disabled Local chat from Settings).
    var selectedTab = tabs.indexWhere((t) => t.label == _selectedLabel);
    if (selectedTab < 0) {
      selectedTab = 0;
      _selectedLabel = null;
    }

    return AppShell(
      child: ShellCard(
        // Single card — every corner touches the window edge.
        borderRadius: shellRadius(
          topLeft: true,
          topRight: true,
          bottomLeft: true,
          bottomRight: true,
        ),
        child: Column(
          children: [
            // Top bar carries the tab strip inline when more than one
            // tab is visible — single-tab mode collapses back to a
            // plain brand + settings icon header.
            _MainTopBar(
              onOpenSettings: _openSettings,
              tabs: tabs.length > 1 ? tabs : const [],
              selectedTab: selectedTab,
              onSelectTab: (i) =>
                  setState(() => _selectedLabel = tabs[i].label),
              // The KB picker belongs to the RAG tab alone; on any other
              // tab there is nothing for it to scope.
              showKbPicker: tabs[selectedTab].path == null,
              showHistoryToggle: tabs[selectedTab].path == ChatPath.shardRun,
              showPanelToggle: tabs[selectedTab].path == ChatPath.shardRun,
            ),
            const _UpdateBanner(),
            Expanded(
              child: IndexedStack(
                index: selectedTab,
                // Keyed so a tab keeps its state when another is toggled in
                // or out ahead of it.
                children: [
                  for (final t in tabs)
                    KeyedSubtree(
                      key: ValueKey(t.label),
                      child: switch (t.path) {
                        final path? => _ChatTab(
                          path: path,
                          onOpenSettings: _openSettings,
                        ),
                        null => const RagTab(),
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Per-tab metadata: display label + which gRPC operation drives the
/// chat surface.
///
/// [path] is null for tabs that aren't a chat surface at all (RAG), which
/// is what the body switch keys off. Kept as a nullable field rather than a
/// separate enum because chat tabs remain the common case and every other
/// tab is defined by what it *isn't* driving.
class _TabSpec {
  const _TabSpec({required this.label, this.path});
  final String label;
  final ChatPath? path;
}

/// The contents of one tab — body + input — driven by a [ChatPath].
class _ChatTab extends ConsumerWidget {
  const _ChatTab({required this.path, required this.onOpenSettings});

  final ChatPath path;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only on the distributed tab: local inference runs entirely in the
    // daemon's own process, so there is no route to show.
    final showPanel =
        path == ChatPath.shardRun && ref.watch(inferencePanelVisibleProvider);

    final chat = Column(
      children: [
        Expanded(
          child: _ChatBody(path: path, onOpenSettings: onOpenSettings),
        ),
        _ChatSlowBar(path: path),
        _ChatErrorBar(path: path),
        _ChatInputBar(path: path),
      ],
    );

    // History belongs to the distributed chat alone; Local chat is a
    // developer surface with nothing worth keeping.
    final showHistory = path == ChatPath.shardRun;
    if (!showPanel && !showHistory) return chat;

    final historyOpen = showHistory && ref.watch(chatHistoryPaneOpenProvider);
    // Window width, the same measure the title-bar toggle uses, so the two
    // never disagree about whether the pane fits.
    final withHistory =
        historyOpen &&
        chatHistoryPaneFits(
          MediaQuery.sizeOf(context).width,
          withPanel: showPanel,
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (withHistory) ...[
          const ChatHistoryPane(),
          const VerticalDivider(width: 1),
        ],
        Expanded(child: chat),
        if (showPanel) ...[
          const VerticalDivider(width: 1),
          const InferencePanel(),
        ],
      ],
    );
  }
}

/// SegmentedButton-based tab selector. Same visual primitive as the
/// Mode picker on Settings → Appearance, so the two read as siblings.
class _MainTabSegmented extends StatelessWidget {
  const _MainTabSegmented({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<_TabSpec> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final accent = context.kwaai.accentPrimary;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final focused = WindowFocusScope.of(context);
    final selectedFill = focused ? accent : kSelectedUnfocusedFill;
    final selectedFg = focused ? Colors.white : onSurface;
    final unselectedFill = onSurface.withValues(alpha: 0.12);
    final unselectedFg = onSurface.withValues(alpha: 0.6);

    return SegmentedButton<int>(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? selectedFill
              : unselectedFill,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? selectedFg : unselectedFg,
        ),
        side: const WidgetStatePropertyAll(BorderSide.none),
        visualDensity: VisualDensity.compact,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        ),
      ),
      showSelectedIcon: false,
      segments: [
        for (var i = 0; i < tabs.length; i++)
          ButtonSegment(value: i, label: Text(tabs[i].label)),
      ],
      selected: {selectedIndex},
      onSelectionChanged: (s) => onSelect(s.first),
    );
  }
}

class _MainTopBar extends StatelessWidget {
  const _MainTopBar({
    required this.onOpenSettings,
    this.tabs = const [],
    this.selectedTab = 0,
    this.onSelectTab,
    this.showKbPicker = false,
    this.showHistoryToggle = false,
    this.showPanelToggle = false,
  });

  final VoidCallback onOpenSettings;

  /// Visible tabs. When empty, the bar collapses to just the brand
  /// and the settings icon (single-chat mode).
  final List<_TabSpec> tabs;
  final int selectedTab;
  final ValueChanged<int>? onSelectTab;

  /// Whether to offer the knowledge-base picker. True only on the RAG
  /// tab; the picker itself also hides when no KB exists yet.
  final bool showKbPicker;

  /// Whether to offer the chat history toggle — on the Chat tab only.
  final bool showHistoryToggle;

  /// Whether to offer the inference panel toggle — on the Chat tab, and
  /// only while the panel is enabled in Settings.
  final bool showPanelToggle;

  @override
  Widget build(BuildContext context) {
    // Top-align everything in the 52px bar so the brand lines up with
    // the macOS traffic lights (which sit ~top: 11). The segmented
    // button is taller than the brand text, so its top inset is
    // smaller — picked empirically to land the button label's text
    // baseline on the brand title's baseline.
    const brandTop = 11.0;
    const tabTop = 4.0;
    return SizedBox(
      height: 52,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left inset clears the native macOS traffic lights.
          const SizedBox(width: 80),
          const Padding(
            padding: EdgeInsets.only(top: brandTop),
            child: BrandedTitle(),
          ),
          if (showHistoryToggle) ...[
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: tabTop + 2),
              child: Consumer(
                builder: (context, ref, _) => ChatHistoryToggle(
                  // The chat tab spans the window, so its width decides.
                  fits: chatHistoryPaneFits(
                    MediaQuery.sizeOf(context).width,
                    withPanel: ref.watch(inferencePanelVisibleProvider),
                  ),
                ),
              ),
            ),
          ],
          if (tabs.isNotEmpty) ...[
            const SizedBox(width: 24),
            Padding(
              padding: const EdgeInsets.only(top: tabTop),
              child: _MainTabSegmented(
                tabs: tabs,
                selectedIndex: selectedTab,
                onSelect: (i) => onSelectTab?.call(i),
              ),
            ),
          ],
          // Two Spacers rather than one: they share the leftover width
          // equally, which centres the picker between the tab strip and
          // the settings icon regardless of how wide either grows.
          const Spacer(),
          if (showKbPicker)
            const Padding(
              padding: EdgeInsets.only(top: tabTop),
              child: RagKbPicker(),
            ),
          const Spacer(),
          if (showPanelToggle) const InferencePanelToggle(),
          // No tooltip here, deliberately. This is the one control that both
          // carries a tooltip and pushes an opaque route (Settings). Once that
          // route covers the page, the tooltip's owner sits inside
          // TickerMode(enabled: false), so the fade-out started when the
          // pointer left never ticks, and the tooltip's OverlayPortal child
          // stays mounted offstage. The overlay only relays out onstage
          // entries' portal children, yet the stuck one re-dirties itself
          // every frame — so the next window resize trips
          // `size == theater.size` in overlay.dart (Flutter 3.44). Debug-only,
          // but it halts the debugger every time. Repro with a failing test:
          // ../flutter-tooltip-resize-repro. The icon keeps its semantic
          // label for assistive tech.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: IconButton(
              icon: const Icon(Icons.settings, semanticLabel: 'Settings'),
              onPressed: onOpenSettings,
            ),
          ),
        ],
      ),
    );
  }
}

/// Pinned info banner shown under the top bar when a newer GUI release is
/// available. Its content follows the install state machine — offer, download
/// progress, ready-to-restart, or failure — via the pure [updateBannerSpec]
/// mapping. Collapses to nothing when there's no pending update.
class _UpdateBanner extends ConsumerWidget {
  const _UpdateBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(updateBannerProvider);
    if (pending == null) return const SizedBox.shrink();

    final stage = ref.watch(updateStageProvider);
    if (!showUpdateBanner(stage)) return const SizedBox.shrink();

    final availability = ref.read(updateAvailabilityProvider.notifier);
    final installer = ref.read(updateStageProvider.notifier);
    final supported =
        ref.watch(updateInstallSupportedProvider).valueOrNull ?? false;
    final spec = updateBannerSpec(
      stage: stage,
      version: pending.version,
      installSupported: supported,
    );

    void run(UpdateBannerAction a) {
      switch (a) {
        case UpdateBannerAction.update:
          // The one branch that keeps the old behaviour alive: with no
          // swappable install root we still send the user to the release page.
          if (supported) {
            installer.start(pending);
          } else {
            availability.openReleasePage();
          }
        case UpdateBannerAction.restart:
          installer.installAndRestart();
        case UpdateBannerAction.cancel:
          installer.cancel();
        case UpdateBannerAction.retry:
          installer.retry();
        case UpdateBannerAction.openReleasePage:
          availability.openReleasePage();
        case UpdateBannerAction.later:
          availability.later();
        case UpdateBannerAction.skip:
          availability.skip();
      }
    }

    final accent = context.kwaai.accentPrimary;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return KwaaiStatusBar(
      severity: spec.severity,
      message: spec.message,
      onDismiss: spec.dismissible ? installer.dismiss : null,
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (spec.progress != null || spec.indeterminate) ...[
            SizedBox(
              width: 120,
              child: LinearProgressIndicator(
                value: spec.progress,
                minHeight: 4,
              ),
            ),
            const SizedBox(width: 8),
          ],
          for (final a in spec.actions)
            TextButton(
              onPressed: () => run(a),
              // Same shrink as BootstrapDownBanner's action: the default
              // 40px button minimum would make this bar taller than the
              // Settings page's pinned bars.
              style: TextButton.styleFrom(
                foregroundColor: _isPrimary(a) ? accent : muted,
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 24),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(_label(a)),
            ),
        ],
      ),
    );
  }

  static bool _isPrimary(UpdateBannerAction a) =>
      a == UpdateBannerAction.update ||
      a == UpdateBannerAction.restart ||
      a == UpdateBannerAction.retry;

  static String _label(UpdateBannerAction a) => switch (a) {
    UpdateBannerAction.update => 'Update',
    UpdateBannerAction.restart => 'Restart now',
    UpdateBannerAction.cancel => 'Cancel',
    UpdateBannerAction.retry => 'Retry',
    UpdateBannerAction.openReleasePage => 'Open release page',
    UpdateBannerAction.later => 'Later',
    UpdateBannerAction.skip => 'Skip',
  };
}

/// The chat surface. Gated on whether we have a live gRPC connection
/// to the daemon — not whether the daemon's PID is alive. The two
/// can diverge (the daemon may be starting up, restarting, or have
/// its socket gone stale), and what actually matters for the chat
/// UI is whether a Chat call would succeed right now.
class _ChatBody extends ConsumerWidget {
  const _ChatBody({required this.path, required this.onOpenSettings});

  final ChatPath path;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The chat surface only renders when the daemon is actually
    // reachable via gRPC — but the *status copy* below reflects the
    // daemon lifecycle (starting / running / stopping / stopped), so
    // the user gets useful detail rather than a generic "connecting".
    final conn =
        ref.watch(kwaaiRpcConnectionProvider).valueOrNull ??
        RpcConnection.connecting;
    if (conn == RpcConnection.connected) {
      return _ChatTranscript(path: path);
    }

    final ext = context.kwaai;
    final transition = ref.watch(daemonTransitionProvider);
    final status = ref.watch(daemonStatusProvider).valueOrNull;

    final Color spinnerColor;
    final String headline;
    final bool spinner;
    final bool showStoppedSub;
    switch (transition) {
      case DaemonTransition.starting:
        spinnerColor = ext.statusTransitioning;
        headline = 'Starting service…';
        spinner = true;
        showStoppedSub = false;
      case DaemonTransition.stopping:
        spinnerColor = ext.statusTransitioning;
        headline = 'Stopping service…';
        spinner = true;
        showStoppedSub = false;
      case DaemonTransition.none:
        if (status == null) {
          // Haven't received the first status reading yet — distinguish
          // this muted "Checking…" from a confident "Service is stopped"
          // that would flicker the moment the probe lands.
          spinnerColor = Theme.of(context).colorScheme.onSurfaceVariant
              .withValues(alpha: 0.4);
          headline = 'Checking service…';
          spinner = true;
          showStoppedSub = false;
        } else if (status.running) {
          // PID is alive but the RPC channel isn't ready yet — either
          // the daemon is mid-init (DHT bootstrap / inference setup
          // before the gRPC listener binds) or the socket was just
          // recreated and we're about to reconnect.
          spinnerColor = ext.statusTransitioning;
          headline = 'Connecting to service…';
          spinner = true;
          showStoppedSub = false;
        } else {
          spinnerColor = ext.statusStopped;
          headline = 'Service is stopped';
          spinner = false;
          showStoppedSub = true;
        }
    }

    final mutedStyle = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    return ServiceStatusView(
      headline: headline,
      spinner: spinner,
      spinnerColor: spinnerColor,
      subtitle: showStoppedSub
          ? Text.rich(
              TextSpan(
                style: mutedStyle,
                children: [
                  const TextSpan(text: 'Open '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: onOpenSettings,
                        child: Text(
                          'settings',
                          style: mutedStyle?.copyWith(
                            color: ext.accentPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const TextSpan(text: ' to start or configure the service.'),
                ],
              ),
            )
          : null,
    );
  }
}

/// Chat input. Enabled only when the service is up AND there's no
/// in-flight stream. While stopped / starting / stopping it stays
/// visible but inert.
class _ChatInputBar extends ConsumerStatefulWidget {
  const _ChatInputBar({required this.path});

  final ChatPath path;

  @override
  ConsumerState<_ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends ConsumerState<_ChatInputBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  /// True once we've handed focus to the input. Used to gate the
  /// auto-focus to a single shot — without this the field would yank
  /// focus back from the user any time `canSend` rebuilds (e.g. they
  /// click somewhere else mid-stream).
  bool _autofocused = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// Esc ends a conversation, wherever the focus is: the composer loses it
  /// while a reply streams.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        widget.path != ChatPath.shardRun ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    final voice = ref.read(voiceControllerProvider.notifier);
    if (!voice.inConversation) return false;
    unawaited(voice.endConversation());
    return true;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Sends the typed message; with nothing typed, continues a reply the
  /// token limit or Stop cut off.
  void _send() {
    final text = _controller.text.trim();
    final notifier = ref.read(chatTranscriptProvider(widget.path).notifier);
    if (text.isNotEmpty) {
      _controller.clear();
      _composerCleared(sent: true);
      notifier.send(text);
    } else if (_continues) {
      notifier.continueLast();
    } else {
      return;
    }
    _focusNode.requestFocus();
  }

  bool get _continues =>
      widget.path == ChatPath.shardRun &&
      canContinue(ref.read(chatTranscriptProvider(widget.path)));

  /// Stops the reply and reading it aloud, whichever is running.
  void _stop() {
    if (ref.read(chatStreamingProvider(widget.path))) {
      // Asks the daemon to abort generation, not just this client's
      // subscription — see ChatTranscriptNotifier.cancel.
      ref.read(chatTranscriptProvider(widget.path).notifier).cancel();
    }
    ref.read(voiceControllerProvider.notifier).stopReading();
    _focusNode.requestFocus();
  }

  /// Only the Chat tab's composer has the microphone.
  void _composerCleared({required bool sent}) {
    if (widget.path != ChatPath.shardRun) return;
    ref.read(voiceControllerProvider.notifier).composerCleared(sent: sent);
  }

  void _newChat() {
    _controller.clear();
    _composerCleared(sent: false);
    ref.read(chatTranscriptProvider(widget.path).notifier).newChat();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final conn = ref.watch(kwaaiRpcConnectionProvider).valueOrNull;
    final streaming = ref.watch(chatStreamingProvider(widget.path));
    final reading = ref.watch(
      voiceControllerProvider.select((s) => s.speaking != null),
    );
    final connected = conn == RpcConnection.connected;
    // Only the mesh path depends on block coverage; local chat runs alone.
    final readiness = connected && widget.path == ChatPath.shardRun
        ? ref.watch(inferenceReadinessProvider)
        : InferenceReadiness.unknown;
    final blocked = readiness.level == ReadinessLevel.blocked;
    final canSend = connected && !streaming && !blocked;
    final kwaai = context.kwaai;
    final sendColor = switch (readiness.level) {
      ReadinessLevel.unknown => null,
      ReadinessLevel.ready => kwaai.semanticSuccess,
      ReadinessLevel.fragile => kwaai.semanticWarning,
      ReadinessLevel.blocked => kwaai.semanticError,
    };
    final transcript = ref.watch(chatTranscriptProvider(widget.path));
    final hasTranscript = transcript.isNotEmpty;
    final continues =
        widget.path == ChatPath.shardRun && canContinue(transcript);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final isChat = widget.path == ChatPath.shardRun;
    final micOn = isChat && ref.watch(sttAvailableProvider);
    final speakerOn = isChat && ref.watch(ttsAvailableProvider);
    ref.listen(voiceControllerProvider.select((s) => s.notice), (_, notice) {
      if (notice == null) return;
      showVoiceNotice(context, notice);
      ref.read(voiceControllerProvider.notifier).clearNotice();
    });

    // First time the input becomes usable, claim focus so the user
    // can start typing without clicking. Single-shot — doesn't yank
    // focus back if they navigate away mid-session.
    if (canSend && !_autofocused) {
      _autofocused = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }

    // Return focus to the composer when a response finishes. The field is
    // disabled while streaming, which drops focus, so without this the user
    // has to click back into it before typing their next message. Fires on
    // the streaming→idle edge only (not every rebuild), and however the turn
    // ended — completed, errored, or cancelled.
    ref.listen<bool>(chatStreamingProvider(widget.path), (was, now) {
      if (was == true && !now) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Only reclaim focus if the user hasn't moved on to something
          // else in the meantime — stealing focus back would be worse
          // than the extra click.
          if (mounted && !_focusNode.hasFocus) _focusNode.requestFocus();
        });
      }
    });

    // The node's own shard.max_tokens, only when set: it caps every reply.
    final maxTokens = widget.path == ChatPath.shardRun
        ? ref.watch(chatConfigProvider).valueOrNull?.maxTokens
        : null;

    final composerRow = Row(
      // `end` would sit this row's 32px New Chat button flush on the
      // bottom edge while the send button sits _kButtonInset up from
      // the pill's inner edge — two different baselines, so the icon
      // reads misaligned. Centring matches them on the collapsed
      // pill; when the composer grows upward New Chat stays centred
      // against it, which is the sane place for a whole-conversation
      // action anyway.
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // New Chat sits outside the composer pill so it reads as a
        // distinct workspace action, not part of the input.
        //
        // Sized explicitly to the composer's own button geometry:
        // left to its default 48x48 Material tap target it would be
        // taller than the collapsed pill and would drive the row's
        // height, pushing the input visibly downward.
        IconButton(
          tooltip: 'New chat',
          // A touch larger than the send arrow's 18: that glyph is
          // backed by a filled 32px circle while this one is bare,
          // and a bare outline at 18 reads undersized next to it.
          icon: const Icon(Icons.add_comment_outlined, size: 22),
          onPressed: hasTranscript ? _newChat : () {},
          color: onSurface.withValues(alpha: hasTranscript ? 0.85 : 0.45),
          style: IconButton.styleFrom(
            minimumSize: const Size(
              kComposerButtonDiameter,
              kComposerButtonDiameter,
            ),
            padding: EdgeInsets.zero,
            shape: const CircleBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: KwaaiChatComposer(
            controller: _controller,
            focusNode: _focusNode,
            enabled: canSend,
            onSend: canSend ? _send : null,
            // Non-null only while streaming, which is what swaps the
            // send button over to stop.
            onStop: streaming || reading ? _stop : null,
            // The hint shows only on an empty composer, which is
            // exactly when Send continues a cut-off reply.
            hintText: blocked
                ? readiness.describe()
                : continues
                ? 'Send to continue the reply, or type a new message…'
                : 'Enter message…',
            sendColor: sendColor,
            continues: continues,
            sendTooltip: sendColor == null
                ? null
                : '${readiness.describe()}\n'
                      'Enter to send, Shift+Enter for newline',
            beforeSend: micOn && connected
                ? MicButton(
                    controller: _controller,
                    onAutoSend: () {
                      if (!ref.read(chatStreamingProvider(widget.path))) {
                        _send();
                      }
                    },
                  )
                : null,
          ),
        ),
        if (speakerOn) ...[const SizedBox(width: 6), const AutoReadToggle()],
      ],
    );

    final bar = Padding(
      // Symmetric vertically: an asymmetric inset (more below than
      // above) makes the pill hang low in its band. The composer's
      // own _kButtonInset already spaces the controls inside the
      // pill, so this only needs to separate the pill from the
      // transcript above and the window edge below.
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: composerRow,
    );

    // The label sits in the bar's top padding, so the bar keeps its height
    // and the transcript above it doesn't move.
    final barWithLabel = Stack(
      clipBehavior: Clip.none,
      children: [
        bar,
        if (maxTokens != null)
          Positioned(
            // Above the bar's edge, for air between label and composer.
            top: -2,
            right: 16 + 12,
            child: Text(
              'Max $maxTokens response tokens',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 10,
                height: 1.1,
                color: onSurface.withValues(alpha: 0.5),
              ),
            ),
          ),
      ],
    );

    return SafeArea(
      top: false,
      // The cache warning sits above the bar, so it reads above the label.
      child: widget.path == ChatPath.shardRun
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CacheExpiryHint(focusNode: _focusNode),
                barWithLabel,
              ],
            )
          : barWithLabel,
    );
  }
}

/// Warns, above the composer, that the daemon's cached context for this
/// conversation has likely expired. Re-checked every 15 s and on focus.
class _CacheExpiryHint extends ConsumerStatefulWidget {
  const _CacheExpiryHint({required this.focusNode});

  final FocusNode focusNode;

  @override
  ConsumerState<_CacheExpiryHint> createState() => _CacheExpiryHintState();
}

class _CacheExpiryHintState extends ConsumerState<_CacheExpiryHint> {
  static const _recheck = Duration(seconds: 15);
  Timer? _timer;
  bool _watching = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_recheckNow);
    _timer = Timer.periodic(_recheck, (_) {
      if (_watching) _recheckNow();
    });
  }

  void _recheckNow() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.focusNode.removeListener(_recheckNow);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = ref.watch(activeConversationIdProvider);
    final report = id == null
        ? null
        : ref.watch(conversationCacheProvider.select((m) => m[id]));
    final streaming = ref.watch(chatStreamingProvider(ChatPath.shardRun));
    final expiry = cacheExpiryMs(report);
    final expired = cacheLikelyExpired(expiry, DateTime.now());
    _watching = expiry != null && !expired;
    if (streaming || !expired) return const SizedBox.shrink();

    final info = context.kwaai.semanticInfo;
    final dim = Theme.of(context).colorScheme.onSurfaceVariant
        .withValues(alpha: 0.8);
    // Full-width info wash, same 0.12 tint as KwaaiStatusBar. Content lines
    // up with the New Chat button; the margin clears the max-tokens label.
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: info.withValues(alpha: 0.12),
      child: Row(
        children: [
          Icon(Icons.history_toggle_off, size: 14, color: info),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Context cache likely expired — this reply may take longer',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: dim),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Scrolling transcript of chat messages. Auto-scrolls to the bottom
/// on every rebuild so streaming tokens stay in view.
class _ChatTranscript extends ConsumerStatefulWidget {
  const _ChatTranscript({required this.path});

  final ChatPath path;

  @override
  ConsumerState<_ChatTranscript> createState() => _ChatTranscriptState();
}

class _ChatTranscriptState extends ConsumerState<_ChatTranscript> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatTranscriptProvider(widget.path));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    if (messages.isEmpty) {
      return Center(
        child: Text(
          'Send a message to start.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }

    final droppedAbove = widget.path == ChatPath.shardRun
        ? contextDroppedAbove(
            messages,
            windowStart: ref
                .read(chatTranscriptProvider(widget.path).notifier)
                .windowStart,
            exchanges: ref.watch(contextExchangesProvider),
          )
        : null;

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: messages.length,
      itemBuilder: (context, i) {
        final msg = messages[i];
        final isUser = msg.role == 'user';
        final accent = context.kwaai.accentPrimary;
        final scheme = Theme.of(context).colorScheme;
        final bubble = Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisAlignment: isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: isUser
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    if (msg.text.isEmpty && msg.streaming)
                      // No tokens yet — show the animated Kwaai walk
                      // so the user can see we're actively waiting on
                      // the daemon. Replaced by the bubble below as
                      // soon as the first token arrives.
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Image.asset(
                          'assets/kwaaiai-walk-anim.gif',
                          width: 32,
                          height: 32,
                        ),
                      )
                    else if (msg.text.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isUser
                              ? accent.withValues(alpha: 0.12)
                              : context.kwaai.elevatedSurface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        // Assistant output is markdown from the model;
                        // user text is shown verbatim, since someone
                        // typing `a * b * c` means asterisks rather than
                        // emphasis.
                        child: isUser
                            ? SelectableText(
                                msg.text,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: scheme.onSurface),
                              )
                            : KwaaiMarkdownBody(
                                text: msg.text,
                                // The dots/splat were inline WidgetSpans
                                // before markdown; passing them down lets
                                // the body tack them onto its final line
                                // so they still trail the last word
                                // rather than dropping to a row below.
                                trailing: msg.streaming
                                    ? _StreamingDots(color: scheme.onSurface)
                                    // Cut off or stopped: still dots say
                                    // there is more, and Send fetches it.
                                    : widget.path == ChatPath.shardRun &&
                                          msg.continuable
                                    ? _StreamingDots(
                                        color: scheme.onSurface,
                                        animate: false,
                                      )
                                    // Text plus an error means the stream
                                    // died part-way: mark where it stopped
                                    // so a truncated answer can't be
                                    // mistaken for a complete one.
                                    : msg.error != null
                                    ? _TruncationSplat(
                                        color: context.kwaai.buttonDestructive,
                                      )
                                    : null,
                              ),
                      ),
                    if (!isUser &&
                        !msg.streaming &&
                        msg.text.isNotEmpty &&
                        widget.path == ChatPath.shardRun &&
                        ref.watch(ttsAvailableProvider))
                      SpeakMessageButton(message: msg),
                    // Errors are not rendered inline — they surface in the
                    // full-width bar above the composer, where they get the
                    // room to be read and can't be scrolled out of view.
                    // A truncated bubble is marked with the splat above.
                  ],
                ),
              ),
            ],
          ),
        );
        if (i != droppedAbove) return bubble;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [const _ContextDroppedDivider(), bubble],
        );
      },
    );
  }
}

/// Marks where the context window starts: the exchanges above it, bar the
/// first, are no longer sent to the model.
class _ContextDroppedDivider extends StatelessWidget {
  const _ContextDroppedDivider();

  @override
  Widget build(BuildContext context) {
    final dim = Theme.of(context).colorScheme.onSurfaceVariant
        .withValues(alpha: 0.7);
    final line = Expanded(child: Divider(color: dim.withValues(alpha: 0.3)));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          line,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Earlier messages are no longer sent, except the first',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: dim, fontSize: 11),
            ),
          ),
          line,
        ],
      ),
    );
  }
}

/// Compact error badge rendered below (or instead of) an assistant
/// bubble when its stream failed. Red icon + message in the theme's
/// destructive color so it reads as distinct from normal model output.
/// Friendly rendering of a [ChatError]. Switches on the structured
/// proto code rather than grepping the message — daemon strings are
/// fair game for the "show details" disclosure but never drive the
/// headline.
({String headline, String? details}) _friendlyChatError(ChatError err) {
  // Mirror kwaai.v1.Error.Code values. Kept inline here (rather than
  // importing the generated enum) so the dispatcher is readable at a
  // glance and so adding a new code only requires one switch arm.
  switch (err.code) {
    case 1: // INVALID_ARGUMENT
      return (headline: 'Invalid request.', details: err.message);
    case 2: // NOT_FOUND
      return (headline: 'Not found.', details: err.message);
    case 3: // UNAVAILABLE
      return (
        headline: 'Lost connection to the service.',
        details: err.message,
      );
    case 4: // CANCELLED
      return (headline: 'Cancelled.', details: null);
    case 6: // UNIMPLEMENTED
      return (
        headline: 'The daemon doesn\'t support this operation yet.',
        details: err.message,
      );
    case 7: // NO_PEERS_FOR_MODEL
      return (
        headline: 'No peers are serving this model on the network yet.',
        details: err.message,
      );
    case 8: // INSUFFICIENT_COVERAGE
      return (
        headline: 'Not enough peers — some model blocks aren\'t being served.',
        details: err.message,
      );
    case 9: // ALL_CANDIDATES_FAILED
      return (
        headline: 'Not enough peers available for distributed inference.',
        details: err.message,
      );
    case 10: // MODEL_LOAD_FAILED
      return (
        headline: 'The daemon couldn\'t load the configured model.',
        details: err.message,
      );
    case 5: // INTERNAL
    case 0: // UNKNOWN
    default:
      // Default: surface the raw error verbatim — caller likely
      // needs the detail to debug.
      return (headline: err.message, details: null);
  }
}

/// Tells the user a run is taking a while, without calling it a failure.
///
/// Distributed prefill on a large model genuinely runs into minutes, and
/// the run is usually healthy — so this informs and leaves the decision
/// alone. Stopping is already one click away on the composer.
class _ChatSlowBar extends ConsumerWidget {
  const _ChatSlowBar({required this.path});

  final ChatPath path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(chatSlowNoticeProvider(path));
    final decision = path == ChatPath.shardRun
        ? ref.watch(chatCacheDecisionProvider)
        : null;
    final cacheLine = decision == null
        ? null
        : cacheDecisionLine(decision.report, firstTurn: decision.firstTurn);
    if (notice == null && cacheLine == null) return const SizedBox.shrink();

    final reusing =
        decision?.report.state == pb.ConversationCache_State.HIT ||
        decision?.report.state == pb.ConversationCache_State.PARTIAL;
    final warn = notice == null && reusing
        ? context.kwaai.semanticInfo
        : context.kwaai.statusTransitioning;
    // "Still working" only when the daemon has actually said so recently.
    // Without telemetry there is no evidence either way, and claiming
    // progress we cannot see would be worse than admitting the silence.
    final slowLine = notice == null
        ? null
        : notice.active
        ? 'Still working — ${_humanElapsed(notice.elapsed)} so far. '
              'Peers can take a while on the first token.'
        : 'Waiting on the daemon — ${_humanElapsed(notice.elapsed)} so far.';
    final headline = [?cacheLine, ?slowLine].join('\n');

    return Padding(
      // Matches _ChatErrorBadge so the two bars line up with the composer.
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: warn.withValues(alpha: 0.10),
          border: Border.all(color: warn.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              notice == null && reusing ? Icons.bolt : Icons.hourglass_top,
              size: 16,
              color: warn,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                headline,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: warn),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "45s", "1m 30s" — short enough to sit inline in a one-line bar.
String _humanElapsed(Duration d) {
  if (d.inMinutes < 1) return '${d.inSeconds}s';
  final mins = d.inMinutes;
  final secs = d.inSeconds % 60;
  return secs == 0 ? '${mins}m' : '${mins}m ${secs}s';
}

/// Full-width error bar pinned directly above the composer.
///
/// Errors used to render inline in the transcript, where a `Flexible`
/// bubble squeezed them into a narrow column and they scrolled away with
/// the message. Here they span the viewport at the composer's own left/
/// right inset, so a long daemon message has room to wrap and stays put
/// while the user reads it.
///
/// Shows the most recent error in the transcript and nothing when there
/// is none, so a failure clears as soon as the next turn starts.
class _ChatErrorBar extends ConsumerStatefulWidget {
  const _ChatErrorBar({required this.path});

  final ChatPath path;

  @override
  ConsumerState<_ChatErrorBar> createState() => _ChatErrorBarState();
}

class _ChatErrorBarState extends ConsumerState<_ChatErrorBar> {
  /// The error the user has closed, held by identity. Dismissal is a
  /// view concern only — the message keeps its [ChatMessage.error] so
  /// the transcript's truncation marker still renders — and it is
  /// scoped to this one error, so the next failure raises the bar
  /// again rather than being silently swallowed.
  ChatError? _dismissed;

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatTranscriptProvider(widget.path));
    ChatError? latest;
    for (final m in messages) {
      if ((m.error ?? m.continueError) case final e?) latest = e;
    }
    if (latest == null || identical(latest, _dismissed)) {
      return const SizedBox.shrink();
    }
    // Keyed by identity so switching to a different error collapses any
    // expanded details rather than carrying the old disclosure state over.
    final error = latest;
    return _ChatErrorBadge(
      key: ObjectKey(error),
      error: error,
      onDismiss: () => setState(() => _dismissed = error),
    );
  }
}

class _ChatErrorBadge extends StatefulWidget {
  const _ChatErrorBadge({
    super.key,
    required this.error,
    required this.onDismiss,
  });

  final ChatError error;

  /// Closes the bar. The error stays on its message — this only stops
  /// it occupying space above the composer once the user has read it.
  final VoidCallback onDismiss;

  @override
  State<_ChatErrorBadge> createState() => _ChatErrorBadgeState();
}

class _ChatErrorBadgeState extends State<_ChatErrorBadge> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final dest = context.kwaai.buttonDestructive;
    final (:headline, :details) = _friendlyChatError(widget.error);
    return Padding(
      // Horizontal inset matches _ChatInputBar so the bar's edges line up
      // with the composer directly below it. The 4px bottom keeps it off
      // the composer — the transcript's own bottom padding handles the top.
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: dest.withValues(alpha: 0.10),
          border: Border.all(color: dest.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline, size: 16, color: dest),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    headline,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: dest),
                  ),
                ),
                // Close sits at the top right, aligned with the headline's
                // first line rather than centred on a multi-line message.
                // Negative right margin pulls it back toward the bar's
                // edge, recovering the icon button's own padding so it
                // reads as inset by the same 12px as the text.
                const SizedBox(width: 8),
                Transform.translate(
                  offset: const Offset(4, -2),
                  child: IconButton(
                    tooltip: 'Dismiss',
                    onPressed: widget.onDismiss,
                    icon: const Icon(Icons.close, size: 14),
                    style: IconButton.styleFrom(
                      foregroundColor: dest.withValues(alpha: 0.7),
                      minimumSize: const Size(20, 20),
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ),
              ],
            ),
            if (details != null) ...[
              const SizedBox(height: 4),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    // Align text under the icon-then-gap.
                    padding: const EdgeInsets.only(left: 24),
                    child: Text(
                      _expanded ? 'Hide details' : 'Show details',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: dest.withValues(alpha: 0.7),
                        decoration: TextDecoration.underline,
                        decorationColor: dest.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
              ),
              if (_expanded) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: SelectableText(
                    details,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: dest.withValues(alpha: 0.85),
                      fontFamily: kwaaiMonoFamily,
                      fontFamilyFallback: kwaaiMonoFallback,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Inline marker appended to an assistant bubble whose stream died
/// part-way through, so a truncated answer is visibly truncated rather
/// than reading as a complete (if odd) response.
///
/// Sits in the destructive colour to tie it to the error bar below, and
/// carries a tooltip because a bare glyph isn't self-explanatory.
class _TruncationSplat extends StatelessWidget {
  const _TruncationSplat({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Response incomplete — the stream stopped here',
      child: Text(
        ' ✻',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: color, height: 1),
      ),
    );
  }
}

/// Inline "…" animation appended to a streaming assistant bubble.
/// Each dot fades in on its own 1/3 of the cycle so the user can see
/// the stream is still alive even when the model pauses between tokens.
class _StreamingDots extends StatefulWidget {
  const _StreamingDots({required this.color, this.animate = true});

  final Color color;

  /// False draws the dots still, at a fixed opacity.
  final bool animate;

  @override
  State<_StreamingDots> createState() => _StreamingDotsState();
}

class _StreamingDotsState extends State<_StreamingDots>
    with TickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_StreamingDots old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// A ticker only while animating: still dots cost no frames.
  void _sync() {
    if (widget.animate && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..repeat();
    } else if (!widget.animate && _controller != null) {
      _controller!.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Widget _row(double? t) => Padding(
    padding: const EdgeInsets.only(left: 2),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [_dot(t, 0.0), _dot(t, 1 / 3), _dot(t, 2 / 3)],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (c == null) return _row(null);
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => _row(c.value),
    );
  }

  /// [t] null: still, at a mid opacity.
  Widget _dot(double? t, double phase) {
    // Triangle wave offset by `phase`: ramps 0→1 over the first half
    // of each dot's slot, then back to 0. Keeps min opacity above zero
    // so the dots remain visible (just dim) at their trough.
    var opacity = 0.6;
    if (t != null) {
      final local = ((t - phase) % 1.0 + 1.0) % 1.0;
      final ramp = local < 0.5 ? local * 2 : (1 - local) * 2;
      opacity = 0.25 + 0.75 * ramp;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Container(
        width: 4,
        height: 4,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: opacity),
        ),
      ),
    );
  }
}
