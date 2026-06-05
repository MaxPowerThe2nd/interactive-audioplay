import 'sound_service.dart';

enum FeedbackEvent {
  commandRecognized,
  commandUnknown,
  readyToSpeak,
}

class FeedbackSoundService {
  final SoundService _soundService;

  static const Map<FeedbackEvent, String> _feedbackFiles = {
    FeedbackEvent.commandRecognized: 'assets/sounds/feedback_recognized.mp3',
    FeedbackEvent.commandUnknown: 'assets/sounds/feedback_unknown.mp3',
    FeedbackEvent.readyToSpeak: 'assets/sounds/ready_to_speak.mp3',
  };

  FeedbackSoundService(this._soundService);

  Future<void> play(FeedbackEvent event) async {
    final file = _feedbackFiles[event];
    if (file == null) return;
    await _soundService.play(file);
  }
}
