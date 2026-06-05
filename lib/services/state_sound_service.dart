import '../models/scene_model.dart';

abstract class StateSoundService {
  /// Called when game state changes. Starts or stops state sounds accordingly.
  /// If config is null, stops any active sound for silence.
  Future<void> onStateChange(String state, StateSoundConfig? config);

  /// Stops any active state sound.
  Future<void> stop();
}
