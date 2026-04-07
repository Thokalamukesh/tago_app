import 'package:speech_to_text/speech_to_text.dart';

class SpeechService {
  final SpeechToText _speechToText = SpeechToText();
  bool _ready = false;

  bool get isListening => _speechToText.isListening;

  Future<bool> init() async {
    if (_ready) {
      return true;
    }

    _ready = await _speechToText.initialize();
    return _ready;
  }

  Future<void> startListening({
    required void Function(String text, bool isFinal) onResult,
  }) async {
    final isReady = await init();
    if (!isReady) {
      throw Exception('Speech recognition is not available');
    }

    await _speechToText.listen(
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
      ),
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
    );
  }

  Future<void> stopListening() async {
    await _speechToText.stop();
  }
}
