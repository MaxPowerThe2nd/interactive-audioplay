import 'dart:async';
import '../models/scene_model.dart';
import '../services/audio_service.dart';
import '../services/sound_service.dart';
import '../services/ambience_service.dart';
import '../services/state_sound_service.dart';
import 'game_state.dart';

class ResponsePlayer {
  final AudioService audioService;
  final SoundService soundService;
  final AmbienceService ambienceService;
  final StateSoundService stateSoundService;
  final SceneModel sceneModel;
  final GameStateManager stateManager;

  ResponsePlayer({
    required this.audioService,
    required this.soundService,
    required this.ambienceService,
    required this.stateSoundService,
    required this.sceneModel,
    required this.stateManager,
  });

  /// Plays a scene response sequentially, executing each line in order.
  Future<void> play(SceneResponse response) async {
    for (final line in response.lines) {
      await _executeLine(line);
    }
  }

  Future<void> _executeLine(ResponseLine line) async {
    switch (line.type) {
      case LineType.dialog:
        if (line.audio != null && line.audio!.isNotEmpty) {
          await soundService.play(line.audio!, volume: line.volume);
        } else {
          await audioService.playLine(line);
        }
        break;

      case LineType.sound:
        if (line.file != null && line.file!.isNotEmpty) {
          await soundService.play(line.file!, volume: line.volume);
        }
        break;

      case LineType.state:
        if (line.transition != null && line.transition!.isNotEmpty) {
          stateManager.setState(line.transition!);
          final soundConfig = sceneModel.stateSounds[line.transition!];
          await stateSoundService.onStateChange(line.transition!, soundConfig);
        }
        break;

      case LineType.pause:
        if (line.durationMs != null && line.durationMs! > 0) {
          await Future.delayed(Duration(milliseconds: line.durationMs!));
        }
        break;

      case LineType.ambience:
        // Ambience is only used in intro, not in regular responses
        break;
    }
  }
}
