import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Turns speech into text with the phone's own recognition (Apple Speech on
/// iOS, Google on Android). Poolr doesn't receive or store the audio.
abstract interface class SpeechService {
  /// Asks for microphone and speech permission once; false if refused or
  /// not available on this device.
  Future<bool> start({required void Function(String words, bool done) onWords});

  Future<void> stop();
}

class DeviceSpeechService implements SpeechService {
  final _speech = stt.SpeechToText();
  bool _ready = false;

  @override
  Future<bool> start({required void Function(String words, bool done) onWords}) async {
    _ready = _ready || await _speech.initialize();
    if (!_ready) return false;
    await _speech.listen(
      onResult: (r) => onWords(r.recognizedWords, r.finalResult),
      listenOptions: stt.SpeechListenOptions(pauseFor: const Duration(seconds: 3)),
    );
    return true;
  }

  @override
  Future<void> stop() => _speech.stop();
}
