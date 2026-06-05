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
  final List<String> playCalls = [];
  final List<String> playAndWaitCalls = [];
  int stopCalls = 0;

  @override
  Future<void> play(String file, {double? volume}) async {
    playCalls.add(file);
  }

  @override
  Future<void> playAndWait(String file, {double? volume, int maxWaitMs = 30000}) async {
    playAndWaitCalls.add(file);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  void dispose() {}
}

class FailingSpeechRecognizer implements SpeechRecognizer {
  @override
  Future<bool> initialize() async => false;

  @override
  Future<void> listen({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function() onDone,
  }) async {}

  @override
  void stop() {}
}

class FakeSpeechRecognizer implements SpeechRecognizer {
  void Function(String words, bool isFinal)? onWords;

  @override
  Future<bool> initialize() async => true;

  @override
  Future<void> listen({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function() onDone,
  }) async {
    onWords = onResult;
  }

  @override
  void stop() {}
}

class TrackingSpeechService extends SpeechService {
  TrackingSpeechService({SpeechRecognizer? recognizer})
      : super(recognizer: recognizer ?? FakeSpeechRecognizer());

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
        's0': {'description': 'Test'},
      },
      'responses': {},
    });

Future<AudioGamePageTestState> _pumpGamePage(
  WidgetTester tester, {
  required SoundService soundService,
  SpeechRecognizer? speechRecognizer,
  SpeechService? speechService,
}) async {
  final sceneModel = _minimalSceneModel();
  await tester.pumpWidget(
    MaterialApp(
      home: AudioGamePage(
        gameState: SceneGameState(scene: 'test', sceneModel: sceneModel),
        audioService: MockAudioService(),
        soundService: soundService,
        ambienceService: AmbienceService(),
        stateSoundService: MockStateSoundService(),
        speechService: speechService ??
            SpeechService(
              recognizer: speechRecognizer ?? FakeSpeechRecognizer(),
            ),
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

  group('_finishIntro speech', () {
    testWidgets(
      'after finishIntro enabled is true and startListening was called',
      (tester) async {
        final speechService = TrackingSpeechService();
        final testState = await _pumpGamePage(
          tester,
          soundService: RecordingSoundService(),
          speechService: speechService,
        );
        final callsAfterInit = speechService.startListeningCalls;

        await testState.finishIntroForTesting();
        await tester.pump(const Duration(milliseconds: 50));

        expect(speechService.enabled, isTrue);
        expect(speechService.startListeningCalls, callsAfterInit + 1);
      },
    );
  });

  group('onRawResult Weiter during dialog', () {
    testWidgets(
      'enabled=false and weiter recognized skips known dialog',
      (tester) async {
        final recognizer = FakeSpeechRecognizer();
        final speechService = SpeechService(recognizer: recognizer);
        final testState = await _pumpGamePage(
          tester,
          soundService: RecordingSoundService(),
          speechService: speechService,
        );
        testState.setIntroRunningForTesting(false);
        testState.setBusyForTesting(true);
        testState.setCurrentResponseKnownForTesting(true);
        speechService.enabled = false;
        await speechService.startListening();
        recognizer.onWords?.call('weiter', true);
        await tester.pump();

        expect(testState.skipResponseForTesting, isTrue);
        expect(testState.statusTextForTesting, contains('übersprungen'));
      },
    );
  });

  group('speech initialize failure', () {
    testWidgets(
      'initialize() == false → history error and status Mikrofon nicht verfügbar',
      (tester) async {
        final testState = await _pumpGamePage(
          tester,
          soundService: RecordingSoundService(),
          speechRecognizer: FailingSpeechRecognizer(),
        );

        expect(
          testState.historyTextsForTesting,
          contains('[Fehler] Spracherkennung konnte nicht gestartet werden.'),
        );
        expect(testState.statusTextForTesting, 'Mikrofon nicht verfügbar');
      },
    );
  });

  group('_currentButtons', () {
    testWidgets(
      '_debugSkipDialogInstantly = true + _isBusy = true → contains Weiter',
      (tester) async {
        AudioGamePage.setDebugSkipDialogInstantlyForTests(true);
        final testState = await _pumpGamePage(tester, soundService: RecordingSoundService());
        testState.setIntroRunningForTesting(false);
        testState.setBusyForTesting(true);
        testState.setCurrentResponseKnownForTesting(false);

        expect(testState.currentButtonsForTesting, contains('Weiter'));
      },
    );

    testWidgets(
      '_debugSkipDialogInstantly = false + _isBusy = true + _currentResponseKnown = false → no Weiter',
      (tester) async {
        AudioGamePage.setDebugSkipDialogInstantlyForTests(false);
        final testState = await _pumpGamePage(tester, soundService: RecordingSoundService());
        testState.setIntroRunningForTesting(false);
        testState.setBusyForTesting(true);
        testState.setCurrentResponseKnownForTesting(false);

        expect(testState.currentButtonsForTesting, isNot(contains('Weiter')));
      },
    );
  });

  group('skip calls soundService.stop()', () {
    testWidgets('Intro-Skip calls stop when _skipResponse set', (tester) async {
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setIntroRunningForTesting(true);

      await testState.handleCommandForTesting('Weiter');
      await tester.pump();

      expect(testState.skipResponseForTesting, isTrue);
      expect(soundService.stopCalls, 1);
    });

    testWidgets('Dialog-Skip calls stop when _skipResponse set', (tester) async {
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setIntroRunningForTesting(false);
      testState.setBusyForTesting(true);
      testState.setCurrentResponseKnownForTesting(true);

      await testState.handleCommandForTesting('Weiter');
      await tester.pump();

      expect(testState.skipResponseForTesting, isTrue);
      expect(soundService.stopCalls, 1);
    });
  });

  group('_renderLine skip delays', () {
    testWidgets('LineType.dialog with _skipResponse skips 2s delay', (tester) async {
      AudioGamePage.setDebugSkipDialogInstantlyForTests(false);
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setSkipResponseForTesting(true);

      final sw = Stopwatch()..start();
      await testState.renderLineForTesting(
        ResponseLine(
          type: LineType.dialog,
          speaker: 'held',
          text: 'Test',
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(1500));
      expect(soundService.playAndWaitCalls, isEmpty);
    });

    testWidgets('LineType.pause with _skipResponse skips delay', (tester) async {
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

    testWidgets('LineType.sound with _skipResponse still runs playAndWait', (tester) async {
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);
      testState.setSkipResponseForTesting(true);

      final renderFuture = testState.renderLineForTesting(
        ResponseLine(
          type: LineType.sound,
          file: 'assets/sounds/test.mp3',
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await renderFuture;
      await tester.pump(const Duration(milliseconds: 50));

      expect(soundService.playAndWaitCalls, ['assets/sounds/test.mp3']);
    });
  });

  group('_renderLine dialog audio', () {
    const audioPath = 'assets/scenes/test/dialog.mp3';
    final dialogLine = ResponseLine(
      type: LineType.dialog,
      speaker: 'held',
      text: 'Test',
      audio: audioPath,
    );

    testWidgets('_debugSkipDialogInstantly = true → play not playAndWait', (tester) async {
      AudioGamePage.setDebugSkipDialogInstantlyForTests(true);
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);

      await testState.renderLineForTesting(dialogLine);
      await tester.pump(const Duration(milliseconds: 60));

      expect(soundService.playCalls, [audioPath]);
      expect(soundService.playAndWaitCalls, isEmpty);
    });

    testWidgets('_debugSkipDialogInstantly = false → playAndWait not play', (tester) async {
      AudioGamePage.setDebugSkipDialogInstantlyForTests(false);
      final soundService = RecordingSoundService();
      final testState = await _pumpGamePage(tester, soundService: soundService);

      final renderFuture = testState.renderLineForTesting(dialogLine);
      await tester.pump(const Duration(seconds: 2));
      await renderFuture;
      await tester.pump(const Duration(milliseconds: 60));

      expect(soundService.playAndWaitCalls, [audioPath]);
      expect(soundService.playCalls, isEmpty);
    });
  });
}
