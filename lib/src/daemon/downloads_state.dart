import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat/generated/kwaai.pb.dart' as pb;
import '../chat/kwaai_rpc_client.dart';

/// Model downloads on the daemon's machine, from whichever of its processes
/// is fetching. Empty while disconnected, and for a daemon that predates the
/// feed (it answers the subscription with an error).
final downloadsProvider = StreamProvider<List<pb.Download>>((ref) async* {
  final client = ref.watch(kwaaiRpcClientProvider);
  final conn = ref.watch(kwaaiRpcConnectionProvider).valueOrNull;
  yield const [];
  if (conn != RpcConnection.connected) return;
  try {
    await for (final u in client.downloadsStream()) {
      yield u.downloads;
    }
  } catch (_) {
    yield const [];
  }
});

/// What the downloads banner says, or null when there is nothing to show.
class DownloadsBannerSpec {
  const DownloadsBannerSpec(this.message, {this.progress, this.failed = false});
  final String message;

  /// 0–1 for the file in flight; null when its size is unknown.
  final double? progress;
  final bool failed;
}

DownloadsBannerSpec? downloadsBannerSpec(
  List<pb.Download> downloads, {
  Set<String> dismissed = const {},
}) {
  final running = downloads.where((d) => !d.hasError()).toList();
  if (running.isNotEmpty) {
    final d = running.first;
    final more = running.length > 1 ? ' (+${running.length - 1} more)' : '';
    final file = d.fileCount > 1
        ? ' — file ${d.fileIndex} of ${d.fileCount}'
        : '';
    final bytes = d.total > 0
        ? ': ${formatBytes(d.done.toInt())} of ${formatBytes(d.total.toInt())}'
        : d.done > 0
        ? ': ${formatBytes(d.done.toInt())}'
        : '';
    return DownloadsBannerSpec(
      'Downloading ${d.label}$file$bytes$more',
      progress: d.total > 0 ? d.done.toInt() / d.total.toInt() : null,
    );
  }
  final failed = downloads
      .where((d) => d.hasError() && !dismissed.contains(downloadKey(d)))
      .toList();
  if (failed.isEmpty) return null;
  final d = failed.last;
  return DownloadsBannerSpec(
    'Download of ${d.label} failed: ${d.error}',
    failed: true,
  );
}

/// Identifies one download across updates, for dismissing a failure.
String downloadKey(pb.Download d) => '${d.label}@${d.startedUnix}';

String formatBytes(int n) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = n.toDouble();
  var i = 0;
  while (v >= 1000 && i < units.length - 1) {
    v /= 1000;
    i++;
  }
  return i == 0 ? '$n B' : '${v.toStringAsFixed(v < 10 ? 1 : 0)} ${units[i]}';
}
