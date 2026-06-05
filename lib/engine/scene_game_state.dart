import '../models/scene_model.dart';
import 'game_state.dart';

class SceneGameState {
  final String scene;
  final SceneModel sceneModel;
  final GameStateManager stateManager;

  SceneGameState({
    required this.scene,
    required this.sceneModel,
    GameStateManager? stateManager,
  }) : stateManager = stateManager ?? GameStateManager();

  String get currentState => stateManager.currentState.name;
}
