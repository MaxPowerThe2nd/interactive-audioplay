import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/engine/scene_game_state.dart';
import 'package:audio_game/models/scene_model.dart';
import 'package:audio_game/services/ambience_service.dart';
import 'package:audio_game/services/audio_service.dart';
import 'package:audio_game/services/feedback_sound_service.dart';
import 'package:audio_game/services/sound_service.dart';
import 'package:audio_game/services/speech_service.dart';
import 'package:audio_game/services/state_sound_service.dart';
import 'package:audio_game/ui/game_screen.dart';

class RecordingSoundService implements SoundService {
  final List<String> playAndWaitCalls = [];

  @override
  Future<void> play(String file, {double? volume}) async {}

  @override
  Future<void> playAndWait(String file, {double? volume, int maxWaitMs = 30000}) async {
    playAndWaitCalls.add(file);
  }

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

class TrackingStateSoundService implements StateSoundService {
  final List<String> stateChanges = [];

  @override
  Future<void> onStateChange(String state, StateSoundConfig? config) async {
    stateChanges.add(state);
  }

  @override
  Future<void> stop() async {}
}

class RecordingAmbienceService extends AmbienceService {
  final List<String> startCalls = [];

  @override
  Future<void> start(
    String id,
    String file, {
    bool loop = true,
    double volume = 1.0,
  }) async {
    startCalls.add(id);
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

SceneModel _sceneModelWithStates() => SceneModel.fromJson({
      'sceneId': 'test',
      'states': {
        's0': {'description': 'Start'},
        's1': {'description': 'Next'},
      },
      'responses': {},
    });

Future<AudioGamePageTestState> _pumpGamePage(
  WidgetTester tester, {
  required SoundService soundService,
  StateSoundService? stateSoundService,
  AmbienceService? ambienceService,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: AudioGamePage(
        gameState: SceneGameState(scene: 'test', sceneModel: _sceneModelWithStates()),
        audioService: MockAudioService(),
        soundService: soundService,
        ambienceService: ambienceService ?? AmbienceService(),
        stateSoundService: stateSoundService ?? TrackingStateSoundService(),
        speechService: SpeechService(recognizer: FakeSpeechRecognizer()),
        feedbackSoundService: FeedbackSoundService(soundService),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return tester.state<State<AudioGamePage>>(find.byType(AudioGamePage))
      as AudioGamePageTestState;
}

void main() {
  tearDown(() {
    AudioGamePage.setDebugSkipDialogInstantlyForTests(null);
  });

  group('_skipResponse selective skip', () {
    testWidgets('LineType.state runs when _skipResponse is true', (tester) async {
      final stateSoundService = TrackingStateSoundService();
      final testState = await _pumpGamePage(
        tester,
        soundService: RecordingSoundService(),
        stateSoundService: stateSoundService,
      );
      testState.setSkipResponseForTesting(true);

      final renderFuture = testState.renderLineForTesting(
        ResponseLine(type: LineType.state, transition: 's1'),
      );
      await tester.pump(const Duration(milliseconds: 450));
      await renderFuture;

      expect(stateSoundService.stateChanges, ['s1']);
      expect(
        testState.historyTextsForTesting.any((t) => t.contains('Zustand → s1')),
        isTrue,
      );
    });

    testWidgets('LineType.dialog audio not played when _skipResponse is true',
        (tester) async {
      AudioGamePage.setDebugSkipDialogInstantlyForTests(false);
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setSkipResponseForTesting(true);

      await testState.renderLineForTesting(
        ResponseLine(
          type: LineType.dialog,
          speaker: 'held',
          text: 'Dialog text',
          audio: 'assets/scenes/test/dialog.mp3',
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));

      expect(soundService.playAndWaitCalls, isEmpty);
      expect(testState.historyTextsForTesting, contains('Dialog text'));
    });

    testWidgets('LineType.pause delay skipped when _skipResponse is true', (tester) async {
      final testState = await _pumpGamePage(
        tester,
        soundService: RecordingSoundService(),
      );
      testState.setSkipResponseForTesting(true);

      final sw = Stopwatch()..start();
      await testState.renderLineForTesting(
        ResponseLine(type: LineType.pause, durationMs: 2000),
      );
      await tester.pump(const Duration(milliseconds: 50));
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    testWidgets('LineType.sound runs when _skipResponse is true', (tester) async {
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setSkipResponseForTesting(true);

      final renderFuture = testState.renderLineForTesting(
        ResponseLine(
          type: LineType.sound,
          file: 'assets/sounds/sfx.mp3',
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await renderFuture;

      expect(soundService.playAndWaitCalls, ['assets/sounds/sfx.mp3']);
    });

    testWidgets('LineType.ambience_start runs when _skipResponse is true', (tester) async {
      final ambienceService = RecordingAmbienceService();
      final testState = await _pumpGamePage(
        tester,
        soundService: RecordingSoundService(),
        ambienceService: ambienceService,
      );
      testState.setSkipResponseForTesting(true);

      final renderFuture = testState.renderLineForTesting(
        ResponseLine(
          type: LineType.ambience_start,
          id: 'bg_loop',
          file: 'assets/scenes/test/ambience.mp3',
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await renderFuture;

      expect(ambienceService.startCalls, ['bg_loop']);
    });

    testWidgets('_skipResponse false keeps normal dialog audio flow', (tester) async {
      AudioGamePage.setDebugSkipDialogInstantlyForTests(false);
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setSkipResponseForTesting(false);

      final renderFuture = testState.renderLineForTesting(
        ResponseLine(
          type: LineType.dialog,
          speaker: 'held',
          text: 'Normal',
          audio: 'assets/scenes/test/dialog.mp3',
        ),
      );
      await tester.pump(const Duration(milliseconds: 550));
      await renderFuture;
      await tester.pump(const Duration(milliseconds: 60));

      expect(soundService.playAndWaitCalls, ['assets/scenes/test/dialog.mp3']);
    });
  });
}
