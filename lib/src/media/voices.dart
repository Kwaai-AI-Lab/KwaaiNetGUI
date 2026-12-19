/// A Kokoro-82M voice. Its id's first letter is the language Kokoro reads
/// in, so choosing a voice chooses the language.
class TtsVoice {
  const TtsVoice(this.id);

  final String id;

  String get language => _languages[id[0]] ?? 'Other';

  /// `bm_george` → `George`.
  String get name {
    final n = id.substring(id.indexOf('_') + 1);
    return n[0].toUpperCase() + n.substring(1);
  }

  String get label => '$language · $name';
}

/// The daemon's voice when `media.tts.voice` is unset.
const defaultTtsVoice = TtsVoice('af_heart');

const _languages = {
  'a': 'English (US)',
  'b': 'English (UK)',
  'e': 'Spanish',
  'f': 'French',
  'h': 'Hindi',
  'i': 'Italian',
  'j': 'Japanese',
  'p': 'Portuguese (BR)',
  'z': 'Chinese',
};

/// Every voice in hexgrad/Kokoro-82M, grouped by language.
const ttsVoices = [
  TtsVoice('af_heart'),
  TtsVoice('af_alloy'),
  TtsVoice('af_aoede'),
  TtsVoice('af_bella'),
  TtsVoice('af_jessica'),
  TtsVoice('af_kore'),
  TtsVoice('af_nicole'),
  TtsVoice('af_nova'),
  TtsVoice('af_river'),
  TtsVoice('af_sarah'),
  TtsVoice('af_sky'),
  TtsVoice('am_adam'),
  TtsVoice('am_echo'),
  TtsVoice('am_eric'),
  TtsVoice('am_fenrir'),
  TtsVoice('am_liam'),
  TtsVoice('am_michael'),
  TtsVoice('am_onyx'),
  TtsVoice('am_puck'),
  TtsVoice('am_santa'),
  TtsVoice('bf_alice'),
  TtsVoice('bf_emma'),
  TtsVoice('bf_isabella'),
  TtsVoice('bf_lily'),
  TtsVoice('bm_daniel'),
  TtsVoice('bm_fable'),
  TtsVoice('bm_george'),
  TtsVoice('bm_lewis'),
  TtsVoice('ef_dora'),
  TtsVoice('em_alex'),
  TtsVoice('em_santa'),
  TtsVoice('ff_siwis'),
  TtsVoice('hf_alpha'),
  TtsVoice('hf_beta'),
  TtsVoice('hm_omega'),
  TtsVoice('hm_psi'),
  TtsVoice('if_sara'),
  TtsVoice('im_nicola'),
  TtsVoice('jf_alpha'),
  TtsVoice('jf_gongitsune'),
  TtsVoice('jf_nezumi'),
  TtsVoice('jf_tebukuro'),
  TtsVoice('jm_kumo'),
  TtsVoice('pf_dora'),
  TtsVoice('pm_alex'),
  TtsVoice('pm_santa'),
  TtsVoice('zf_xiaobei'),
  TtsVoice('zf_xiaoni'),
  TtsVoice('zf_xiaoxiao'),
  TtsVoice('zf_xiaoyi'),
  TtsVoice('zm_yunjian'),
  TtsVoice('zm_yunxi'),
  TtsVoice('zm_yunxia'),
  TtsVoice('zm_yunyang'),
];
