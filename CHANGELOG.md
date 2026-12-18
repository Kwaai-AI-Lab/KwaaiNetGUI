# Changelog

All notable changes to KwaaiNet GUI are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.7.0] - 2026-12-17

Bundles kwaainet **v0.7.7**, which carries the daemon side of the context
cache, continued replies, own-shard routing and the 24/40 block counts below.

### Added
- **Chat history.** A pane beside the chat lists saved conversations. Open one
  to carry on where it left off, or delete it. Show or hide it from the title
  bar. Local chat keeps no history.
- **Continued chats reuse each node's cache.** Every turn of a conversation
  sends the same conversation id, so with kwaainet 0.7.7 on every node later
  turns start in about a second instead of re-processing the whole history.
  The chat says when it has to re-process, and warns above the composer once
  the cache has probably expired.
- **Continue a cut-off reply.** A reply that hit the token limit or was
  stopped ends in still dots; Send with nothing typed carries it on in the
  same message. When `shard.max_tokens` is set, the limit shows above the
  composer.
- **Send shows whether a chat will succeed.** Green when every block has two or
  more peers, orange when some block has only one, red (and disabled) when a
  block has none. Blocks this node serves count as covered.
- **24 and 40** in Settings → Blocks served.

### Changed
- The first exchange of a chat is always sent, so a document pasted at the
  start is not dropped from context in a long chat. The context window moves
  forward in jumps rather than one exchange at a time, which keeps the cache
  reusable.
- Website links point to kwaai.org.

### Fixed
- The "Still working" bar now clears when the answer starts arriving.
- The Settings navigation scrolls instead of overflowing on a short or narrow
  window.
- The Sharding tab's stale-data cue never appeared.

## [0.6.0] - 2026-12-10

Bundles kwaainet **v0.7.5**, which carries the daemon side of the chat context
and max response tokens settings below.

### Added
- **Chat remembers the conversation.** Each distributed turn sends the earlier
  answered exchanges with the new prompt, so follow-up questions have context.
  **New chat** starts fresh.
- **Settings → Chat.** Max response tokens and forward-chain routing (saved to
  the node's config as they change), plus a system prompt and how many earlier
  exchanges to send.
- **Serving settings.** Sharding (blocks served, first block, engine, GPU,
  auto-rebalance), VPK storage role and the node's public name can be set from
  Contribute and Network.
- **Edit Config…** on Settings → Status opens `config.yaml` in a text editor.
  Save checks the YAML parses and refuses to overwrite a file changed on disk.
- **Inference panel run stats.** Elapsed time, tokens and decode tok/s, live
  while running and final when done.
- **RAG:** pick an embedding model for a new knowledge base, and set chunks
  returned and minimum score.

### Changed
- A setting the config file sets shows its value; one it leaves out shows the
  default in grey. Apply writes only what is set, instead of writing every
  Network default into the file.
- **Quit stops the node only if this app started it.** A node started from
  the CLI or a service keeps running.

### Fixed
- An absent `contribute.shards` was read as on, so any Apply opted the node
  into shard serving.
- **Windows:** the tray menu closes on click-away, and a second launch brings
  back the existing window instead of starting another copy.
- Secondary buttons (Cancel and others) were unreadable in dark mode.

## [0.5.1] - 2026-11-11

Bundles kwaainet **v0.7.3**, as 0.5.0 did.

### Fixed
- **Windows: tray icon.** The tray now shows the KwaaiNet logo, so its menu
  and **Quit KwaaiNet** can be reached and a window closed to the tray can be
  reopened. The exe and the taskbar button show the KwaaiNet logo too.
- **Windows: reopening from the tray no longer crashes.** Both **Open
  KwaaiNet…** and a left click on the tray icon bring the window back.
- **Windows: quitting no longer crashes on the way out.** This covers the
  tray's Quit and closing the window with "Keep running in tray" off. The
  tray icon is removed before the window closes.

### Build
- The Linux build runs on Ubuntu 24.04 again. Ubuntu 26.04 deprecates an
  appindicator call the tray plugin makes, which failed the `-Werror` build.
- CI and release builds pin their toolchain: Flutter 3.47.9, runner images,
  and each GitHub Action by commit. `pub get` enforces `pubspec.lock`.

## [0.5.0] - 2026-11-06

Bundles kwaainet **v0.7.3**. The bundled node is still the CPU build on
Windows and Linux; CUDA users can install the CUDA node with KwaaiNet's
installer and point Settings at it as a custom node.

### Added
- **Chat: inference panel.** Shows live how a distributed answer is routed:
  discovery, the pinned chain of peers and block ranges, each dial and hop with
  its timing, failures and path rebuilds, and the tokens each hop produced.
  Shows the session id and sequence position that match a hop to the serving
  peer's log.
- **RAG tab** (Settings → Experimental). Lets you search your own documents:
  create knowledge bases, drop files in to ingest them, see results first and
  delete documents. Documents are uploaded over the daemon session, so this
  works against a remote daemon too, with a queued ingest you can cancel.
- **DHT tab.** Lists this node's hivemind DHT records, looks up a key on a peer
  you pick, and shows decoded values as JSON. It flags truncated listings and
  withheld values. A peer's routing entry opens from its mark in Peers.
- **Peers: name column.** Each peer's announced name, searchable.
- **gRPC bearer token.** The GUI sends the per-start token the daemon now
  requires on every call.

### Changed
- Slow chats are no longer failed. The watchdog now measures 10 minutes of
  *silence* instead of 90 s to the first token, and a notice says the run is
  slow. This applies to local chat too.
- The restart-needed notice is its own bar, cleared by the next start.
- p2pd is no longer bundled; the daemon is native.

### Fixed
- Code spans, badges and logs render in a font that really is fixed-width on
  macOS.
- A leftover Unix socket file with nothing listening no longer makes the GUI
  connect to a dead daemon.
- Toggling RAG no longer changes the selected tab.

## [0.4.0] - 2026-09-04

### Added
- **Bootstrap-down banner.** A red app-level bar, persistent across the main
  and Settings routes, when no bootstrap peer has been reachable recently.
  Silent for the first 30 s after start and when the daemon cannot say
  (an older daemon, or peers without a `/p2p` id).
- **Peers: free-text search** on the table caption bar, matching peer id
  (the full id, not the abbreviated cell), agent version, addresses and relay.
- **Peers: protocol filter** drop-down, discovered lazily from what this node
  serves and what its connected peers advertise. Matched by protocol family so
  a version skew still counts.
- **Peers: IPv6.** A chip in the self-status header showing the daemon's IPv6
  verdict; IPv6 and QUIC observed addresses are grouped like TCP ones, and
  IPv4-mapped loopbacks are classified as the v4 address they are.
- **Settings: IPv6 mode** selector (auto / on / off) in Reachability. Auto
  removes the key so the daemon decides.
- **Settings: QUIC toggle** (`enable_quic`) in Reachability.
- **Settings: max connections** (`max_connections`) in Network. Empty leaves
  the daemon default in place; values under 8 are refused.
- **Sharding: hide empty peers.** Peers announcing the nominal one-block range
  no longer count as servers; a "Show empty peers" checkbox brings them back.
- **Per-instance daemon.** A GUI run from a source checkout gets its own state
  directory (`<root>/.kwaainet-dev`), its own ports and its own preferences,
  so a debug build no longer reports, or kills, an installed build's daemon.
  The GUI allocates the gRPC port and follows the one the daemon reports.
- **`KWAAINET_EXTERNAL_DAEMON=1`** forces external mode without touching the
  stored setting, for pointing the GUI at a remote daemon alongside
  `KWAAINET_GRPC_PORT`.
- **Tray:** left click opens Chat; right click opens the menu (Linux
  unchanged). The menu's update item now downloads, stages and restarts in
  one click.

### Changed
- Status header follows the gRPC channel when `KWAAINET_GRPC_PORT` is set,
  reporting the daemon the app is actually talking to rather than the local
  PID file.
- Flutter 3.47.2 / Dart 3.13.2; dependencies upgraded within constraints.
  All macOS plugins are now Swift Packages and the CocoaPods integration is
  removed.
- Tooltips are disabled in debug builds only, to avoid a Flutter overlay
  resize assertion (flutter/flutter#192030). Release builds keep them.

### Fixed
- `enable_quic` defaulted to on in the GUI while the daemon defaults to off,
  so applying any setting silently enabled QUIC on a fresh config.
- Port allocation checks both address families, since the daemon binds its
  port on IPv6 as well.
- Peers caption bar layout: search field height, summary alignment, and both
  filter checkboxes always visible.

### Removed
- Support for macOS 11 and earlier. Flutter 3.47 requires a 12.0 deployment
  target.

## [0.3.4] - 2026-08-27

### Fixed
- Re-selecting the already-active option in Settings no longer counts as an
  edit.
- Update check test fixture provides an asset for every platform.

## [0.3.3] - 2026-08-27

### Changed
- Update UI moved into Settings.

## [0.3.2] - 2026-08-27

### Changed
- README explains the macOS "No such file or directory" error on upgrade.
- Release bundle can be built locally exactly as CI does.

## [0.3.1] - 2026-08-27

### Fixed
- macOS: the GUI no longer launches itself as its own node.

## [0.3.0] - 2026-08-27

### Added
- In-place updates: download, verify and install a new release.
- Peers: filter unconnected peers; show how this node is reached.
- VPK: node list ordered by reachability; selected unreachable nodes are
  highlighted on the cylinder.
- Peers documentation covering the reachability pill, PATH values and table
  columns.

### Fixed
- Settings Apply gates on the whole draft, not a drifted tab index.
- Tooltips are dismissed on resize so the overlay is never swapped mid-layout.
- macOS: the daemon is bundled in Resources rather than MacOS.

## [0.2.0] - 2026-08-26

### Added
- Peers tab showing live p2p state: a single peer table with DCUtR upgrades
  named, a connections panel, relay and routing addresses, DHT client-mode
  marking, and connect-from-the-table for known but unconnected peers.
- Protocols described in words, with the raw id beside each description.
- VPK tab showing network storage.
- Sharding tab (renamed from Blocks) with a live block-coverage view that
  marks itself stale when the daemon goes quiet.
- Chat: markdown rendering, a stop button that stops the daemon, dismissable
  full-width error bar, truncation marker.
- Settings: daemon version display, UPnP port-mapping toggle.
- `KWAAINET_GRPC_PORT` points the GUI at another daemon.

### Changed
- Flutter 3.44.9; bundled kwaainet v0.6.2.

### Fixed
- Chat times out silently stalled streams.
- Peers tab no longer burns frames while idle.
- Remote-daemon tabs are not gated on a local PID file.

## [0.1.3] - 2026-05-31

### Added
- Self-update check with Update / Later / Skip.

### Changed
- macOS desktop app renamed to "KwaaiNet".

## [0.1.2] - 2026-05-30

### Fixed
- Daemon is stopped on true quit; kwaainet/p2pd are no longer orphaned.
- Shutdown reaps the whole node and mirrors the startup takeover screen.
- Built-in daemon label is honest about release vs dev.

## [0.1.1] - 2026-05-30

### Fixed
- macOS: app renamed to "KwaaiNet GUI" and re-signed after bundling.

## [0.1.0] - 2026-05-30

Initial standalone release: daemon control with status, settings and tray;
chat over gRPC to a local or external kwaainet daemon; CI builds for macOS,
Linux and Windows with the daemon bundled.

[0.7.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.5.1...v0.6.0
[0.5.1]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.3.4...v0.4.0
[0.3.4]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.3.3...v0.3.4
[0.3.3]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.3.2...v0.3.3
[0.3.2]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.3.1...v0.3.2
[0.3.1]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.1.3...v0.2.0
[0.1.3]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/Kwaai-AI-Lab/KwaaiNetGUI/releases/tag/v0.1.0
