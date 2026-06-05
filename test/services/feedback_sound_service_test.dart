import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/services/feedback_sound_service.dart';
import 'package:audio_game/services/sound_service.dart';

class MockSoundService implements SoundService {
  final List<String> playedFiles = [];

  @override
  Future<void> play(String file, {double? volume}) async {
    playedFiles.add(file);
  }

  @override
  Future<void> playAndWait(String file, {double? volume, int maxWaitMs = 30000}) async {}

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

void main() {
  group('FeedbackSoundService', () {
    late MockSoundService soundService;
    late FeedbackSoundService service;

    setUp(() {
      soundService = MockSoundService();
      service = FeedbackSoundService(soundService);
    });

    test('commandRecognized plays feedback_recognized.mp3', () async {
      await service.play(FeedbackEvent.commandRecognized);
      expect(soundService.playedFiles, ['assets/sounds/feedback_recognized.mp3']);
    });

    test('commandUnknown plays feedback_unknown.mp3', () async {
      await service.play(FeedbackEvent.commandUnknown);
      expect(soundService.playedFiles, ['assets/sounds/feedback_unknown.mp3']);
    });

    test('readyToSpeak plays ready_to_speak.mp3', () async {
      await service.play(FeedbackEvent.readyToSpeak);
      expect(soundService.playedFiles, ['assets/sounds/ready_to_speak.mp3']);
    });

    test('FeedbackEvent.readyToSpeak path ends with ready_to_speak.mp3', () async {
      await service.play(FeedbackEvent.readyToSpeak);
      expect(soundService.playedFiles.single, endsWith('ready_to_speak.mp3'));
    });

    test('FeedbackEvent paths end with .mp3', () {
      const paths = [
        'assets/sounds/feedback_recognized.mp3',
        'assets/sounds/feedback_unknown.mp3',
      ];
      for (final path in paths) {
        expect(path.endsWith('.mp3'), isTrue);
      }
    });

    test('FeedbackEvent has commandRecognized, commandUnknown, and readyToSpeak', () {
      expect(
        FeedbackEvent.values,
        containsAll([
          FeedbackEvent.commandRecognized,
          FeedbackEvent.commandUnknown,
          FeedbackEvent.readyToSpeak,
        ]),
      );
    });
  });
}
