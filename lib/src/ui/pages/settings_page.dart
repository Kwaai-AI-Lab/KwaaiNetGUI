import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../chat/kwaai_rpc_client.dart';
import '../../daemon/config_file.dart';
import '../../daemon/daemon_controller.dart';
import '../../daemon/daemon_state.dart';
import '../../daemon/features_state.dart';
import '../../media/voice_input.dart';
import '../../media/voice_state.dart';
import '../../media/voices.dart';
import '../../daemon/paths.dart';
import '../../settings.dart';
import '../../update/release_checker.dart';
import '../../update/update_banner_spec.dart';
import '../../update/update_controller.dart';
import '../../tray/tray.dart';
import '../../window/window_focus.dart';
import '../theme/kwaai_theme.dart';
import '../theme/theme_controller.dart';
import '../theme/theme_variants.dart';
import '../widgets/app_shell.dart';
import '../widgets/branded_title.dart';
import '../widgets/config_editor_dialog.dart';
import '../widgets/kwaai_button.dart';
import '../widgets/kwaai_dropdown.dart';
import '../widgets/kwaai_heading.dart';
import '../widgets/kwaai_status_bar.dart';
import '../widgets/kwaai_text_field.dart';
import '../widgets/voice_controls.dart';
import 'dht_tab.dart';
import 'peers_tab.dart';
import 'sharding_tab.dart';
import 'storage_tab.dart';

/// Fill color for unselected/secondary controls — segmented-button segments
/// and secondary buttons (e.g. Stop daemon).
const Color kUnselectedFill = Color(0xFFEFEFEF);

/// Index of the currently-selected settings tab. The pinned bottom bar
/// uses this together with the loaded snapshot and draft to decide
/// whether Apply should be enabled — keeping the dirty computation in
/// one place avoids per-tab post-frame publishes racing across the
/// IndexedStack (which builds every tab even when offscreen).
/// Fill color for *selected* controls when the app window is not focused —
/// the accent tint desaturates to gray, matching native macOS behaviour.
const Color kSelectedUnfocusedFill = Color(0xFFD4D4D4);

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({
    super.key,
    required this.daemon,
    required this.settings,
    required this.tray,
    required this.onSettingsChanged,
  });

  final DaemonController daemon;
  final Settings settings;
  final TrayController tray;
  final VoidCallback onSettingsChanged;

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  int _selectedTab = 0;

  Future<void> _start() => ref.read(daemonTransitionProvider.notifier).start();

  Future<void> _stop() => ref.read(daemonTransitionProvider.notifier).stop();

  void _onSelectTab(int i) {
    setState(() => _selectedTab = i);
  }

  Widget _buildStatusTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatusHeader(
                  // The trailing slot's contents swap based on
                  // lifecycle mode — Start/Stop when the app owns the
                  // daemon, an info chip when it's externally managed.
                  // Both are wrapped in a fixed-height Center so the
                  // status header row's vertical extent is constant —
                  // toggling the binary-location radio never reflows
                  // the card.
                  trailing: SizedBox(
                    height: 36,
                    child: Center(
                      child: widget.settings.mode == DaemonMode.external
                          ? const _ExternallyManagedNote()
                          : Consumer(
                              builder: (context, ref, _) {
                                final status = ref
                                    .watch(daemonStatusProvider)
                                    .valueOrNull;
                                final busy =
                                    ref.watch(daemonTransitionProvider) !=
                                    DaemonTransition.none;
                                final unknown = !busy && status == null;
                                final running = status?.running ?? false;
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    KwaaiButton(
                                      label: 'Start',
                                      icon: Icons.play_arrow,
                                      onPressed: (unknown || running || busy)
                                          ? null
                                          : _start,
                                    ),
                                    const SizedBox(width: 8),
                                    KwaaiButton(
                                      label: 'Stop',
                                      icon: Icons.stop,
                                      variant: KwaaiButtonVariant.destructive,
                                      onPressed: (unknown || !running || busy)
                                          ? null
                                          : _stop,
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('KwaaiNet binary location'),
                const SizedBox(height: 8),
                _DaemonSourcePicker(
                  daemon: widget.daemon,
                  settings: widget.settings,
                  onChanged: () {
                    setState(() {});
                    widget.onSettingsChanged();
                    // The user changed the binary source — assume the
                    // previous "not found" / spawn error no longer
                    // applies. They can re-trigger by clicking Start.
                    ref.read(daemonErrorProvider.notifier).clear();
                    // A different binary means a different version; re-probe
                    // so the status header stops showing the old one. The
                    // per-option probes go too: editing the custom path
                    // changes what that row resolves to.
                    ref.invalidate(daemonVersionProvider);
                    ref.invalidate(binaryVersionForModeProvider);
                    // If a daemon is already running, the binary swap
                    // doesn't take effect until the user restarts —
                    // surface the prompt so they know. It clears on the
                    // next start (or by dismissing the bar).
                    final running =
                        ref.read(daemonStatusProvider).valueOrNull?.running ??
                        false;
                    if (running) {
                      ref.read(restartNeededProvider.notifier).mark();
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            child: ConfigFileSection(
              // An external daemon's KWAAINET_HOME is its supervisor's.
              external: widget.settings.mode == DaemonMode.external,
            ),
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('Service'),
                const SizedBox(height: 4),
                _StartOnStartupToggle(
                  settings: widget.settings,
                  // External mode: the app doesn't own lifecycle, so
                  // auto-starting on launch is meaningless. Grey out
                  // for symmetry with _KeepInTrayToggle.
                  enabled: widget.settings.mode != DaemonMode.external,
                  onChanged: () {
                    setState(() {});
                    widget.onSettingsChanged();
                  },
                ),
                _KeepInTrayToggle(
                  settings: widget.settings,
                  tray: widget.tray,
                  // Keep-in-tray is about preserving the GUI-managed
                  // daemon across window close; meaningless in external
                  // mode where the user owns the daemon's lifecycle.
                  enabled: widget.settings.mode != DaemonMode.external,
                  onChanged: () {
                    setState(() {});
                    widget.onSettingsChanged();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _UpdatesCard(settings: widget.settings),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          // Two layouts only: a side rail (icon + label) on wider/desktop
          // viewports, and a bottom nav bar on narrow/mobile-sized ones.
          final bottomNav = width < 600;

          final settingsContent = Column(
            children: [
              _SettingsTopBar(
                onClose: () => Navigator.of(context).pop(),
                clearTrafficLights: bottomNav,
              ),
              Expanded(
                child: IndexedStack(
                  index: _selectedTab,
                  children: [
                    _buildStatusTab(),
                    // Mounted only while selected: the IndexedStack builds
                    // every child even offscreen, and building ShardingTab is
                    // what opens (autoDispose: and closes) its live
                    // block-coverage subscription to the daemon.
                    if (_selectedTab == _shardingTabIndex)
                      const ShardingTab()
                    else
                      const SizedBox.shrink(),
                    // Same treatment, and for the same reason: mounting
                    // this opens a subscription that makes the daemon
                    // dial every advertised storage node.
                    if (_selectedTab == _storageTabIndex)
                      const StorageTab()
                    else
                      const SizedBox.shrink(),
                    // Same again: mounting this subscribes to the daemon's
                    // live swarm state, which it samples every 5s.
                    if (_selectedTab == _peersTabIndex)
                      const PeersTab()
                    else
                      const SizedBox.shrink(),
                    // Same again: mounting this asks the daemon to enumerate
                    // its hivemind store, and re-asks on every refresh.
                    if (_selectedTab == _dhtTabIndex)
                      const DhtTab()
                    else
                      const SizedBox.shrink(),
                    ChatSettingsTab(settings: widget.settings),
                    AudioSettingsTab(settings: widget.settings),
                    const ContributeTab(),
                    const _NetworkTab(),
                    const _AppearanceTab(),
                    _ExperimentalTab(settings: widget.settings),
                    _DeveloperTab(settings: widget.settings),
                    const _AboutTab(),
                  ],
                ),
              ),
              // Pinned to the bottom of the Settings card, persistent
              // across tabs: restart-needed prompt + error/update/Apply.
              _RestartNeededBar(settings: widget.settings),
            ],
          );

          if (bottomNav) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ShellCard(
                    gutter: const EdgeInsets.fromLTRB(
                      kShellGutter,
                      kShellGutter,
                      kShellGutter,
                      0,
                    ),
                    // Top-left/-right touch the window edge → rounded;
                    // the bottom (against the nav bar) stays sharp.
                    borderRadius: shellRadius(topLeft: true, topRight: true),
                    // No content inset here — the top bar clears the traffic
                    // lights itself (via clearTrafficLights), matching
                    // MainPage. The side-rail layout insets the *nav* card
                    // instead, since its top bar lives in the other card.
                    child: settingsContent,
                  ),
                ),
                ShellCard(
                  gutter: const EdgeInsets.all(kShellGutter),
                  borderRadius: shellRadius(
                    bottomLeft: true,
                    bottomRight: true,
                  ),
                  child: SettingsNav(
                    axis: Axis.horizontal,
                    extended: true,
                    selectedIndex: _selectedTab,
                    onSelect: _onSelectTab,
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ShellCard(
                gutter: const EdgeInsets.all(kShellGutter),
                // Left edge touches the window → rounded; right edge faces
                // the content card → sharp.
                borderRadius: shellRadius(topLeft: true, bottomLeft: true),
                contentPadding: const EdgeInsets.only(
                  top: kMacOSTitlebarHeight,
                ),
                child: SettingsNav(
                  axis: Axis.vertical,
                  extended: true,
                  selectedIndex: _selectedTab,
                  onSelect: _onSelectTab,
                ),
              ),
              Expanded(
                child: ShellCard(
                  // Left gutter is half the full margin — splits the gap
                  // between the nav card and the content card.
                  gutter: const EdgeInsets.fromLTRB(
                    kShellGutter,
                    kShellGutter,
                    kShellGutter,
                    kShellGutter,
                  ),
                  // Right edge touches the window → rounded; left edge
                  // faces the nav card → sharp (kShellInnerRadius). The
                  // asymmetric corners visually echo the nav/content
                  // split.
                  borderRadius: shellRadius(topRight: true, bottomRight: true),
                  child: settingsContent,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SettingsNavEntry {
  const _SettingsNavEntry(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

const _settingsNavEntries = <_SettingsNavEntry>[
  _SettingsNavEntry(
    Icons.monitor_heart_outlined,
    Icons.monitor_heart,
    'Status',
  ),
  _SettingsNavEntry(Icons.grid_view_outlined, Icons.grid_view, 'Sharding'),
  _SettingsNavEntry(Icons.storage_outlined, Icons.storage, 'VPK'),
  // Live p2p state. Named "Peers" rather than "Network" because that name is
  // already taken below by the bind/initial-peers *configuration* tab.
  _SettingsNavEntry(Icons.hub_outlined, Icons.hub, 'Peers'),
  // The hivemind DHT's contents, as opposed to the Kademlia routing table the
  // Peers tab shows — different layer, different store.
  _SettingsNavEntry(Icons.key_outlined, Icons.key, 'DHT'),
  _SettingsNavEntry(Icons.chat_bubble_outline, Icons.chat_bubble, 'Chat'),
  _SettingsNavEntry(Icons.volume_up_outlined, Icons.volume_up, 'Audio'),
  _SettingsNavEntry(
    Icons.volunteer_activism_outlined,
    Icons.volunteer_activism,
    'Contribute',
  ),
  _SettingsNavEntry(Icons.lan_outlined, Icons.lan, 'Network'),
  _SettingsNavEntry(Icons.palette_outlined, Icons.palette, 'Appearance'),
  _SettingsNavEntry(Icons.science_outlined, Icons.science, 'Experimental'),
  _SettingsNavEntry(Icons.bug_report_outlined, Icons.bug_report, 'Developer'),
  _SettingsNavEntry(Icons.info_outline, Icons.info, 'About'),
];

/// Indices of the tabs in [_settingsNavEntries] / the IndexedStack that
/// hold live gRPC subscriptions. Unlike their read-only siblings these
/// are only mounted while actually selected, so the daemon isn't polling
/// the DHT — or dialling storage nodes — for a view nobody is looking at.
const _shardingTabIndex = 1;
const _storageTabIndex = 2;
const _peersTabIndex = 3;
const _dhtTabIndex = 4;

@visibleForTesting
class SettingsNav extends StatelessWidget {
  const SettingsNav({
    required this.axis,
    required this.extended,
    required this.selectedIndex,
    required this.onSelect,
  });

  final Axis axis;
  final bool extended;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    // Bottom nav (horizontal) uses fully-rounded pill buttons; the side
    // rail uses the card-concentric small radius.
    final pill = axis == Axis.horizontal;
    final items = [
      for (var i = 0; i < _settingsNavEntries.length; i++)
        _SettingsNavItem(
          entry: _settingsNavEntries[i],
          selected: i == selectedIndex,
          extended: extended,
          pill: pill,
          onTap: () => onSelect(i),
        ),
    ];

    if (axis == Axis.horizontal) {
      // Scrolls sideways on a narrow window; the min width keeps it centred
      // when everything fits.
      return Padding(
        padding: const EdgeInsets.all(kShellInset),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: item,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: extended ? 172 : 64,
      // Scrolls so a short window clips the rail instead of overflowing it.
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kShellInset,
                  vertical: 2,
                ),
                child: item,
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsNavItem extends StatelessWidget {
  const _SettingsNavItem({
    required this.entry,
    required this.selected,
    required this.extended,
    required this.onTap,
    this.pill = false,
  });

  final _SettingsNavEntry entry;
  final bool selected;
  final bool extended;

  /// When true, render as a fully-rounded pill (bottom nav bar) rather than
  /// the small card-concentric radius (side rail).
  final bool pill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.kwaai.accentPrimary;
    final fg = selected ? accent : Theme.of(context).colorScheme.onSurface;
    final icon = Icon(
      selected ? entry.selectedIcon : entry.icon,
      size: 20,
      color: fg,
    );

    final radius = pill
        ? BorderRadius.circular(999)
        : BorderRadius.circular(concentricRadius(kShellRadius, kShellInset));
    return Material(
      color: selected ? accent.withValues(alpha: 0.12) : Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: extended ? 12 : 0,
            vertical: 8,
          ),
          child: extended
              ? Row(
                  children: [
                    icon,
                    const SizedBox(width: 12),
                    Text(
                      entry.label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: fg,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                )
              : Center(child: icon),
        ),
      ),
    );
  }
}

class _SettingsTopBar extends StatelessWidget {
  const _SettingsTopBar({
    required this.onClose,
    this.clearTrafficLights = false,
  });

  final VoidCallback onClose;

  /// When this bar is the top-left card (bottom-nav layout), the native
  /// traffic lights overlap it — inset the brand to clear them, matching
  /// MainPage's top bar.
  final bool clearTrafficLights;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Stack(
        children: [
          // Back arrow. clearTrafficLights pushes it right of the macOS
          // window controls in bottom-nav layout.
          Positioned(
            top: 2,
            left: clearTrafficLights ? 72 : 8,
            child: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: onClose,
            ),
          ),
          // Brand sits to the right of the back arrow. Same top inset as
          // MainPage's brand so it doesn't drift between pages.
          Positioned(
            top: 11,
            left: clearTrafficLights ? 116 : 52,
            child: const BrandedTitle(),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Settings',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusHeader extends ConsumerWidget {
  const _StatusHeader({this.trailing});

  /// Optional trailing widget rendered on the right of the status row.
  /// Used by the Status tab to inline Start/Stop next to the indicator.
  final Widget? trailing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final transition = ref.watch(daemonTransitionProvider);
    // Distinguish "we haven't yet learned the daemon state" from
    // "we know it's stopped" — the former should render in a muted
    // unknown state, not as a confident "Stopped" that flickers to
    // "Running" the moment the first probe lands.
    final statusAsync = ref.watch(daemonStatusProvider);
    final status = statusAsync.valueOrNull;
    // An explicit port names a daemon this app does not manage — in the NAT
    // test topology, a container with no PID on this host — so the local
    // status file describes some other process, or none. Reachability is the
    // only honest signal there, the same swap daemonAvailableProvider makes
    // for the data tabs. `connecting` is only ever the initial state (a
    // failed probe publishes `disconnected`), so reading it as "unknown"
    // cannot flicker.
    final conn = grpcPortOverridden
        ? ref.watch(kwaaiRpcConnectionProvider).valueOrNull
        : null;
    final unknown =
        transition == DaemonTransition.none &&
        (grpcPortOverridden
            ? conn == null || conn == RpcConnection.connecting
            : status == null);
    final running = grpcPortOverridden
        ? conn == RpcConnection.connected
        : status?.running ?? false;
    // Version of the *running* daemon, over gRPC. Shown as soon as the daemon
    // answers — including part-way through a start, which is exactly when the
    // selected binary-location row hands the display back over. Hidden once
    // stopped, where those rows carry the versions instead.
    final stopped = transition == DaemonTransition.none && !unknown && !running;
    final version = stopped
        ? null
        : ref.watch(daemonVersionProvider).valueOrNull;

    final Color color;
    final textColor = unknown ? cs.onSurfaceVariant : cs.onSurface;
    final List<Widget> bitWidgets = [];

    Widget bitText(String s) => Text(
      s,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: textColor),
    );

    if (unknown) {
      color = cs.onSurfaceVariant.withValues(alpha: 0.4);
      bitWidgets.add(bitText('Checking…'));
    } else {
      switch (transition) {
        case DaemonTransition.starting:
          color = context.kwaai.statusTransitioning;
          bitWidgets.add(bitText('Starting…'));
        case DaemonTransition.stopping:
          color = context.kwaai.statusTransitioning;
          bitWidgets.add(bitText('Stopping…'));
        case DaemonTransition.none:
          color = running
              ? context.kwaai.statusRunning
              : context.kwaai.statusStopped;

          void sep() => bitWidgets.add(bitText('  •  '));

          if (grpcPortOverridden) {
            // "Stopped" would be a claim about a daemon we cannot see, so the
            // failure reads as unreachable instead. Nothing else from the
            // status file belongs here either: pid, uptime, memory and CPU
            // all describe this host's process, not the one on that port.
            bitWidgets.add(bitText(running ? 'Running' : 'Unreachable'));
            sep();
            bitWidgets.add(bitText('port $envGrpcPort'));
            bitWidgets.add(const SizedBox(width: 4));
            bitWidgets.add(
              Tooltip(
                message:
                    '$kGrpcPortEnvVar=$envGrpcPort — this app is talking to a '
                    'daemon on that port, not one it manages locally.',
                child: Icon(
                  Icons.lan_outlined,
                  size: 16,
                  color: cs.onSurfaceVariant,
                ),
              ),
            );
          } else {
            final s = status!;
            bitWidgets.add(bitText(running ? 'Running' : 'Stopped'));
            if (running && s.pid != null) {
              sep();
              bitWidgets.add(bitText('pid ${s.pid}'));
              // Info icon sits immediately after the pid bit, before
              // the next separator — quick visual cue that the stats
              // below come from a PID-only probe.
              if (s.source == 'pid') {
                bitWidgets.add(const SizedBox(width: 4));
                bitWidgets.add(
                  Tooltip(
                    message: 'Status from PID probe only — full stats appear once daemon writes kwaainet.status',
                    child: Icon(
                      Icons.info_outline,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                );
              }
            }
            if (s.uptimeSecs != null) {
              sep();
              bitWidgets.add(bitText('up ${_fmtDuration(s.uptimeSecs!)}'));
            }
            if (s.memoryMb != null) {
              sep();
              bitWidgets.add(bitText('${s.memoryMb!.toStringAsFixed(0)} MB'));
            }
            if (s.cpuPercent != null) {
              sep();
              bitWidgets.add(
                bitText('${s.cpuPercent!.toStringAsFixed(1)}% CPU'),
              );
            }
          }
      }
    }

    // Version tails the row. Null (and so omitted) whenever the daemon isn't
    // running, or when it is but won't report one — a daemon older than
    // StatusReply.version, with no readable binary to fall back to. Better a
    // missing bit than a "v?" placeholder that reflows once it resolves.
    if (version != null) {
      bitWidgets.add(bitText('  •  '));
      bitWidgets.add(
        Tooltip(
          message: 'Version of the running KwaaiNet daemon',
          child: bitText('v$version'),
        ),
      );
    }

    return Row(
      children: [
        Icon(Icons.circle, color: color, size: 14),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: bitWidgets,
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }

  String _fmtDuration(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    final s = secs % 60;
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }
}

/// Toggle for the "start the service automatically at app launch"
/// preference. Reads / writes [Settings.startServiceOnStartup].
class _StartOnStartupToggle extends StatefulWidget {
  const _StartOnStartupToggle({
    required this.settings,
    required this.onChanged,
    this.enabled = true,
  });
  final Settings settings;
  final VoidCallback onChanged;

  /// When false, rendered greyed-out and inert. Used in external
  /// daemon mode where the app doesn't own the lifecycle.
  final bool enabled;

  @override
  State<_StartOnStartupToggle> createState() => _StartOnStartupToggleState();
}

class _StartOnStartupToggleState extends State<_StartOnStartupToggle> {
  late bool _value = widget.settings.startServiceOnStartup;

  Future<void> _set(bool v) async {
    setState(() => _value = v);
    await widget.settings.setStartServiceOnStartup(v);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return _SwitchRow(
      label: 'Start service on startup',
      value: _value,
      onChanged: _set,
      enabled: widget.enabled,
    );
  }
}

/// Toggle for the "keep running in the menu bar when the window is closed"
/// preference. Reads / writes [Settings.keepInTrayOnClose].
class _KeepInTrayToggle extends StatefulWidget {
  const _KeepInTrayToggle({
    required this.settings,
    required this.tray,
    required this.onChanged,
    this.enabled = true,
  });
  final Settings settings;
  final TrayController tray;
  final VoidCallback onChanged;

  /// When false, the toggle is rendered greyed-out and inert. Used
  /// when the daemon is externally managed — keep-in-tray only makes
  /// sense when the GUI owns the daemon's lifecycle.
  final bool enabled;

  @override
  State<_KeepInTrayToggle> createState() => _KeepInTrayToggleState();
}

class _KeepInTrayToggleState extends State<_KeepInTrayToggle> {
  late bool _value = widget.settings.keepInTrayOnClose;

  Future<void> _set(bool v) async {
    setState(() => _value = v);
    await widget.settings.setKeepInTrayOnClose(v);
    // Install / remove the menu-bar icon to match. Off ⇒ no tray.
    await widget.tray.setEnabled(v);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return _SwitchRow(
      label: 'Keep running in tray when window is closed',
      value: _value,
      onChanged: _set,
      enabled: widget.enabled,
    );
  }
}

/// The height every settings row keeps, whatever its controls show.
const double _kSettingRowHeight = 40;

/// A settings row of [_kSettingRowHeight]; only a wrapped label is taller.
class _RowBox extends StatelessWidget {
  const _RowBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: _kSettingRowHeight),
    child: child,
  );
}

/// Compact choice row — label on the left, a [KwaaiDropdown] on the right.
/// What [_SwitchRow] is to a bool, this is to a setting with three states.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hintText,
    this.onReset,
  });

  final String label;

  /// Null while the config key is absent; [hintText] then shows the default.
  final T? value;
  final List<KwaaiDropdownItem<T>> items;
  final ValueChanged<T> onChanged;
  final String? hintText;

  /// Clears a set config key; null while it is unset.
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return _RowBox(
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
            ),
          ),
          const SizedBox(width: 6),
          _ResetSlot(onReset: onReset),
          // The dropdown sizes itself to its widest label; cap it so a long
          // one cannot push the row's label into an ellipsis.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: KwaaiDropdown<T>(
              items: items,
              value: value,
              hintText: hintText,
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact switch row — label on the left, scaled-down Switch on the right,
/// the whole row tappable. Mirrors `_RadioRow`'s visual rhythm so radios
/// and switches read as siblings.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.isSet = true,
    this.onReset,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// False while the key is absent from config: [value] is then the
  /// daemon's default, drawn greyed.
  final bool isSet;

  /// Clears the key; offered while it is set.
  final VoidCallback? onReset;

  /// When false, the switch + tap target go inert and the label is
  /// muted. Used by toggles whose meaning depends on another setting
  /// (e.g. keep-in-tray makes no sense when the daemon is external).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final focused = WindowFocusScope.of(context);
    final activeFill = focused
        ? context.kwaai.accentPrimary
        : kSelectedUnfocusedFill;
    final labelColor = enabled
        ? cs.onSurface
        : cs.onSurface.withValues(alpha: 0.38);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: enabled ? () => onChanged(!value) : null,
      child: _RowBox(
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: labelColor),
              ),
            ),
            const SizedBox(width: 6),
            _ResetSlot(
              width: 48,
              onReset: isSet && enabled ? onReset : null,
              child: isSet ? null : _DefaultTag(enabled: enabled),
            ),
            // The scaled Switch keeps its full layout height; shrink it to
            // fit the row.
            SizedBox(
              height: 32,
              child: Opacity(
                // Disabled is already muted; fading it twice would lose it.
                opacity: isSet || !enabled ? 1 : 0.45,
                child: Transform.scale(
                  scale: 0.67,
                  child: Switch(
                    value: value,
                    onChanged: enabled ? onChanged : null,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    activeThumbColor: Colors.white,
                    activeTrackColor: enabled
                        ? activeFill
                        : cs.onSurface.withValues(alpha: 0.12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "default" beside a control whose config key is absent.
class _DefaultTag extends StatelessWidget {
  const _DefaultTag({this.enabled = true});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      'default',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: cs.onSurfaceVariant.withValues(alpha: enabled ? 0.8 : 0.38),
      ),
    );
  }
}

/// Space beside a control for the button that clears its config key, or for
/// [child] while there is nothing to clear. Takes the same room either way,
/// so setting a value moves nothing.
class _ResetSlot extends StatelessWidget {
  const _ResetSlot({this.onReset, this.child, this.width = _size});

  static const double _size = 28;

  final VoidCallback? onReset;
  final Widget? child;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: _size,
      child: Align(
        alignment: Alignment.centerRight,
        child: onReset == null
            ? FittedBox(fit: BoxFit.scaleDown, child: child)
            : IconButton(
                tooltip: 'Use the default',
                icon: const Icon(Icons.undo, size: 16),
                onPressed: onReset,
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(_size),
                  minimumSize: Size.zero,
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
      ),
    );
  }
}

class _DaemonSourcePicker extends StatefulWidget {
  const _DaemonSourcePicker({
    required this.daemon,
    required this.settings,
    required this.onChanged,
  });
  final DaemonController daemon;
  final Settings settings;
  final VoidCallback onChanged;

  @override
  State<_DaemonSourcePicker> createState() => _DaemonSourcePickerState();
}

class _DaemonSourcePickerState extends State<_DaemonSourcePicker> {
  late final TextEditingController _pathController = TextEditingController(
    text: widget.settings.customPath ?? '',
  );

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _set(DaemonMode m) async {
    if (m == widget.settings.mode) return;
    await widget.settings.setMode(m);
    widget.onChanged();
  }

  Future<void> _commitCustomPath(String path) async {
    // onEditingComplete fires on every focus loss, edited or not — commit
    // only a genuinely different path so merely tabbing out of the field
    // doesn't prompt a restart.
    final next = path.isEmpty ? null : path;
    if (next == widget.settings.customPath) return;
    await widget.settings.setCustomPath(next);
    widget.onChanged();
  }

  Future<void> _browseForPath() async {
    try {
      final res = await FilePicker.platform.pickFiles();
      if (res == null || res.files.isEmpty) return;
      final path = res.files.single.path;
      if (path == null) return;
      _pathController.text = path;
      await _commitCustomPath(path);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('File picker failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    // The effective mode, so the override reads as the plain "managed
    // externally" selection it makes the app behave as. The stored pref is
    // still not rewritten — it applies again the moment the variable is gone.
    final forced = Settings.externalDaemonForced;
    final mode = widget.settings.mode;
    final systemBinaryFound = widget.daemon.findSystemBinary() != null;
    return RadioGroup<DaemonMode>(
      groupValue: mode,
      onChanged: (m) {
        // Inert while the env override pins the mode — changing the stored
        // value here would have no visible effect until the app is
        // restarted without the variable, which reads as a broken control.
        if (m == null || forced) return;
        _set(m);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RadioRow(value: DaemonMode.builtIn, label: builtInDaemonLabel),
          // "Use system" is only selectable when kwaainet is on PATH.
          _RadioRow(
            value: DaemonMode.system,
            label: 'Use system',
            enabled: systemBinaryFound,
          ),
          _PathRow(child: _SystemPathResult(daemon: widget.daemon)),
          const _RadioRow(value: DaemonMode.custom, label: 'Use other…'),
          // Always rendered, disabled until "Use other…" is selected. The
          // disabled state greys both the field and the browse button.
          _PathRow(
            child: Builder(
              builder: (context) {
                final isCustom = mode == DaemonMode.custom;
                return KwaaiTextField(
                  controller: _pathController,
                  hintText: '/path/to/kwaainet',
                  enabled: isCustom,
                  onSubmitted: _commitCustomPath,
                  onEditingComplete: () =>
                      _commitCustomPath(_pathController.text),
                  trailing: IconButton(
                    tooltip: 'Browse…',
                    icon: const Icon(Icons.folder_open, size: 18),
                    onPressed: isCustom ? _browseForPath : null,
                    visualDensity: VisualDensity.compact,
                  ),
                );
              },
            ),
          ),
          const _RadioRow(
            value: DaemonMode.external,
            label: 'Service managed externally',
          ),
          const _PathRow(child: _ExternalModeHelp()),
          if (KwaainetPaths.isSandboxed) const _PathRow(child: _SandboxNote()),
        ],
      ),
    );
  }
}

/// Shown only when this instance runs against a project-local sandbox rather
/// than `~/.kwaainet`. Without it, two GUIs look identical, behave
/// differently, and nothing on screen says why.
class _SandboxNote extends StatelessWidget {
  const _SandboxNote();

  @override
  Widget build(BuildContext context) {
    return Text(
      'Dev sandbox: this app has its own node identity, config and ports '
      'under ${KwaainetPaths.home} — separate from an installed KwaaiNet.',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// Helper text shown under the "Service managed externally" radio. Kept
/// muted and short — clarifies the trade-off (the app won't try to spawn
/// or terminate the daemon; it just observes the gRPC channel).
class _ExternalModeHelp extends StatelessWidget {
  const _ExternalModeHelp();

  @override
  Widget build(BuildContext context) {
    return Text(
      'The app will not start or stop the service. Run kwaainet '
      'yourself (launchd, systemd, Docker, or `kwaainet start` in a '
      'terminal); the GUI only observes the gRPC channel.',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// Compact blue info chip shown in the status header's trailing slot
/// (where Start/Stop live in other modes) when the daemon is
/// externally managed. Uses [KwaaiThemeExtension.semanticInfo] so the
/// chip reads as informational (blue) across all theme variants —
/// independent of whatever the accent color happens to be.
class _ExternallyManagedNote extends StatelessWidget {
  const _ExternallyManagedNote();

  @override
  Widget build(BuildContext context) {
    final info = context.kwaai.semanticInfo;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: info.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: info.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.info_outline, size: 14, color: info),
          const SizedBox(width: 6),
          Text(
            'Service managed externally',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: info),
          ),
        ],
      ),
    );
  }
}

/// Compact radio row — radio control with its label pulled right up against
/// it, the whole row tappable. Must sit inside a `RadioGroup<DaemonMode>`.
/// When [enabled] is false the row is greyed out and not selectable.
class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.value,
    required this.label,
    this.enabled = true,
  });

  final DaemonMode value;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final group = RadioGroup.maybeOf<DaemonMode>(context);
    final disabledColor = Theme.of(context).colorScheme.onSurface
        .withValues(alpha: 0.38);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      // The row is tappable anywhere, so it has to make the check the
      // Radio itself makes: re-picking the active option is not a change,
      // and firing onChanged would flag the setting dirty for nothing.
      onTap: enabled
          ? () {
              if (group == null || group.groupValue == value) return;
              group.onChanged(value);
            }
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            // Shrink the Material Radio visually. Radio has no size prop,
            // so scale the rendered painter; the hit-testing inside the
            // InkWell keeps the row tap-friendly. Fill desaturates to
            // gray when the app window is unfocused, matching buttons +
            // toggles.
            Transform.scale(
              scale: 0.8,
              child: Radio<DaemonMode>(
                value: value,
                enabled: enabled,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                fillColor: WidgetStateProperty.resolveWith((states) {
                  if (!states.contains(WidgetState.selected)) return null;
                  return WindowFocusScope.of(context)
                      ? context.kwaai.accentPrimary
                      : kSelectedUnfocusedFill;
                }),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: enabled ? null : disabledColor),
              ),
            ),
            if (enabled) _RadioRowVersion(mode: value),
          ],
        ),
      ),
    );
  }
}

/// Version chip trailing a binary-location option, e.g. `v0.5.4`.
///
/// Exactly one version is on screen at a time, and it never blinks out during
/// a start:
///
///  * **Stopped** — every option shows the version it would launch.
///  * **Starting** — only the *selected* option keeps its version, bridging
///    the gap until the daemon can answer for itself.
///  * **Running** — nothing here; the status header carries the live daemon's
///    version. If the daemon can't report one (older than
///    `StatusReply.version`), no version is shown anywhere: an on-disk
///    reading is not evidence about the running process, and showing it in
///    the daemon's place would assert something we haven't verified.
///
/// Renders nothing — no placeholder, no reserved space — while the probe is
/// in flight or when the binary can't report a version (missing file,
/// external mode), so an unresolvable row looks exactly like today's.
class _RadioRowVersion extends ConsumerWidget {
  const _RadioRowVersion({required this.mode});

  final DaemonMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // External mode has no candidate binary to probe — the supervisor owns
    // it. Skip the process spawn entirely rather than waiting for it to fail.
    if (mode == DaemonMode.external) return const SizedBox.shrink();

    final transition = ref.watch(daemonTransitionProvider);
    final status = ref.watch(daemonStatusProvider).valueOrNull;
    final stopped = status != null && !status.running;

    if (transition == DaemonTransition.starting) {
      // Bridging a start: the selected row stands in until the daemon takes
      // over, so the display doesn't blink out mid-transition. Bounded by the
      // transition itself, not by "until a version arrives" — against a
      // daemon that never reports one, the latter would leave a disk reading
      // on screen for the process's whole lifetime, implying it describes the
      // running daemon.
      final selected =
          RadioGroup.maybeOf<DaemonMode>(context)?.groupValue == mode;
      if (!selected) return const SizedBox.shrink();
    } else if (!stopped) {
      // Running (or not yet known): the daemon owns the version display. If
      // it can't report one, nothing is shown — never a disk reading standing
      // in for the running process.
      return const SizedBox.shrink();
    }

    final version = ref.watch(binaryVersionForModeProvider(mode)).valueOrNull;
    if (version == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        'v$version',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _PathRow extends StatelessWidget {
  const _PathRow({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Left inset matches where a _RadioRow's label starts: the compact
    // Radio's layout box (~32px) + the 6px SizedBox after it.
    return Padding(
      padding: const EdgeInsets.fromLTRB(38, 0, 16, 12),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
  }
}

class _SystemPathResult extends StatelessWidget {
  const _SystemPathResult({required this.daemon});
  final DaemonController daemon;

  @override
  Widget build(BuildContext context) {
    final path = daemon.findSystemBinary();
    if (path == null) {
      return Text(
        'No kwaainet binary found',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: context.kwaai.error),
      );
    }
    return SelectableText.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodyMedium,
        children: [
          const TextSpan(text: 'Binary found at: '),
          TextSpan(
            text: path,
            style: const TextStyle(
              fontFamily: kwaaiMonoFamily,
              fontFamilyFallback: kwaaiMonoFallback,
            ),
          ),
        ],
      ),
    );
  }
}

/// Curated list of HuggingFace model IDs the GUI offers via the Features
/// dropdown. The daemon doesn't expose a catalog API yet, so this is a
/// hand-maintained list — swap to a runtime fetch when one lands.
const List<String> _knownModels = [
  'unsloth/Llama-3.1-8B-Instruct',
  'unsloth/Llama-3-8B',
  'unsloth/Llama-3.2-3B-Instruct',
  'mistralai/Mistral-7B-Instruct-v0.3',
  'Qwen/Qwen2.5-7B-Instruct',
  'microsoft/Phi-3-mini-4k-instruct',
];

/// Sentinel value used by the Model dropdown to represent "Other…" — when
/// chosen, a free-form text field appears for the user to type an
/// arbitrary HuggingFace model id.
const String _otherModelSentinel = '__other__';

@visibleForTesting
class ContributeTab extends ConsumerWidget {
  const ContributeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(featuresProvider);
    return loaded.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Failed to load config: $e'),
      ),
      data: (snapshot) {
        // Seed the draft on first render after the load. Doing it here
        // (instead of in build) is safe because the draft is a Notifier
        // whose seed() is idempotent.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(featuresDraftProvider.notifier).seed(snapshot);
        });
        final draft = ref.watch(featuresDraftProvider) ?? snapshot;
        return _DraftTabLayout(
          sections: [
            _FeatureCard(
              child: _ShardingSection(draft: draft, onDisk: snapshot),
            ),
            const SizedBox(height: 12),
            _FeatureCard(child: _StorageSection(draft: draft)),
          ],
        );
      },
    );
  }
}

/// Persist the draft to config.yaml + flag restart-needed + refresh the
/// on-disk snapshot provider. Shared by the Contribute and Network tabs.
Future<void> _applyDraft(WidgetRef ref) async {
  try {
    await ref.read(featuresDraftProvider.notifier).apply();
  } catch (e) {
    // A failed write must not look like a clean apply: surface it in the
    // same bar instead of marking restart-needed for a config that never
    // changed.
    ref.read(daemonErrorProvider.notifier).set('Could not save config: $e');
    return;
  }
  ref.read(restartNeededProvider.notifier).mark();
  ref.invalidate(featuresProvider);
}

/// Standard layout for a draft-backed settings tab: just a scrolling
/// list of section cards. The Apply button is rendered by the
/// page-level [_RestartNeededBar] so it shares the pinned bottom bar
/// with status messages.
class _DraftTabLayout extends StatelessWidget {
  const _DraftTabLayout({required this.sections});

  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: sections,
      ),
    );
  }
}

class _NetworkTab extends ConsumerWidget {
  const _NetworkTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(featuresProvider);
    return loaded.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Failed to load config: $e'),
      ),
      data: (snapshot) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(featuresDraftProvider.notifier).seed(snapshot);
        });
        final draft = ref.watch(featuresDraftProvider) ?? snapshot;
        return _DraftTabLayout(
          sections: [
            _FeatureCard(child: _IdentitySection(draft: draft)),
            const SizedBox(height: 12),
            _FeatureCard(child: _NetworkBindSection(draft: draft)),
            const SizedBox(height: 12),
            _FeatureCard(child: _InitialPeersSection(draft: draft)),
            const SizedBox(height: 12),
            _FeatureCard(child: _ReachabilitySection(draft: draft)),
            const SizedBox(height: 12),
            _FeatureCard(child: _HealthMonitoringSection(draft: draft)),
          ],
        );
      },
    );
  }
}

class _ReachabilitySection extends ConsumerWidget {
  const _ReachabilitySection({required this.draft});
  final ConfigSnapshot draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(featuresDraftProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Reachability'),
        const SizedBox(height: 4),
        _SwitchRow(
          label: 'Force private reachability (disable AutoNAT)',
          value: draft.forcePrivateEffective,
          isSet: draft.forcePrivate != null,
          onChanged: notifier.setForcePrivate,
          onReset: () => notifier.setForcePrivate(null),
        ),
        _SwitchRow(
          // Off means a genuinely NATed node: no port mapping requested, so
          // the node falls back to relays and hole punching. That is the
          // setting to reach for when testing those paths, or when you would
          // rather the node did not ask the router to open a port.
          label: 'Map port via UPnP',
          value: draft.enableUpnpEffective,
          isSet: draft.enableUpnp != null,
          onChanged: notifier.setEnableUpnp,
          onReset: () => notifier.setEnableUpnp(null),
        ),
        _SwitchRow(
          // Off is for networks that block or throttle UDP; the node then
          // listens and dials over TCP only.
          label: 'Enable QUIC transport',
          value: draft.enableQuicEffective,
          isSet: draft.enableQuic != null,
          onChanged: notifier.setEnableQuic,
          onReset: () => notifier.setEnableQuic(null),
        ),
        Tooltip(
          message:
              'Automatic listens on IPv6 when the host has it. Required '
              'refuses to start without an IPv6 listener. Off never binds '
              'IPv6. Takes effect on restart.',
          child: ChoiceRow<Ipv6Mode>(
            label: 'IPv6',
            value: draft.ipv6,
            hintText: 'Automatic',
            items: const [
              KwaaiDropdownItem(value: Ipv6Mode.auto, label: 'Automatic'),
              KwaaiDropdownItem(value: Ipv6Mode.on, label: 'Required'),
              KwaaiDropdownItem(value: Ipv6Mode.off, label: 'Off'),
            ],
            onChanged: notifier.setIpv6,
            onReset: draft.ipv6 == null ? null : () => notifier.setIpv6(null),
          ),
        ),
      ],
    );
  }
}

class _NetworkBindSection extends ConsumerStatefulWidget {
  const _NetworkBindSection({required this.draft});
  final ConfigSnapshot draft;

  @override
  ConsumerState<_NetworkBindSection> createState() =>
      _NetworkBindSectionState();
}

class _NetworkBindSectionState extends ConsumerState<_NetworkBindSection> {
  late final TextEditingController _portController = TextEditingController(
    text: widget.draft.port?.toString() ?? '',
  );
  late final TextEditingController _ipController = TextEditingController(
    text: widget.draft.publicIp ?? '',
  );
  late final TextEditingController _maxConnController = TextEditingController(
    text: widget.draft.maxConnections?.toString() ?? '',
  );

  /// Set while the max-connections box holds something we refuse to write,
  /// so the user sees why the value did not take.
  String? _maxConnError;

  @override
  void dispose() {
    _portController.dispose();
    _ipController.dispose();
    _maxConnController.dispose();
    super.dispose();
  }

  void _commitPort(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      ref.read(featuresDraftProvider.notifier).setPort(null);
      return;
    }
    final parsed = int.tryParse(trimmed);
    ref.read(featuresDraftProvider.notifier).setPort(parsed);
  }

  void _commitIp(String raw) {
    final ip = raw.trim();
    ref
        .read(featuresDraftProvider.notifier)
        .setPublicIp(ip.isEmpty ? null : ip);
  }

  /// Empty clears the key so the daemon's default (100) applies. Under 8 is
  /// refused as `kwaainet config set` refuses it: below the bootstraps plus a
  /// relay reservation the node cannot stay reachable.
  void _commitMaxConn(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() => _maxConnError = null);
      ref.read(featuresDraftProvider.notifier).setMaxConnections(null);
      return;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 8) {
      setState(() => _maxConnError = 'Must be a whole number, 8 or more.');
      return;
    }
    setState(() => _maxConnError = null);
    ref.read(featuresDraftProvider.notifier).setMaxConnections(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Network'),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Public IP on the left, Port on the right — IP first matches
            // how users typically read network identity (address, then
            // service port).
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Public IP', style: labelStyle),
                const SizedBox(height: 4),
                SizedBox(
                  width: 220,
                  child: KwaaiTextField(
                    controller: _ipController,
                    hintText: 'Automatic',
                    onChanged: _commitIp,
                    onSubmitted: _commitIp,
                    onEditingComplete: () => _commitIp(_ipController.text),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Port', style: labelStyle),
                const SizedBox(height: 4),
                SizedBox(
                  width: 110,
                  child: KwaaiTextField(
                    controller: _portController,
                    hintText: '$defaultPort',
                    onChanged: _commitPort,
                    onSubmitted: _commitPort,
                    onEditingComplete: () => _commitPort(_portController.text),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Max connections', style: labelStyle),
                const SizedBox(height: 4),
                SizedBox(
                  width: 110,
                  child: KwaaiTextField(
                    controller: _maxConnController,
                    hintText: '$defaultMaxConnections',
                    onChanged: _commitMaxConn,
                    onSubmitted: _commitMaxConn,
                    onEditingComplete: () =>
                        _commitMaxConn(_maxConnController.text),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (_maxConnError != null) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              _maxConnError!,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ],
    );
  }
}

class _InitialPeersSection extends ConsumerStatefulWidget {
  const _InitialPeersSection({required this.draft});
  final ConfigSnapshot draft;

  @override
  ConsumerState<_InitialPeersSection> createState() =>
      _InitialPeersSectionState();
}

class _InitialPeersSectionState extends ConsumerState<_InitialPeersSection> {
  late final List<TextEditingController> _controllers = [
    for (final p in widget.draft.initialPeers ?? const <String>[])
      TextEditingController(text: p),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _commit() {
    final list = _controllers
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    ref
        .read(featuresDraftProvider.notifier)
        .setInitialPeers(list.isEmpty ? null : list);
  }

  void _addRow() {
    setState(() => _controllers.add(TextEditingController()));
  }

  void _removeRow(int i) {
    setState(() {
      _controllers.removeAt(i).dispose();
    });
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Initial peers'),
        const SizedBox(height: 4),
        Text(
          'Multiaddrs used to bootstrap the DHT.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        if (_controllers.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Default: the KwaaiNet bootstrap peers.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.38),
              ),
            ),
          ),
        for (var i = 0; i < _controllers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: KwaaiTextField(
              controller: _controllers[i],
              hintText: '/dns/host/tcp/8000/p2p/Qm…',
              onChanged: (_) => _commit(),
              onSubmitted: (_) => _commit(),
              onEditingComplete: _commit,
              trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.remove_circle_outline, size: 18),
                onPressed: () => _removeRow(i),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: KwaaiButton(
            label: 'Add peer',
            icon: Icons.add,
            variant: KwaaiButtonVariant.secondary,
            onPressed: _addRow,
          ),
        ),
      ],
    );
  }
}

class _HealthMonitoringSection extends ConsumerStatefulWidget {
  const _HealthMonitoringSection({required this.draft});
  final ConfigSnapshot draft;

  @override
  ConsumerState<_HealthMonitoringSection> createState() =>
      _HealthMonitoringSectionState();
}

class _HealthMonitoringSectionState
    extends ConsumerState<_HealthMonitoringSection> {
  late final TextEditingController _endpointController = TextEditingController(
    text: widget.draft.healthEndpoint ?? '',
  );

  @override
  void dispose() {
    _endpointController.dispose();
    super.dispose();
  }

  void _commitEndpoint(String raw) {
    final url = raw.trim();
    ref
        .read(featuresDraftProvider.notifier)
        .setHealthEndpoint(url.isEmpty ? null : url);
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(featuresDraftProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Health monitoring'),
        const SizedBox(height: 4),
        _SwitchRow(
          label: 'Report status to the network map',
          value: widget.draft.healthEnabledEffective,
          isSet: widget.draft.healthEnabled != null,
          onChanged: notifier.setHealthEnabled,
          onReset: () => notifier.setHealthEnabled(null),
        ),
        const SizedBox(height: 12),
        Text(
          'Endpoint',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 360,
            child: KwaaiTextField(
              controller: _endpointController,
              enabled: widget.draft.healthEnabledEffective,
              hintText: defaultHealthEndpoint,
              onChanged: _commitEndpoint,
              onSubmitted: _commitEndpoint,
              onEditingComplete: () =>
                  _commitEndpoint(_endpointController.text),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sectional card used to group related feature controls. Uses the
/// theme's [KwaaiThemeExtension.elevatedSurface] so it reads as one step
/// above the content card it sits in.
/// Settings → Status "Updates" card. The whole update lifecycle lives here —
/// availability, progress, verification, failure — so downloads no longer
/// interrupt the main window. Update-ready is handled by the pinned bottom
/// bar, alongside the other things that need a restart.
class _UpdatesCard extends ConsumerWidget {
  const _UpdatesCard({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final accent = context.kwaai.accentPrimary;
    final installer = ref.read(updateStageProvider.notifier);
    final availability = ref.watch(updateAvailabilityProvider).valueOrNull;
    final pending = ref.watch(updateTrayProvider);
    final supported =
        ref.watch(updateInstallSupportedProvider).valueOrNull ?? false;

    // Null only before the first check resolves.
    final current = availability?.current;
    final spec = current == null
        ? null
        : updatePanelSpec(
            stage: ref.watch(updateStageProvider),
            currentVersion: current,
            pendingVersion: pending?.version,
            installSupported: supported,
            autoDownload: ref.watch(autoDownloadUpdatesProvider),
          );

    void run(UpdateBannerAction a) {
      switch (a) {
        case UpdateBannerAction.update:
          // No swappable install root — the release page is the way forward.
          if (supported && pending != null) {
            installer.start(pending);
          } else {
            ref.read(updateAvailabilityProvider.notifier).openReleasePage();
          }
        case UpdateBannerAction.cancel:
          installer.cancel();
        case UpdateBannerAction.retry:
          installer.retry();
        case UpdateBannerAction.openReleasePage:
          ref.read(updateAvailabilityProvider.notifier).openReleasePage();
        case UpdateBannerAction.restart:
        case UpdateBannerAction.later:
        case UpdateBannerAction.skip:
          break; // not offered by updatePanelSpec
      }
    }

    return _FeatureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KwaaiHeading('Updates'),
          const SizedBox(height: 4),
          _SwitchRow(
            label: 'Download updates automatically',
            value: ref.watch(autoDownloadUpdatesProvider),
            onChanged: (v) async {
              await settings.setAutoDownloadUpdates(v);
              ref.read(autoDownloadUpdatesProvider.notifier).state = v;
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  spec?.message ?? 'Checking for updates…',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: spec?.severity == KwaaiStatusSeverity.warning
                        ? context.kwaai.statusTransitioning
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final a in spec?.actions ?? const <UpdateBannerAction>[])
                TextButton(
                  onPressed: () => run(a),
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(_panelLabel(a)),
                ),
              if (spec?.dismissible ?? false)
                IconButton(
                  tooltip: 'Dismiss',
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: installer.dismiss,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(24, 24),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: scheme.onSurfaceVariant.withValues(
                      alpha: 0.6,
                    ),
                  ),
                ),
            ],
          ),
          if (spec != null &&
              (spec.progress != null || spec.indeterminate)) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: spec.progress, minHeight: 4),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              // The startup check is the only automatic one.
              onPressed: () => ref.invalidate(updateAvailabilityProvider),
              style: TextButton.styleFrom(
                foregroundColor: accent,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('Check for updates'),
            ),
          ),
        ],
      ),
    );
  }

  static String _panelLabel(UpdateBannerAction a) => switch (a) {
    UpdateBannerAction.update => 'Download',
    UpdateBannerAction.cancel => 'Cancel',
    UpdateBannerAction.retry => 'Retry',
    UpdateBannerAction.openReleasePage => 'Open release page',
    UpdateBannerAction.restart => 'Restart now',
    UpdateBannerAction.later => 'Later',
    UpdateBannerAction.skip => 'Skip',
  };
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.kwaai.elevatedSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: child,
    );
  }
}

/// "Sharding" section: enable toggle + model dropdown.
class _ShardingSection extends ConsumerWidget {
  const _ShardingSection({required this.draft, required this.onDisk});

  final ConfigSnapshot draft;

  /// What the file holds, to restore an auto-assigned start block.
  final ConfigSnapshot onDisk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(featuresDraftProvider.notifier);
    final on = draft.shardingEnabledEffective;
    final pinned = draft.startBlock != null && !draft.startBlockAuto;
    final autoAt = draft.startBlockAuto ? draft.startBlock : null;
    final rebalances = on && draft.autoRebalanceEffective && !pinned;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Sharding'),
        const SizedBox(height: 4),
        _SwitchRow(
          label: 'Serve transformer shards to the network',
          value: on,
          isSet: draft.shardingEnabled != null,
          onChanged: notifier.setShardingEnabled,
          onReset: () => notifier.setShardingEnabled(null),
        ),
        const SizedBox(height: 12),
        Text(
          'Model',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        // Align prevents the parent Column(stretch) from forcing the
        // picker to fill the section card; the picker's own children
        // (dropdown + optional Other field) self-size.
        Align(
          alignment: Alignment.centerLeft,
          child: _ModelPicker(
            current: draft.model ?? '',
            enabled: on,
            onChanged: notifier.setModel,
          ),
        ),
        const SizedBox(height: 12),
        _SettingRow(
          label: 'Blocks served',
          enabled: on,
          onReset: draft.blocks == null ? null : () => notifier.setBlocks(null),
          child: KwaaiDropdown<int>(
            value: draft.blocks,
            hintText: '$defaultBlocks',
            enabled: on,
            items: [
              for (final n in {...validBlockCounts, ?draft.blocks})
                KwaaiDropdownItem(value: n, label: '$n'),
            ],
            onChanged: notifier.setBlocks,
          ),
        ),
        const SizedBox(height: 8),
        _NumberSetting(
          label: 'First block',
          initial: pinned ? draft.startBlock : null,
          hint: autoAt != null ? 'Auto ($autoAt)' : 'Automatic',
          min: 0,
          max: 1023,
          enabled: on,
          onChanged: (v) => v == null
              ? notifier.clearStartBlock(onDisk)
              : notifier.setStartBlock(v),
          help:
              'Empty lets the node pick a gap in the model to fill. A number '
              'pins the range it serves, and the rebalancer never moves a '
              'pinned range.',
        ),
        const SizedBox(height: 8),
        _SettingRow(
          label: 'Engine',
          enabled: on,
          onReset: draft.shardBackend == null
              ? null
              : () => notifier.setShardBackend(null),
          child: KwaaiDropdown<ShardBackend>(
            value: draft.shardBackend,
            hintText: 'Automatic',
            enabled: on,
            items: const [
              KwaaiDropdownItem(value: ShardBackend.auto, label: 'Automatic'),
              KwaaiDropdownItem(value: ShardBackend.candle, label: 'Candle'),
              KwaaiDropdownItem(value: ShardBackend.mlx, label: 'MLX'),
            ],
            onChanged: notifier.setShardBackend,
          ),
        ),
        _Help(
          'Automatic serves blocks with Candle, except on macOS, where the '
          'node serves whole models through Ollama instead. MLX serves blocks '
          'on Apple Silicon and needs an MLX build of kwaainet.',
        ),
        _SwitchRow(
          label: 'Use the GPU when one is available',
          value: draft.useGpuEffective,
          isSet: draft.useGpu != null,
          enabled: on,
          onChanged: notifier.setUseGpu,
          onReset: () => notifier.setUseGpu(null),
        ),
        _SwitchRow(
          label: 'Move my blocks to fill gaps in coverage',
          value: draft.autoRebalanceEffective,
          isSet: draft.autoRebalance != null,
          enabled: on && !pinned,
          onChanged: notifier.setAutoRebalance,
          onReset: () => notifier.setAutoRebalance(null),
        ),
        const _Help('Does not apply to a pinned first block.'),
        _NumberSetting(
          label: 'Check coverage every (seconds)',
          initial: draft.rebalanceIntervalSecs,
          hint: '$defaultRebalanceIntervalSecs',
          min: 30,
          max: 86400,
          enabled: rebalances,
          onChanged: notifier.setRebalanceIntervalSecs,
          help: 'How often this node looks for a gap to move to.',
        ),
        _NumberSetting(
          label: 'Other nodes that must cover my blocks before I move',
          initial: draft.rebalanceMinRedundancy,
          hint: '$defaultRebalanceMinRedundancy',
          min: 1,
          max: 32,
          enabled: rebalances,
          onChanged: notifier.setRebalanceMinRedundancy,
          help: 'So that moving does not open a gap here.',
        ),
        _SwitchRow(
          label: 'Pass other nodes\' forward-chain steps onward',
          value: draft.forwardChainServeEffective,
          isSet: draft.forwardChainServe != null,
          enabled: on,
          onChanged: notifier.setForwardChainServe,
          onReset: () => notifier.setForwardChainServe(null),
        ),
        _Help(
          'Off, a run that reaches this node as part of a chain falls back to '
          'returning each step to its originator.',
        ),
      ],
    );
  }
}

/// "Storage" section: enable toggle + capacity_gb field.
class _StorageSection extends ConsumerWidget {
  const _StorageSection({required this.draft});

  final ConfigSnapshot draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(featuresDraftProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Storage'),
        const SizedBox(height: 4),
        _SwitchRow(
          label: 'Offer vector storage to the network',
          value: draft.storageEnabledEffective,
          isSet: draft.storageEnabled != null,
          onChanged: notifier.setStorageEnabled,
          onReset: () => notifier.setStorageEnabled(null),
        ),
        const SizedBox(height: 12),
        Text(
          'Capacity (GB)',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        // Align prevents the parent Column's stretch from forcing the
        // field to fill the section width — without it the ConstrainedBox
        // gets tight horizontal constraints and the maxWidth is ignored.
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 110,
            child: _CapacityField(
              initial: draft.storageCapacityGb,
              enabled: draft.storageEnabledEffective,
              onChanged: notifier.setStorageCapacityGb,
            ),
          ),
        ),
        if (draft.storageDataDir != null) ...[
          const SizedBox(height: 12),
          _DataDirField(
            initial: draft.storageDataDir!,
            enabled: draft.storageEnabledEffective,
            onChanged: notifier.setStorageDataDir,
          ),
        ],
        const SizedBox(height: 12),
        _SwitchRow(
          label: 'Advertise my VPK service on the network',
          value: draft.vpkEnabledEffective,
          isSet: draft.vpkEnabled != null,
          onChanged: notifier.setVpkEnabled,
          onReset: () => notifier.setVpkEnabled(null),
        ),
        _SettingRow(
          label: 'VPK role',
          onReset: draft.vpkMode == null
              ? null
              : () => notifier.setVpkMode(null),
          child: KwaaiDropdown<VpkMode>(
            value: draft.vpkMode,
            hintText: 'None',
            items: const [
              KwaaiDropdownItem(value: VpkMode.eve, label: 'Eve'),
              KwaaiDropdownItem(value: VpkMode.bob, label: 'Bob'),
              KwaaiDropdownItem(value: VpkMode.both, label: 'Both'),
            ],
            onChanged: notifier.setVpkMode,
          ),
        ),
        _Help(
          'An Eve stores vectors for other nodes; a Bob only queries them. '
          'The node advertises its role only while its VPK service answers.',
        ),
      ],
    );
  }
}

/// Dropdown of curated HF models with an "Other…" escape hatch that
/// reveals a [KwaaiTextField] for arbitrary IDs.
class _ModelPicker extends StatefulWidget {
  const _ModelPicker({
    required this.current,
    required this.enabled,
    required this.onChanged,
  });

  final String current;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_ModelPicker> createState() => _ModelPickerState();
}

class _ModelPickerState extends State<_ModelPicker> {
  late final TextEditingController _otherController = TextEditingController(
    text: _isKnown(widget.current) ? '' : widget.current,
  );
  late bool _isOther = !_isKnown(widget.current) && widget.current.isNotEmpty;

  static bool _isKnown(String v) => _knownModels.contains(v);

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  String? get _dropdownValue {
    if (_isOther) return _otherModelSentinel;
    if (_knownModels.contains(widget.current)) return widget.current;
    return null;
  }

  void _onDropdownChanged(String? v) {
    if (v == null) return;
    if (v == _otherModelSentinel) {
      setState(() => _isOther = true);
      // Don't push a value yet — wait for the user to type in the field.
      return;
    }
    setState(() => _isOther = false);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final dropdown = KwaaiDropdown<String>(
      value: _dropdownValue,
      enabled: widget.enabled,
      hintText: defaultModel,
      items: [
        for (final m in _knownModels) KwaaiDropdownItem(value: m, label: m),
        const KwaaiDropdownItem(value: _otherModelSentinel, label: 'Other…'),
      ],
      onChanged: _onDropdownChanged,
    );

    if (!_isOther) return dropdown;

    // When "Other…" is selected, render the free-form input to the right
    // of the dropdown rather than below it.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        dropdown,
        const SizedBox(width: 8),
        SizedBox(
          width: 220,
          child: KwaaiTextField(
            controller: _otherController,
            enabled: widget.enabled,
            hintText: 'e.g. some-org/some-model',
            onChanged: widget.onChanged,
            onSubmitted: widget.onChanged,
            onEditingComplete: () => widget.onChanged(_otherController.text),
          ),
        ),
      ],
    );
  }
}

class _CapacityField extends StatefulWidget {
  const _CapacityField({
    required this.initial,
    required this.enabled,
    required this.onChanged,
  });
  final double? initial;
  final bool enabled;
  final ValueChanged<double?> onChanged;

  @override
  State<_CapacityField> createState() => _CapacityFieldState();
}

class _CapacityFieldState extends State<_CapacityField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );

  void _commit(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      widget.onChanged(null);
      return;
    }
    final parsed = double.tryParse(trimmed);
    widget.onChanged(parsed);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KwaaiTextField(
      controller: _controller,
      enabled: widget.enabled,
      hintText: defaultStorageCapacityGb.toStringAsFixed(0),
      onChanged: _commit,
      onSubmitted: _commit,
      onEditingComplete: () => _commit(_controller.text),
    );
  }
}

/// Which pinned status bar the Settings shell shows. Declaration order is
/// priority: a daemon error or unsaved work outranks an update, which can
/// wait. Restart-needed is deliberately not in this chain — it renders as
/// its own bar above whichever of these shows, never gated on service state.
enum SettingsBottomBar { error, updateReady, apply, none }

/// The bottom bar's priority chain, as a pure decision so the ordering can be
/// tested without standing up the whole Settings page.
SettingsBottomBar settingsBottomBar({
  required bool hasError,
  required bool updateReady,
  required bool dirty,
}) {
  if (hasError) return SettingsBottomBar.error;
  if (updateReady) return SettingsBottomBar.updateReady;
  if (dirty) return SettingsBottomBar.apply;
  return SettingsBottomBar.none;
}

/// Bottom bars of the Settings card, pinned in the same spot regardless of
/// which Settings tab is showing: the restart-needed prompt (rendered
/// whenever it is marked), stacked above the one-slot priority bar.
class _RestartNeededBar extends ConsumerWidget {
  const _RestartNeededBar({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Bottom radii match the settings content card (bottom-left small
    // because the nav card sits to the left, bottom-right outer because
    // it touches the window). Top corners stay sharp — the bar meets
    // the card content above it with a flat top edge + divider line.
    final bottomRadius = BorderRadius.only(
      bottomLeft: const Radius.circular(kShellInnerRadius),
      bottomRight: const Radius.circular(kShellOuterRadius),
    );

    // Compose the status bar by priority. Apply (the active tab has
    // unsaved edits) is the most common case, so it sits at the bottom
    // even when no error/update message is present. When there *is* a
    // status, Apply moves into the bar's trailing action slot.
    final err = ref.watch(daemonErrorProvider);
    final needsRestart = ref.watch(restartNeededProvider);
    final transition = ref.watch(daemonTransitionProvider);
    final busy = transition != DaemonTransition.none;

    // Dirty is the whole draft vs disk, not just the active tab's fields:
    // Apply must follow the user across tabs, or an unsaved toggle is
    // silently abandoned the moment they navigate away. (A per-tab check
    // also kept a hardcoded tab index that drifted when tabs were
    // inserted, leaving Network unappliable.)
    final snapshot = ref.watch(featuresProvider).valueOrNull;
    final draft = ref.watch(featuresDraftProvider);
    final dirty =
        snapshot != null &&
        draft != null &&
        ref.read(featuresDraftProvider.notifier).isDirty(snapshot);

    final applyAction = dirty
        ? KwaaiButton(label: 'Apply', onPressed: () => _applyDraft(ref))
        : null;

    // An update can wait; an error or unsaved work cannot.
    final staged = ref.watch(updateStageProvider);
    final bottom = settingsBottomBar(
      hasError: err != null,
      updateReady: staged is UpdateReady,
      dirty: dirty,
    );
    // When the only status is Apply and the restart bar is up, fold Apply
    // into the restart bar's action slot instead of stacking a duplicate bar.
    final foldApply = needsRestart && bottom == SettingsBottomBar.apply;
    final Widget? statusBar = switch (bottom) {
      SettingsBottomBar.error => KwaaiStatusBar(
        severity: KwaaiStatusSeverity.error,
        message: err!,
        action: applyAction,
        onDismiss: () => ref.read(daemonErrorProvider.notifier).clear(),
        bottomRadius: bottomRadius,
      ),
      SettingsBottomBar.updateReady => KwaaiStatusBar(
        severity: KwaaiStatusSeverity.info,
        message:
            'KwaaiNet ${(staged as UpdateReady).version} is ready to '
            'install.',
        action:
            applyAction ??
            KwaaiButton(
              label: 'Restart now',
              onPressed: () =>
                  ref.read(updateStageProvider.notifier).installAndRestart(),
            ),
        bottomRadius: bottomRadius,
      ),
      // No status — render a neutral bar so Apply stays pinned at the
      // bottom of the settings shell whatever tab the user is on.
      SettingsBottomBar.apply =>
        foldApply
            ? null
            : _BareApplyBar(
                onApply: () => _applyDraft(ref),
                bottomRadius: bottomRadius,
              ),
      SettingsBottomBar.none => null,
    };

    // Marked → rendered, with no service-state gate (one kept silently
    // eating the prompt). An externally managed daemon isn't ours to
    // restart, so there the text stands alone and dismiss replaces the
    // clear a GUI-driven restart would do.
    final restartBar = needsRestart
        ? KwaaiStatusBar(
            severity: KwaaiStatusSeverity.info,
            message: 'Restart the service to apply your changes.',
            action: foldApply
                ? applyAction
                : (settings.mode == DaemonMode.external
                      ? null
                      : KwaaiButton(
                          label: 'Restart service',
                          onPressed: busy ? null : () => _restart(ref),
                        )),
            onDismiss: () => ref.read(restartNeededProvider.notifier).clear(),
            bottomRadius: statusBar == null ? bottomRadius : null,
          )
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [?restartBar, ?statusBar],
    );
  }

  /// Stop the daemon, then start it. The transition provider clears its
  /// state when the watcher confirms each step, so the chat-area overlay
  /// and tray menu reflect Stopping… → Starting… → Running automatically.
  Future<void> _restart(WidgetRef ref) async {
    final transition = ref.read(daemonTransitionProvider.notifier);
    // If currently running, stop first. If already stopped, skip ahead.
    final status = ref.read(daemonStatusProvider).valueOrNull;
    if (status?.running ?? false) {
      await transition.stop();
      // Wait for the stopping transition to clear before kicking start.
      while (ref.read(daemonTransitionProvider) == DaemonTransition.stopping) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    // start() clears the restart-needed prompt itself.
    await transition.start();
  }
}

/// Pinned-bottom bar that only renders an Apply button, used when the
/// active draft is dirty but there's no status message to share the bar
/// with. Matches [KwaaiStatusBar]'s height/divider/corner shape so the
/// page's bottom edge looks consistent whichever variant is showing.
class _BareApplyBar extends StatelessWidget {
  const _BareApplyBar({required this.onApply, required this.bottomRadius});

  final VoidCallback onApply;
  final BorderRadius bottomRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: context.kwaai.elevatedSurface,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
        borderRadius: bottomRadius,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: KwaaiButton(label: 'Apply', onPressed: onApply),
      ),
    );
  }
}

/// Experimental tab — feature gates for functionality that ships in the
/// app but is still settling: RAG.
class _ExperimentalTab extends ConsumerWidget {
  const _ExperimentalTab({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ragOn = ref.watch(ragEnabledProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('RAG'),
                const SizedBox(height: 4),
                _SwitchRow(
                  label: 'Enable RAG tab on main window',
                  value: ragOn,
                  onChanged: (v) async {
                    await settings.setRagEnabled(v);
                    ref.read(ragEnabledProvider.notifier).state = v;
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Retrieval-augmented generation: create knowledge '
                  'bases, ingest documents, and ground chat answers in '
                  'retrieved passages. Experimental — the storage format '
                  'and daemon API may still change between releases.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Developer tab — gates the optional "Local chat" tab on the main
/// window. When enabled, the main page grows a tab bar; the second
/// tab drives `kwaainet generate` directly (single-node local
/// inference, bypasses the shard mesh).
class _DeveloperTab extends ConsumerWidget {
  const _DeveloperTab({required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(localChatEnabledProvider);
    final panelEnabled = ref.watch(inferencePanelEnabledProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('Local chat'),
                const SizedBox(height: 4),
                _SwitchRow(
                  label: 'Enable local chat tab on main window',
                  value: enabled,
                  onChanged: (v) async {
                    await settings.setLocalChatEnabled(v);
                    ref.read(localChatEnabledProvider.notifier).state = v;
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Adds a second tab driven by `kwaainet generate` — '
                  'single-node local inference using the daemon\'s '
                  'in-process model, bypassing the shard mesh. Useful '
                  'for verifying the local InferenceEngine without '
                  'depending on peer availability.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('Inference events'),
                const SizedBox(height: 4),
                _SwitchRow(
                  label: 'Show inference panel during chat',
                  value: panelEnabled,
                  onChanged: (v) async {
                    await settings.setInferencePanelEnabled(v);
                    ref.read(inferencePanelEnabledProvider.notifier).state = v;
                    // Turning it on shows it, even if last hidden from the
                    // title bar.
                    if (v) {
                      await settings.setInferencePanelOpen(true);
                      ref.read(inferencePanelOpenProvider.notifier).state =
                          true;
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Opens a panel beside the chat showing how a distributed '
                  'answer is being produced: which peers were discovered, '
                  'the route through the model\'s blocks, and each hop as '
                  'its activations pass through — including retries when a '
                  'peer fails. Only affects the distributed Chat tab, and '
                  'asks the daemon for the extra detail only while the '
                  'panel is open.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AppearanceTab extends StatelessWidget {
  const _AppearanceTab();

  @override
  Widget build(BuildContext context) {
    final theme = ThemeScope.of(context);
    final state = theme.state;
    final brightness = MediaQuery.platformBrightnessOf(context);
    final activeBrightness = state.effectiveBrightness(brightness);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const KwaaiHeading('Mode'),
          const SizedBox(height: 8),
          _ModePicker(current: state.mode, onChanged: theme.setMode),
          const SizedBox(height: 24),
          const KwaaiHeading('Light theme'),
          const SizedBox(height: 8),
          _VariantPicker(
            brightness: Brightness.light,
            current: state.lightVariant,
            isActive: activeBrightness == Brightness.light,
            onChanged: theme.setLightVariant,
          ),
          const SizedBox(height: 24),
          const KwaaiHeading('Dark theme'),
          const SizedBox(height: 8),
          _VariantPicker(
            brightness: Brightness.dark,
            current: state.darkVariant,
            isActive: activeBrightness == Brightness.dark,
            onChanged: theme.setDarkVariant,
          ),
        ],
      ),
    );
  }
}

class _ModePicker extends StatelessWidget {
  const _ModePicker({required this.current, required this.onChanged});
  final AppThemeMode current;
  final ValueChanged<AppThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final accent = context.kwaai.accentPrimary;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final focused = WindowFocusScope.of(context);
    // Selected fill desaturates to gray when the window is unfocused.
    final selectedFill = focused ? accent : kSelectedUnfocusedFill;
    final selectedFg = focused ? Colors.white : onSurface;
    // Unselected segments mirror a disabled FilledButton (onSurface @ 12%
    // fill) — but with lighter, still-legible text rather than the 38% a
    // real disabled button uses. Theme-aware: flips for light/dark.
    final unselectedFill = onSurface.withValues(alpha: 0.12);
    final unselectedFg = onSurface.withValues(alpha: 0.6);

    return SegmentedButton<AppThemeMode>(
      style: ButtonStyle(
        // Selected segment fills with the theme accent; unselected uses the
        // disabled-button fill. No border on any segment.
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
      ),
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: AppThemeMode.auto,
          label: Text('Auto'),
          icon: Icon(Icons.brightness_auto),
        ),
        ButtonSegment(
          value: AppThemeMode.light,
          label: Text('Light'),
          icon: Icon(Icons.light_mode),
        ),
        ButtonSegment(
          value: AppThemeMode.dark,
          label: Text('Dark'),
          icon: Icon(Icons.dark_mode),
        ),
      ],
      selected: {current},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

class _VariantPicker extends StatelessWidget {
  const _VariantPicker({
    required this.brightness,
    required this.current,
    required this.isActive,
    required this.onChanged,
  });
  final Brightness brightness;
  final ThemeVariantKey current;
  final bool isActive;
  final ValueChanged<ThemeVariantKey> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: ThemeVariantKey.values
              .map(
                (v) => _ThemeVariantDot(
                  color: v.swatch(brightness),
                  label: v.displayName,
                  isSelected: v == current,
                  onTap: () => onChanged(v),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        Text(
          isActive
              ? '${current.displayName} — ${current.description} (active)'
              : '${current.displayName} — ${current.description}',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ThemeVariantDot extends StatelessWidget {
  const _ThemeVariantDot({
    required this.color,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final selectedColor = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected
                  ? selectedColor
                  : outline.withValues(alpha: 0.3),
              width: isSelected ? 2.5 : 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// About — logo, version, and a link to the project website. Read-only
/// page, no draft / Apply plumbing.
class _AboutTab extends StatelessWidget {
  const _AboutTab();

  static const _siteUrl = 'https://kwaai.org';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final accent = context.kwaai.accentPrimary;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 24),
            Image.asset('assets/kwaaiai.png', height: 240),
            const SizedBox(height: 16),
            Text(
              'KwaaiNet',
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) {
                final String text;
                if (snap.hasError) {
                  text = 'Version unavailable (${snap.error})';
                } else if (snap.hasData) {
                  final v = snap.data!;
                  text = v.buildNumber.isNotEmpty
                      ? 'Version ${v.version} (${v.buildNumber})'
                      : 'Version ${v.version}';
                } else {
                  text = 'Version …';
                }
                return Text(
                  text,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            InkWell(
              onTap: () => launchUrl(
                Uri.parse(_siteUrl),
                mode: LaunchMode.externalApplication,
              ),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  _siteUrl,
                  style: textTheme.bodyMedium?.copyWith(
                    color: accent,
                    decoration: TextDecoration.underline,
                    decorationColor: accent,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

/// A label with its control on the right, muted when [enabled] is false.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.child,
    this.enabled = true,
    this.onReset,
  });

  final String label;
  final Widget child;
  final bool enabled;

  /// Clears a set config key; null while it is unset.
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _RowBox(
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: enabled
                    ? cs.onSurface
                    : cs.onSurface.withValues(alpha: 0.38),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _ResetSlot(onReset: enabled ? onReset : null),
          child,
        ],
      ),
    );
  }
}

/// Small explanatory text under a setting. When it changes with the setting,
/// [others] lists what else it may say, and it keeps room for the longest.
class _Help extends StatelessWidget {
  const _Help(this.text, {this.others = const [], this.isError = false});

  final String text;
  final Iterable<String> others;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: Stack(
        children: [
          for (final other in others)
            Visibility.maintain(
              visible: false,
              child: Text(other, style: theme.textTheme.bodySmall),
            ),
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isError
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// A labelled whole-number field. Empty means the default shown as [hint];
/// anything out of range shows an error in place of [help] and is not
/// passed on.
class _NumberSetting extends StatefulWidget {
  const _NumberSetting({
    super.key,
    required this.label,
    required this.initial,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.help,
    this.hint,
    this.enabled = true,
  });

  final String label;
  final int? initial;
  final int min;
  final int max;
  final ValueChanged<int?> onChanged;
  final String? hint;
  final bool enabled;

  final String help;

  @override
  State<_NumberSetting> createState() => _NumberSettingState();
}

class _NumberSettingState extends State<_NumberSetting> {
  late final _controller = TextEditingController(
    text: widget.initial?.toString() ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _commit(String raw) {
    final parsed = parseBoundedInt(raw, min: widget.min, max: widget.max);
    setState(() => _error = parsed.error);
    if (parsed.error == null) widget.onChanged(parsed.value);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingRow(
          label: widget.label,
          enabled: widget.enabled,
          child: SizedBox(
            width: 110,
            child: KwaaiTextField(
              controller: _controller,
              hintText: widget.hint,
              enabled: widget.enabled,
              onChanged: _commit,
              onSubmitted: _commit,
            ),
          ),
        ),
        _Help(
          _error ?? widget.help,
          // Any bad value gives the longest error there is.
          others: [
            widget.help,
            parseBoundedInt('x', min: widget.min, max: widget.max).error!,
          ],
          isError: _error != null,
        ),
      ],
    );
  }
}

/// `storage.data_dir`, shown only once storage has been initialised.
class _DataDirField extends StatefulWidget {
  const _DataDirField({
    required this.initial,
    required this.enabled,
    required this.onChanged,
  });

  final String initial;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_DataDirField> createState() => _DataDirFieldState();
}

class _DataDirFieldState extends State<_DataDirField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Data directory',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        KwaaiTextField(
          controller: _controller,
          enabled: widget.enabled,
          // An empty path is never written; the store keeps its directory.
          onChanged: (v) {
            if (v.trim().isNotEmpty) widget.onChanged(v.trim());
          },
        ),
        const _Help(
          'Stored vectors are not moved: a new directory starts empty.',
        ),
      ],
    );
  }
}

/// `public_name`: how peers and the network map refer to this node.
class _IdentitySection extends ConsumerStatefulWidget {
  const _IdentitySection({required this.draft});

  final ConfigSnapshot draft;

  @override
  ConsumerState<_IdentitySection> createState() => _IdentitySectionState();
}

class _IdentitySectionState extends ConsumerState<_IdentitySection> {
  late final _controller = TextEditingController(
    text: widget.draft.publicName ?? '',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(featuresDraftProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const KwaaiHeading('Identity'),
        const SizedBox(height: 4),
        _SettingRow(
          label: 'Public name',
          child: SizedBox(
            width: 220,
            child: KwaaiTextField(
              controller: _controller,
              hintText: 'None',
              onChanged: (v) =>
                  notifier.setPublicName(v.trim().isEmpty ? null : v.trim()),
            ),
          ),
        ),
        const _Help(
          'Shown to other peers and on the network map. Leave it empty to '
          'stay unnamed.',
        ),
      ],
    );
  }
}

/// How this app's Chat asks for answers. Nothing here needs a restart: the
/// node reads its config keys on every run, and the rest is sent with each
/// message.
class ChatSettingsTab extends ConsumerStatefulWidget {
  const ChatSettingsTab({super.key, required this.settings});

  final Settings settings;

  @override
  ConsumerState<ChatSettingsTab> createState() => _ChatSettingsTabState();
}

class _ChatSettingsTabState extends ConsumerState<ChatSettingsTab> {
  late final _systemPrompt = TextEditingController(
    text: ref.read(systemPromptProvider),
  );

  /// The Chat config as last edited here; null until the file has loaded.
  ChatConfig? _chat;
  Timer? _saveTimer;

  /// Held for [_flush], which can finish after this tab is gone (a save
  /// started from [dispose]), when `ref` can no longer be used.
  late ProviderContainer _container;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container = ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    // Leaving the tab mid-pause must not drop the edit.
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      unawaited(_flush());
    }
    _systemPrompt.dispose();
    super.dispose();
  }

  /// Save [chat] after a short pause, so typing "512" writes the file once.
  void _save(ChatConfig chat) {
    setState(() => _chat = chat);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), _flush);
  }

  Future<void> _flush() async {
    final chat = _chat;
    if (chat == null) return;
    final container = _container;
    try {
      await ConfigFile.saveChat(chat);
      // Others show these keys too (the chat's max tokens label).
      container.invalidate(chatConfigProvider);
    } catch (e) {
      container
          .read(daemonErrorProvider.notifier)
          .set('Could not save config: $e');
    }
  }

  /// Bumped when the file changes under this tab, to rebuild fields that
  /// copy their value once.
  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    // A raw edit elsewhere refreshes the provider; drop the cached copy, or
    // the next save here writes its stale keys back over that edit.
    ref.listen(chatConfigProvider, (_, next) {
      if (next is! AsyncData<ChatConfig>) return;
      // An unsaved edit wins when it saves; otherwise disk is the truth.
      if (_saveTimer?.isActive ?? false) return;
      setState(() {
        // Rebuild the copy-once field only for a new value, or it loses focus.
        if (next.value.maxTokens != _chat?.maxTokens) _generation++;
        _chat = next.value;
      });
    });
    final loaded = ref.watch(chatConfigProvider);
    return loaded.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Failed to load config: $e'),
      ),
      data: (onDisk) {
        final chat = _chat ??= onDisk;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FeatureCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const KwaaiHeading('Answers'),
                    const SizedBox(height: 4),
                    _NumberSetting(
                      key: ValueKey(_generation),
                      label: 'Max response tokens',
                      initial: chat.maxTokens,
                      hint: '$defaultMaxTokens',
                      min: 1,
                      max: maxTokensCeiling,
                      onChanged: (v) => _save(
                        ChatConfig(
                          maxTokens: v,
                          forwardChainOriginate: chat.forwardChainOriginate,
                        ),
                      ),
                      help:
                          'The longest an answer may run. Empty uses the '
                          'node\'s default.',
                    ),
                    _NumberSetting(
                      label: 'Earlier exchanges sent as context',
                      initial: widget.settings.contextExchangesSet,
                      hint: '$defaultContextExchanges',
                      min: 0,
                      max: maxContextExchanges,
                      onChanged: (v) async {
                        await widget.settings.setContextExchanges(v);
                        ref.read(contextExchangesProvider.notifier).state =
                            v ?? defaultContextExchanges;
                      },
                      help:
                          'Question-and-answer pairs resent with each message '
                          'so the model can follow the conversation. 0 sends '
                          'each message on its own.',
                    ),
                    Text(
                      'System prompt',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    KwaaiTextField(
                      controller: _systemPrompt,
                      hintText: 'None',
                      maxLines: 4,
                      onChanged: (v) async {
                        await widget.settings.setSystemPrompt(v);
                        ref.read(systemPromptProvider.notifier).state = v;
                      },
                    ),
                    const _Help(
                      'Instructions sent ahead of every conversation.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _FeatureCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const KwaaiHeading('Routing'),
                    const SizedBox(height: 4),
                    _SwitchRow(
                      label: 'Send my messages along a forward chain',
                      value: chat.forwardChainOriginate ?? false,
                      isSet: chat.forwardChainOriginate != null,
                      onChanged: (v) => _save(
                        ChatConfig(
                          maxTokens: chat.maxTokens,
                          forwardChainOriginate: v,
                        ),
                      ),
                      onReset: () =>
                          _save(ChatConfig(maxTokens: chat.maxTokens)),
                    ),
                    const _Help(
                      'Each step passes from peer to peer and only the last '
                      'returns here, instead of every peer answering this '
                      'node. A chain a peer refuses falls back to that.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const _Help(
                'Saved as you change them and used from the next message — '
                'no restart needed.',
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Audio tab: reading replies aloud, and dictating messages.
class AudioSettingsTab extends ConsumerWidget {
  const AudioSettingsTab({super.key, required this.settings});

  final Settings settings;

  static const _rearmLabels = {
    MicRearm.never: 'Stays off',
    MicRearm.afterReply: 'Back on after the reply',
    MicRearm.always: 'Always on (conversation)',
  };

  static final _rearmHelp = {
    MicRearm.never: 'Press the microphone for each message.',
    MicRearm.afterReply:
        'Listens again once the reply has finished, including reading it '
        'aloud.',
    MicRearm.always:
        'Press the microphone once and talk. Each message is sent when you '
        'pause, and speaking interrupts the reply. Say “stop” to silence it. '
        'Say “goodbye”, click the microphone or press Esc to end.'
        '${micCancelsEcho ? '' : ' Use headphones: through speakers, the '
                  'reply would interrupt itself.'}',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    /// Saves a preference and updates the provider mirroring it.
    Future<void> Function(T?) saver<T>(
      Future<void> Function(T?) save,
      StateProvider<T?> mirror,
    ) => (v) async {
      await save(v);
      ref.read(mirror.notifier).state = v;
    };

    final setTts = saver(settings.setVoiceTtsEnabled, voiceTtsEnabledProvider);
    final setStt = saver(settings.setVoiceSttEnabled, voiceSttEnabledProvider);
    final setAutoSend = saver(settings.setVoiceAutoSend, voiceAutoSendProvider);
    final setRearm = saver(settings.setVoiceMicRearm, voiceMicRearmProvider);

    final setPreload = saver(settings.setVoicePreload, voicePreloadProvider);

    final ttsOn = ref.watch(voiceTtsOnProvider);
    final sttOn = ref.watch(voiceSttOnProvider);
    final preload = ref.watch(voicePreloadProvider);
    final autoSend = ref.watch(voiceAutoSendProvider);
    final rearm = ref.watch(voiceMicRearmProvider);
    final conversation = rearm == MicRearm.always;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('Text-to-Speech'),
                const SizedBox(height: 4),
                _SwitchRow(
                  label: 'Enable Text-to-Speech',
                  value: ttsOn,
                  isSet: ref.watch(voiceTtsEnabledProvider) != null,
                  onChanged: setTts,
                  onReset: () => setTts(null),
                ),
                const _Help('Shows the speaker buttons in Chat.'),
                _TtsVoiceRow(enabled: ttsOn),
                const _Help(
                  'Each voice reads in its own language. A new voice '
                  'downloads the first time it reads.',
                ),
                _SwitchRow(
                  label: 'Load the voice as soon as a message is sent',
                  value: preload ?? true,
                  isSet: preload != null,
                  enabled: ttsOn,
                  onChanged: setPreload,
                  onReset: () => setPreload(null),
                ),
                const _Help(
                  'While replies are read aloud, the voice loads as the model '
                  'starts thinking. Off, it loads once the reply begins.',
                ),
                _QuickStartRow(enabled: ttsOn),
                const _Help(
                  'Speaks the first few words of a reply without waiting for '
                  'a whole sentence. The opening may sound slightly less '
                  'natural.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('Speech-to-Text'),
                const SizedBox(height: 4),
                _SwitchRow(
                  label: 'Enable Speech-to-Text',
                  value: sttOn,
                  isSet: ref.watch(voiceSttEnabledProvider) != null,
                  onChanged: setStt,
                  onReset: () => setStt(null),
                ),
                const _Help('Shows the microphone button in Chat.'),
                _SettingRow(
                  label: 'Microphone after sending',
                  enabled: sttOn,
                  onReset: rearm == null ? null : () => setRearm(null),
                  child: KwaaiDropdown<MicRearm>(
                    value: rearm,
                    hintText: _rearmLabels[MicRearm.never],
                    enabled: sttOn,
                    items: [
                      for (final m in MicRearm.values)
                        KwaaiDropdownItem(value: m, label: _rearmLabels[m]!),
                    ],
                    onChanged: (v) {
                      if (v != null) setRearm(v);
                    },
                  ),
                ),
                _Help(
                  _rearmHelp[rearm ?? MicRearm.never]!,
                  others: _rearmHelp.values,
                ),
                _NumberSetting(
                  label: 'End the conversation after silence (seconds)',
                  initial: settings.voiceMicTimeout,
                  hint: '$defaultMicTimeoutSecs',
                  min: 0,
                  max: 3600,
                  enabled: sttOn && conversation,
                  onChanged: saver(
                    settings.setVoiceMicTimeout,
                    voiceMicTimeoutProvider,
                  ),
                  help:
                      'For an always-on microphone. Replies do not count as '
                      'silence. 0 never ends it.',
                ),
                _SwitchRow(
                  label: 'Send dictated messages when you stop speaking',
                  // A conversation has no other way to send.
                  value: conversation || (autoSend ?? false),
                  isSet: conversation || autoSend != null,
                  enabled: sttOn && !conversation,
                  onChanged: setAutoSend,
                  onReset: autoSend == null ? null : () => setAutoSend(null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _FeatureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const KwaaiHeading('Speech models'),
                const SizedBox(height: 4),
                _IdleUnloadSetting(enabled: ttsOn || sttOn),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const _Help(
            'The buttons appear when the service was built with voice '
            'support. Speech is transcribed and synthesised by the service, '
            'not a cloud.',
          ),
        ],
      ),
    );
  }
}

/// `media.tts.quick_start`, saved as soon as it changes and sent with each
/// request, so it applies from the next reply.
class _QuickStartRow extends ConsumerWidget {
  const _QuickStartRow({required this.enabled});

  final bool enabled;

  Future<void> _save(WidgetRef ref, bool? on) async {
    try {
      await ConfigFile.saveTtsQuickStart(on);
    } catch (e) {
      ref.read(daemonErrorProvider.notifier).set('Could not save config: $e');
      return;
    }
    ref.invalidate(voiceConfigProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(voiceConfigProvider).valueOrNull?.quickStart;
    return _SwitchRow(
      label: 'Start speaking before the first sentence ends',
      value: on ?? false,
      isSet: on != null,
      enabled: enabled,
      onChanged: (v) => _save(ref, v),
      onReset: () => _save(ref, null),
    );
  }
}

/// `media.idle_unload_secs`. The speech worker reads it when it starts, so a
/// running service needs a restart.
class _IdleUnloadSetting extends ConsumerStatefulWidget {
  const _IdleUnloadSetting({required this.enabled});

  final bool enabled;

  @override
  ConsumerState<_IdleUnloadSetting> createState() => _IdleUnloadSettingState();
}

class _IdleUnloadSettingState extends ConsumerState<_IdleUnloadSetting> {
  late int? _secs = ref.read(voiceConfigProvider).valueOrNull?.idleUnloadSecs;
  Timer? _saveTimer;

  /// Bumped when the file changes elsewhere: the field copies its value once.
  int _generation = 0;

  @override
  void dispose() {
    // Closing Settings mid-pause must not drop the edit.
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      unawaited(_save());
    }
    super.dispose();
  }

  Future<void> _save() async {
    // Read before the await: this may run from dispose.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ConfigFile.saveIdleUnloadSecs(_secs);
    } catch (e) {
      container
          .read(daemonErrorProvider.notifier)
          .set('Could not save config: $e');
      return;
    }
    container.invalidate(voiceConfigProvider);
    if (container.read(daemonStatusProvider).valueOrNull?.running ?? false) {
      container.read(restartNeededProvider.notifier).mark();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(voiceConfigProvider, (_, next) {
      if (next is! AsyncData<VoiceConfig>) return;
      if (_saveTimer?.isActive ?? false) return;
      if (next.value.idleUnloadSecs == _secs) return;
      setState(() {
        _secs = next.value.idleUnloadSecs;
        _generation++;
      });
    });
    return _NumberSetting(
      key: ValueKey(_generation),
      label: 'Unload when unused for (seconds)',
      initial: _secs,
      hint: '$defaultIdleUnloadSecs',
      min: 0,
      max: 86400,
      enabled: widget.enabled,
      onChanged: (v) {
        _secs = v;
        _saveTimer?.cancel();
        _saveTimer = Timer(const Duration(milliseconds: 500), _save);
      },
      help:
          'Frees their memory; the next use waits while they load again. '
          'Takes effect when the service restarts.',
    );
  }
}

/// `media.tts.voice`, saved as soon as it changes.
class _TtsVoiceRow extends ConsumerWidget {
  const _TtsVoiceRow({required this.enabled});

  final bool enabled;

  Future<void> _save(BuildContext context, WidgetRef ref, String? voice) async {
    try {
      await ConfigFile.saveTtsVoice(voice);
    } catch (e) {
      ref.read(daemonErrorProvider.notifier).set('Could not save config: $e');
      return;
    }
    ref.invalidate(voiceConfigProvider);
    // Offer the new voice's download now rather than at the first reply.
    final status = await ref.read(mediaStatusProvider.future);
    if (status != null &&
        status.workerRunning &&
        !status.ttsModelsPresent &&
        context.mounted) {
      await offerModelDownload(context, ref, VoiceNeed.tts);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(voiceConfigProvider).valueOrNull?.ttsVoice;
    final known = ttsVoices.any((v) => v.id == current);
    return _SettingRow(
      label: 'Reading voice',
      enabled: enabled,
      onReset: current == null ? null : () => _save(context, ref, null),
      child: KwaaiDropdown<String>(
        value: current,
        hintText: defaultTtsVoice.label,
        enabled: enabled,
        items: [
          for (final v in ttsVoices)
            KwaaiDropdownItem(value: v.id, label: v.label),
          // Set outside the GUI to a voice this list predates.
          if (current != null && !known)
            KwaaiDropdownItem(value: current, label: current),
        ],
        onChanged: (v) {
          if (v != null) _save(context, ref, v);
        },
      ),
    );
  }
}
