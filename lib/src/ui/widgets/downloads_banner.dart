import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../daemon/downloads_state.dart';
import 'kwaai_status_bar.dart';

/// Pinned bar while the node downloads a model (LLM weights, speech models),
/// so a slow start reads as progress rather than a hang. A failure stays
/// until dismissed. Mounted with the app's other bottom bars in `main.dart`.
class DownloadsBanner extends ConsumerStatefulWidget {
  const DownloadsBanner({super.key, this.bottomRadius});

  final BorderRadius? bottomRadius;

  @override
  ConsumerState<DownloadsBanner> createState() => _DownloadsBannerState();
}

class _DownloadsBannerState extends ConsumerState<DownloadsBanner> {
  final _dismissed = <String>{};

  @override
  Widget build(BuildContext context) {
    final downloads = ref.watch(downloadsProvider).valueOrNull ?? const [];
    final spec = downloadsBannerSpec(downloads, dismissed: _dismissed);
    if (spec == null) return const SizedBox.shrink();
    return KwaaiStatusBar(
      severity: spec.failed
          ? KwaaiStatusSeverity.warning
          : KwaaiStatusSeverity.info,
      icon: spec.failed ? null : Icons.downloading,
      message: spec.message,
      bottomRadius: widget.bottomRadius,
      onDismiss: spec.failed
          ? () => setState(
              () => _dismissed.addAll(
                downloads.where((d) => d.hasError()).map(downloadKey),
              ),
            )
          : null,
      action: spec.failed
          ? null
          : SizedBox(
              width: 120,
              child: LinearProgressIndicator(
                value: spec.progress,
                minHeight: 4,
              ),
            ),
    );
  }
}
