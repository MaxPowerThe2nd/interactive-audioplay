import 'scene_game_state.dart';
import 'game_state.dart';
import 'response_player.dart';
import '../models/scene_model.dart';
import '../services/audio_service.dart';
import '../services/sound_service.dart';
import '../services/ambience_service.dart';
import '../services/state_sound_service.dart';

class GameResponse {
  final String responseId;
  final bool known;
  final bool isWin;

  GameResponse({
    required this.responseId,
    required this.known,
    this.isWin = false,
  });
}

class GameEngine {
  final SceneGameState gameState;
  final ResponsePlayer responsePlayer;

  GameEngine({
    required this.gameState,
    required AudioService audioService,
    required SoundService soundService,
    required AmbienceService ambienceService,
    required StateSoundService stateSoundService,
  }) : responsePlayer = ResponsePlayer(
          audioService: audioService,
          soundService: soundService,
          ambienceService: ambienceService,
          stateSoundService: stateSoundService,
          sceneModel: gameState.sceneModel,
          stateManager: gameState.stateManager,
        );

  /// Processes a command and returns the response ID.
  GameResponse processCommand(String rawCommand) {
    final command = _parseCommand(rawCommand.trim().toLowerCase());
    if (command == null) {
      return GameResponse(
        responseId: 'unknown_command',
        known: false,
      );
    }

    final currentState = gameState.stateManager.currentState;
    final responseId = '${currentState.name}_${command.name}';
    final response = gameState.sceneModel.responseFor(responseId);

    if (response == null) {
      return GameResponse(
        responseId: 'unknown_command',
        known: false,
      );
    }

    // Determine if this response leads to win state (s3)
    bool isWin = false;
    for (final line in response.lines) {
      if (line.type == LineType.state && line.transition == 's3') {
        isWin = true;
        break;
      }
    }

    return GameResponse(
      responseId: responseId,
      known: true,
      isWin: isWin,
    );
  }

  /// Plays a response by ID.
  Future<void> playResponse(String responseId) async {
    final response = gameState.sceneModel.responseFor(responseId);
    if (response != null) {
      await responsePlayer.play(response);
    }
  }

  PlayerCommand? _parseCommand(String command) {
    switch (command) {
      case 'witz':
      case 'telljoke':
      case 'tell_joke':
        return PlayerCommand.tellJoke;
      case 'singen':
      case 'sing':
        return PlayerCommand.sing;
      case 'drohen':
      case 'threaten':
        return PlayerCommand.threaten;
      default:
        return null;
    }
  }
}
