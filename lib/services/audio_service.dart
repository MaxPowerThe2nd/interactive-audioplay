import '../models/scene_model.dart';

abstract class AudioService {
  Future<void> play(String responseId);
  Future<void> playLine(ResponseLine line);
}
