import 'package:speech_to_text/speech_recognition_error.dart' as sre;
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Turns speech into text for the search box. It asks the phone to
/// recognise speech on the device itself. Where the phone can't, it falls
/// back to the phone's speech service (Apple or Google), which may process
/// the audio. Poolr never receives or stores the audio: only the words.
abstract interface class SpeechService {
  /// Asks for microphone and speech permission once; false if refused or
  /// not available on this device.
  Future<bool> start({required void Function(String words, bool done) onWords});

  Future<void> stop();
}

class DeviceSpeechService implements SpeechService {
  final _speech = stt.SpeechToText();
  bool _ready = false;
  bool _onDevice = true;
  bool _heard = false;
  void Function(String words, bool done)? _onWords;

  @override
  Future<bool> start({required void Function(String words, bool done) onWords}) async {
    _onWords = onWords;
    _ready = _ready || await _speech.initialize(onError: _onError);
    if (!_ready) return false;
    await _listen();
    return true;
  }

  Future<void> _listen() async {
    _heard = false;
    await _speech.listen(
      onResult: (r) {
        _heard = true;
        _onWords?.call(r.recognizedWords, r.finalResult);
      },
      listenOptions: stt.SpeechListenOptions(pauseFor: const Duration(seconds: 3), onDevice: _onDevice),
    );
  }

  /// The phone can't recognise on the device (no offline model, or not
  /// supported): try again with its speech service, once, with no prompt.
  void _onError(sre.SpeechRecognitionError e) {
    if (_onDevice && !_heard) {
      _onDevice = false;
      _listen();
    }
  }

  @override
  Future<void> stop() => _speech.stop();
}
