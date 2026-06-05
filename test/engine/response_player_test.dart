import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/engine/game_state.dart';
import 'package:audio_game/engine/response_player.dart';
import 'package:audio_game/models/scene_model.dart';
import 'package:audio_game/services/audio_service.dart';
import 'package:audio_game/services/sound_service.dart';
import 'package:audio_game/services/ambience_service.dart';
import 'package:audio_game/services/state_sound_service.dart';

class MockAudioService implements AudioService {
  List<ResponseLine> playedLines = [];

  @override
  Future<void> play(String responseId) async {}

  @override
  Future<void> playLine(ResponseLine line) async {
    playedLines.add(line);
  }
}

class SoundCall {
  final String file;
  final double? volume;
  SoundCall(this.file, this.volume);
}

class MockSoundService implements SoundService {
  List<SoundCall> playedSounds = [];

  @override
  Future<void> play(String file, {double? volume}) async {
    playedSounds.add(SoundCall(file, volume));
  }

  @override
  Future<void> playAndWait(String file, {double? volume, int maxWaitMs = 30000}) async {
    playedSounds.add(SoundCall(file, volume));
  }

  @override
  Future<void> stop() async {}

  @override
  void dispose() {}
}

class AmbienceCall {
  final String file;
  final double? volume;
  AmbienceCall(this.file, this.volume);
}

class MockAmbienceService implements AmbienceService {
  List<AmbienceCall> triggeredAmbience = [];

  @override
  Future<void> startLoop(String id, String file, {double volume = 1.0}) async {
    triggeredAmbience.add(AmbienceCall(file, volume));
  }

  @override
  Future<void> startRandom(String id, String file, {required int minMs, required int maxMs, double volume = 1.0}) async {
    triggeredAmbience.add(AmbienceCall(file, volume));
  }

  @override
  Future<void> start(String id, String file, {bool loop = true, double volume = 1.0}) async {}

  @override
  Future<void> fadeOut(String id, {int durationMs = 1500}) async {}

  @override
  Future<void> fadeIn(String id, {int durationMs = 1500, double targetVolume = 0.3}) async {}

  @override
  void stop(String id) {}

  @override
  void stopAll() {}

  @override
  Future<void> fadeOutMusic({int durationMs = 1500}) async {}

  @override
  Future<void> fadeInMusic({int durationMs = 1500, double targetVolume = 0.3}) async {}

  @override
  void dispose() {}
}

class StateCall {
  final String state;
  final StateSoundConfig? config;
  StateCall(this.state, this.config);
}

class MockStateSoundService implements StateSoundService {
  List<StateCall> stateChanges = [];

  @override
  Future<void> onStateChange(String state, StateSoundConfig? config) async {
    stateChanges.add(StateCall(state, config));
  }

  @override
  Future<void> stop() async {}
}

class MockGameStateManager extends GameStateManager {
  List<String> stateTransitions = [];

  @override
  void setState(String stateName) {
    stateTransitions.add(stateName);
    super.setState(stateName);
  }
}

void main() {
  group('ResponsePlayer', () {
    late MockAudioService audioService;
    late MockSoundService soundService;
    late MockAmbienceService ambienceService;
    late MockStateSoundService stateSoundService;
    late MockGameStateManager stateManager;
    late SceneModel sceneModel;
    late ResponsePlayer player;

    setUp(() {
      audioService = MockAudioService();
      soundService = MockSoundService();
      ambienceService = MockAmbienceService();
      stateSoundService = MockStateSoundService();
      stateManager = MockGameStateManager();
      
      // Create minimal SceneModel for testing
      sceneModel = SceneModel(
        sceneId: 'test_scene',
        states: {
          's0': SceneState(description: ''),
          's1': SceneState(description: ''),
        },
        responses: {},
        stateSounds: {
          's0': null,
          's1': null,
        },
      );

      player = ResponsePlayer(
        audioService: audioService,
        soundService: soundService,
        ambienceService: ambienceService,
        stateSoundService: stateSoundService,
        sceneModel: sceneModel,
        stateManager: stateManager,
      );
    });

    test('dialog LineType delegates to AudioService.playLine()', () async {
      final line = ResponseLine(
        type: LineType.dialog,
        speaker: 'Hero',
        text: 'Hello',
        audio: '',
      );
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      expect(audioService.playedLines.length, 1);
      expect(audioService.playedLines[0].speaker, 'Hero');
    });

    test('dialog LineType with audio file delegates to SoundService.play()', () async {
      final line = ResponseLine(
        type: LineType.dialog,
        speaker: 'Hero',
        text: 'Hello',
        audio: 'audio/dialog_hello.mp3',
        volume: 0.7,
      );
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      expect(audioService.playedLines, isEmpty);
      expect(soundService.playedSounds.length, 1);
      expect(soundService.playedSounds[0].file, 'audio/dialog_hello.mp3');
      expect(soundService.playedSounds[0].volume, 0.7);
    });

    test('sound LineType delegates to SoundService.play()', () async {
      final line = ResponseLine(
        type: LineType.sound,
        file: 'sound.mp3',
        volume: 0.8,
      );
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      expect(soundService.playedSounds.length, 1);
      expect(soundService.playedSounds[0].file, 'sound.mp3');
      expect(soundService.playedSounds[0].volume, 0.8);
    });

    test('state LineType calls GameStateManager.setState() and StateSoundService.onStateChange()', () async {
      final line = ResponseLine(
        type: LineType.state,
        transition: 's1',
      );
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      expect(stateManager.stateTransitions, contains('s1'));
      expect(stateManager.currentState, GameState.s1);
      expect(stateSoundService.stateChanges.length, 1);
      expect(stateSoundService.stateChanges[0].state, 's1');
      expect(stateSoundService.stateChanges[0].config, isNull);
    });

    test('pause LineType awaits Future.delayed()', () async {
      final stopwatch = Stopwatch()..start();

      final line = ResponseLine(
        type: LineType.pause,
        durationMs: 100,
      );
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      stopwatch.stop();
      expect(stopwatch.elapsedMilliseconds >= 100, true);
    });

    test('lines execute sequentially in order', () async {
      final lines = [
        ResponseLine(type: LineType.dialog, speaker: 'Hero', text: 'First'),
        ResponseLine(type: LineType.sound, file: 'sound.mp3'),
        ResponseLine(type: LineType.dialog, speaker: 'Guard', text: 'Second'),
      ];
      final response = SceneResponse(lines: lines);

      await player.play(response);

      expect(audioService.playedLines.length, 2);
      expect(audioService.playedLines[0].text, 'First');
      expect(audioService.playedLines[1].text, 'Second');
      expect(soundService.playedSounds.length, 1);
    });

    test('sound with null file is skipped', () async {
      final line = ResponseLine(type: LineType.sound, file: null);
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      expect(soundService.playedSounds.isEmpty, true);
    });

    test('state with null transition is skipped', () async {
      final line = ResponseLine(type: LineType.state, transition: null);
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      expect(stateManager.stateTransitions.isEmpty, true);
    });

    test('pause with zero duration is skipped', () async {
      final stopwatch = Stopwatch()..start();

      final line = ResponseLine(type: LineType.pause, durationMs: 0);
      final response = SceneResponse(lines: [line]);

      await player.play(response);

      stopwatch.stop();
      expect(stopwatch.elapsedMilliseconds < 50, true);
    });
  });
}
