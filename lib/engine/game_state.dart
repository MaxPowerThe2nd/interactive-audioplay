enum GameState {
  s0,
  s1,
  s2,
  s3,
}

enum PlayerCommand {
  tellJoke,
  sing,
  threaten,
}

class GameStateManager {
  GameState currentState = GameState.s0;

  /// Sets the current game state by name.
  void setState(String stateName) {
    try {
      currentState = GameState.values.firstWhere((e) => e.name == stateName);
    } catch (e) {
      // ignore if state name not found
    }
  }
}
