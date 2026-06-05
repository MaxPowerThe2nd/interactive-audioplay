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

class TrackingSpeechService extends SpeechService {
  TrackingSpeechService() : super(recognizer: FakeSpeechRecognizer());

  int startListeningCalls = 0;

  @override
  Future<void> startListening() async {
    startListeningCalls++;
    return super.startListening();
  }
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

SceneModel _minimalSceneModel() => SceneModel.fromJson({
      'sceneId': 'test',
      'states': {
        's0': {'description': 'Start'},
      },
      'responses': {},
    });

SceneModel _sceneWithLongIntroDelay() => SceneModel.fromJson({
      'sceneId': 'test',
      'states': {
        's0': {'description': 'Start'},
      },
      'responses': {},
      'intro': {
        'delayMs': 10000,
        'lines': [],
      },
    });

class PumpedGamePage {
  PumpedGamePage(this.testState, this.speech);

  final AudioGamePageTestState testState;
  final TrackingSpeechService speech;
}

Future<PumpedGamePage> _pumpGamePage(
  WidgetTester tester, {
  required SceneModel sceneModel,
  required TrackingSpeechService speechService,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AudioGamePage(
        gameState: SceneGameState(scene: 'test', sceneModel: sceneModel),
        audioService: MockAudioService(),
        soundService: RecordingSoundService(),
        ambienceService: AmbienceService(),
        stateSoundService: MockStateSoundService(),
        speechService: speechService,
        feedbackSoundService: FeedbackSoundService(RecordingSoundService()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  final testState = tester.state<State<AudioGamePage>>(find.byType(AudioGamePage))
      as AudioGamePageTestState;
  return PumpedGamePage(testState, speechService);
}

void main() {
  group('speechService.enabled lifecycle', () {
    testWidgets('after initialize() in initState enabled is false', (tester) async {
      final speechService = TrackingSpeechService();
      await _pumpGamePage(
        tester,
        sceneModel: _minimalSceneModel(),
        speechService: speechService,
      );

      expect(speechService.enabled, isFalse);
    });

    testWidgets('startListening is called after initialize in initState', (tester) async {
      final speechService = TrackingSpeechService();
      await _pumpGamePage(
        tester,
        sceneModel: _minimalSceneModel(),
        speechService: speechService,
      );

      expect(speechService.startListeningCalls, 1);
    });

    testWidgets('after _finishIntro enabled is true', (tester) async {
      final speechService = TrackingSpeechService();
      final result = await _pumpGamePage(
        tester,
        sceneModel: _minimalSceneModel(),
        speechService: speechService,
      );

      await result.testState.finishIntroForTesting();
      await tester.pump(const Duration(milliseconds: 50));

      expect(result.speech.enabled, isTrue);
    });

    testWidgets('during _playIntroSequence enabled is false', (tester) async {
      final speechService = TrackingSpeechService();
      final result = await _pumpGamePage(
        tester,
        sceneModel: _sceneWithLongIntroDelay(),
        speechService: speechService,
      );

      final introFuture = result.testState.playIntroSequenceForTesting();
      await tester.pump();
      expect(result.speech.enabled, isFalse);

      await introFuture.timeout(
        const Duration(milliseconds: 100),
        onTimeout: () {},
      );
    });
  });
}
