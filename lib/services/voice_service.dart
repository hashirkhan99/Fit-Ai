import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// A language the user can talk to the AI coach in.
class VoiceLang {
  const VoiceLang(this.code, this.label, this.sttLocale, this.ttsLocale);
  final String code; // short id saved in settings
  final String label; // shown on the chip
  final String sttLocale; // speech-to-text locale
  final String ttsLocale; // text-to-speech language
}

const kVoiceLangs = [
  VoiceLang('en', 'EN', 'en_US', 'en-US'),
  VoiceLang('ur', 'اردو', 'ur_PK', 'ur-PK'),
  VoiceLang('hi', 'हिं', 'hi_IN', 'hi-IN'),
];

/// Voice for the AI chat: speak a question (speech to text) and hear the
/// answer (text to speech). Uses the phone's own engines, so it is free.
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _sttReady = false;
  bool _ttsReady = false;

  VoiceLang lang = kVoiceLangs.first;
  bool autoSpeak = true; // read answers aloud after a voice question

  /// Text of the reply being read aloud, or null.
  String? speaking;
  void Function()? onSpeakingChanged;

  Future<void> loadSettings() async {
    try {
      final p = await SharedPreferences.getInstance();
      final code = p.getString('voice_lang');
      lang = kVoiceLangs.firstWhere((l) => l.code == code, orElse: () => kVoiceLangs.first);
      autoSpeak = p.getBool('voice_auto') ?? true;
    } catch (_) {}
  }

  Future<void> setLang(VoiceLang l) async {
    lang = l;
    try {
      (await SharedPreferences.getInstance()).setString('voice_lang', l.code);
    } catch (_) {}
  }

  Future<void> setAutoSpeak(bool on) async {
    autoSpeak = on;
    if (!on) await stop();
    try {
      (await SharedPreferences.getInstance()).setBool('voice_auto', on);
    } catch (_) {}
  }

  // ---------------- Listening ----------------

  bool get isListening => _stt.isListening;

  /// Starts listening. [onWords] gets the words so far, [onDone] the final
  /// sentence once the user stops talking. Returns an error message, or null.
  Future<String?> listen({
    required void Function(String words) onWords,
    required void Function(String words) onDone,
    required void Function() onStopped,
  }) async {
    await stop();
    if (!_sttReady) {
      try {
        _sttReady = await _stt.initialize(
          onStatus: (s) {
            if (s == 'done' || s == 'notListening') onStopped();
          },
          onError: (_) => onStopped(),
        );
      } catch (_) {
        _sttReady = false;
      }
      if (!_sttReady) {
        return 'Voice input is not available. Allow the microphone for Fitai, '
            'and make sure the Google app is installed.';
      }
    }
    var sent = false;
    await _stt.listen(
      localeId: lang.sttLocale,
      listenFor: const Duration(seconds: 40),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true),
      onResult: (SpeechRecognitionResult r) {
        onWords(r.recognizedWords);
        if (r.finalResult && !sent) {
          sent = true;
          onDone(r.recognizedWords);
        }
      },
    );
    return null;
  }

  Future<void> stopListening() async {
    if (_stt.isListening) await _stt.stop();
  }

  // ---------------- Speaking ----------------

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setSpeechRate(0.5);
      await _tts.setPitch(1.0);
      _tts.setCompletionHandler(() => _setSpeaking(null));
      _tts.setCancelHandler(() => _setSpeaking(null));
      _tts.setErrorHandler((_) => _setSpeaking(null));
    } catch (_) {}
  }

  void _setSpeaking(String? text) {
    speaking = text;
    onSpeakingChanged?.call();
  }

  /// Reads [text] aloud. The voice follows the script of the text, so an
  /// Urdu or Hindi answer is read with an Urdu or Hindi voice.
  Future<void> speak(String text) async {
    await _initTts();
    await stopListening();
    await _tts.stop();
    final clean = _plain(text);
    if (clean.isEmpty) return;
    final language = RegExp(r'[؀-ۿ]').hasMatch(clean)
        ? 'ur-PK'
        : RegExp(r'[ऀ-ॿ]').hasMatch(clean)
            ? 'hi-IN'
            : (lang.code == 'en' ? 'en-US' : 'en-IN');
    try {
      await _tts.setLanguage(language);
    } catch (_) {}
    _setSpeaking(text);
    try {
      // Long answers are split so the engine never cuts them off.
      for (final part in _chunks(clean)) {
        if (speaking != text) break;
        await _tts.speak(part);
      }
    } catch (_) {}
    if (speaking == text) _setSpeaking(null);
  }

  Future<void> stop() async {
    _setSpeaking(null);
    try {
      await _tts.stop();
    } catch (_) {}
  }

  /// Markdown and emoji removed, so the voice reads only words.
  static String _plain(String s) => s
      .replaceAll(RegExp(r'[*#_`>|]'), '')
      .replaceAll(RegExp(r'^\s*[-•]\s+', multiLine: true), '')
      .replaceAll(RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true), '')
      .replaceAll(RegExp(r'\n{2,}'), '. ')
      .replaceAll('\n', '. ')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  static List<String> _chunks(String s) {
    final out = <String>[];
    final buf = StringBuffer();
    for (final sentence in s.split(RegExp(r'(?<=[.!?۔।])\s+'))) {
      if (buf.length + sentence.length > 350 && buf.isNotEmpty) {
        out.add(buf.toString());
        buf.clear();
      }
      buf.write('$sentence ');
    }
    if (buf.isNotEmpty) out.add(buf.toString().trim());
    return out;
  }
}
