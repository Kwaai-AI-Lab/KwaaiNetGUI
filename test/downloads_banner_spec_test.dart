import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/chat/generated/kwaai.pb.dart' as pb;
import 'package:kwaainet_gui/src/daemon/downloads_state.dart';

pb.Download dl({
  String label = 'org/model blocks [0, 16)',
  int index = 2,
  int count = 4,
  int done = 1500000000,
  int total = 5000000000,
  int started = 100,
  String? error,
}) => pb.Download(
  label: label,
  file: 'model-0000$index.safetensors',
  fileIndex: index,
  fileCount: count,
  done: Int64(done),
  total: Int64(total),
  startedUnix: Int64(started),
  error: error,
);

void main() {
  test('nothing downloading shows nothing', () {
    expect(downloadsBannerSpec([]), isNull);
  });

  test('a download shows its file, bytes and progress', () {
    final s = downloadsBannerSpec([dl()])!;
    expect(
      s.message,
      'Downloading org/model blocks [0, 16) — file 2 of 4: 1.5 GB of 5.0 GB',
    );
    expect(s.progress, closeTo(0.3, 1e-9));
    expect(s.failed, isFalse);
  });

  test('an unknown size has no progress fraction', () {
    final s = downloadsBannerSpec([dl(count: 1, done: 2048, total: 0)])!;
    expect(s.message, 'Downloading org/model blocks [0, 16): 2.0 KB');
    expect(s.progress, isNull);
  });

  test('running downloads win over failures, and say how many more', () {
    final s = downloadsBannerSpec([
      dl(error: 'HTTP 404'),
      dl(label: 'speech models'),
      dl(label: 'other'),
    ])!;
    expect(s.message, startsWith('Downloading speech models'));
    expect(s.message, endsWith('(+1 more)'));
  });

  test('a failure shows until dismissed', () {
    final failed = dl(error: 'HTTP 401: gated model');
    final s = downloadsBannerSpec([failed])!;
    expect(s.failed, isTrue);
    expect(s.message, contains('HTTP 401: gated model'));
    expect(
      downloadsBannerSpec([failed], dismissed: {downloadKey(failed)}),
      isNull,
    );
  });
}
