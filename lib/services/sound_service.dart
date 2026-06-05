abstract class SoundService {
  Future<void> play(String file, {double? volume});
  Future<void> playAndWait(String file, {double? volume, int maxWaitMs = 30000});
  Future<void> stop();
  void dispose();
}
