import 'package:flutter_test/flutter_test.dart';

import 'package:kwaainet_gui/src/media/voices.dart';

void main() {
  test('every voice is listed once, with a known language', () {
    final ids = ttsVoices.map((v) => v.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(ttsVoices.where((v) => v.language == 'Other'), isEmpty);
    expect(ids, contains(defaultTtsVoice.id));
  });

  test('labels name the language and the speaker', () {
    expect(const TtsVoice('bm_george').label, 'English (UK) · George');
    expect(const TtsVoice('ff_siwis').label, 'French · Siwis');
    expect(const TtsVoice('xx_new').language, 'Other');
  });
}
