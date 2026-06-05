import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/engine/scene_game_state.dart';
import 'package:audio_game/models/scene_model.dart';
import 'package:audio_game/services/audio_service.dart';
import 'package:audio_game/services/ambience_service.dart';
import 'package:audio_game/services/feedback_sound_service.dart';
import 'package:audio_game/services/sound_service.dart';
import 'package:audio_game/services/speech_service.dart';
import 'package:audio_game/services/state_sound_service.dart';
import 'package:audio_game/ui/game_screen.dart';

class RecordingSoundService implements SoundService {
  @override
  Future<void> play(String file, {double? volume}) async {}

  @override
  Future<void> playAndWait(String file, {double? volume, int maxWaitMs = 30000}) async {}

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

class RecordingFeedbackSoundService extends FeedbackSoundService {
  RecordingFeedbackSoundService(super.soundService);

  final List<FeedbackEvent> playedEvents = [];

  @override
  Future<void> play(FeedbackEvent event) async {
    playedEvents.add(event);
    await super.play(event);
  }
}

class FakeSpeechRecognizer implements SpeechRecognizer {
  @override
  Future<bool> initialize() async => true;

  @override
  Future<void> listen({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function() onDone,
  }) async {}

  @override
  void stop() {}
}

class MockAudioService implements AudioService {
  @override
  Future<void> play(String responseId) async {}

  @override
  Future<void> playLine(ResponseLine line) async {}
}

class MockStateSoundService implements StateSoundService {
  @override
  Future<void> onStateChange(String state, StateSoundConfig? config) async {}

  @override
  Future<void> stop() async {}
}

SceneModel _sceneWithEmptyResponse() => SceneModel.fromJson({
      'sceneId': 'test',
      'states': {
        's0': {'description': 'Start'},
      },
      'responses': {
        'empty': {'lines': []},
      },
    });

class PumpedGamePage {
  PumpedGamePage(this.testState, this.feedback);

  final AudioGamePageTestState testState;
  final RecordingFeedbackSoundService feedback;
}

Future<PumpedGamePage> _pumpGamePage(
  WidgetTester tester, {
  required SceneModel sceneModel,
}) async {
  final soundService = RecordingSoundService();
  final feedbackSoundService = RecordingFeedbackSoundService(soundService);
  await tester.pumpWidget(
    MaterialApp(
      home: AudioGamePage(
        gameState: SceneGameState(scene: 'test', sceneModel: sceneModel),
        audioService: MockAudioService(),
        soundService: soundService,
        ambienceService: AmbienceService(),
        stateSoundService: MockStateSoundService(),
        speechService: SpeechService(recognizer: FakeSpeechRecognizer()),
        feedbackSoundService: feedbackSoundService,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  final testState = tester.state<State<AudioGamePage>>(find.byType(AudioGamePage))
      as AudioGamePageTestState;
  return PumpedGamePage(testState, feedbackSoundService);
}

void main() {
  group('ready_to_speak feedback', () {
    testWidgets('_finishIntro plays FeedbackEvent.readyToSpeak', (tester) async {
      final result = await _pumpGamePage(
        tester,
        sceneModel: _sceneWithEmptyResponse(),
      );

      await result.testState.finishIntroForTesting();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        result.feedback.playedEvents,
        contains(FeedbackEvent.readyToSpeak),
      );
    });

    testWidgets('_playResponse end plays FeedbackEvent.readyToSpeak', (tester) async {
      final result = await _pumpGamePage(
        tester,
        sceneModel: _sceneWithEmptyResponse(),
      );

      await result.testState.playResponseForTesting('empty');
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        result.feedback.playedEvents,
        contains(FeedbackEvent.readyToSpeak),
      );
    });
  });
}
