import 'package:flutter_tts/flutter_tts.dart';
import 'audio_service.dart';
import '../models/scene_model.dart';

class TtsAudioService implements AudioService {
  final SceneModel sceneModel;
  final FlutterTts _tts = FlutterTts();

  TtsAudioService(this.sceneModel) {
    _tts.setSpeechRate(0.45);
    _tts.setVolume(1.0);
    _tts.setLanguage('de-DE');
    _tts.awaitSpeakCompletion(true);
  }

  @override
  Future<void> play(String responseId) async {
    final response = sceneModel.responseFor(responseId);
    if (response == null) return;
    await playResponse(response);
  }

  @override
  Future<void> playLine(ResponseLine line) async {
    if (line.type != LineType.dialog) return;
    if (line.text == null || line.text!.isEmpty) return;

    await _tts.speak(line.text!);
  }

  Future<void> playResponse(SceneResponse response) async {
    for (final line in response.lines) {
      if (line.type == LineType.dialog && line.text != null && line.text!.isNotEmpty) {
        await _tts.speak(line.text!);
      }
    }
  }

  Future<void> dispose() async {
    await _tts.stop();
  }
}
