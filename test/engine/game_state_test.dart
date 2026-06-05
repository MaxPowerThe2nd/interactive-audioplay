import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/engine/game_state.dart';

void main() {
  group('GameStateManager', () {
    test('initial state is s0', () {
      final manager = GameStateManager();
      expect(manager.currentState, GameState.s0);
    });

    test('setState("s1") sets currentState to s1', () {
      final manager = GameStateManager();
      manager.setState('s1');
      expect(manager.currentState, GameState.s1);
    });

    test('setState("s2") sets currentState to s2', () {
      final manager = GameStateManager();
      manager.setState('s2');
      expect(manager.currentState, GameState.s2);
    });

    test('setState("s3") sets currentState to s3', () {
      final manager = GameStateManager();
      manager.setState('s3');
      expect(manager.currentState, GameState.s3);
    });

    test('setState("s0") sets currentState to s0', () {
      final manager = GameStateManager();
      manager.setState('s1');
      manager.setState('s0');
      expect(manager.currentState, GameState.s0);
    });

    test('setState() with invalid name does not change state', () {
      final manager = GameStateManager();
      manager.setState('s1');
      manager.setState('invalid_state');
      expect(manager.currentState, GameState.s1);
    });
  });
}
