import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/models/scene_model.dart';

void main() {
  group('SceneModel', () {
    late SceneModel sceneModel;

    setUp(() async {
      final file = File('assets/scenes/schiff_unterdeck/schiff_unterdeck.json');
      final rawJson = await file.readAsString();
      final jsonMap = jsonDecode(rawJson) as Map<String, dynamic>;
      sceneModel = SceneModel.fromJson(jsonMap);
    });

    test('loads JSON correctly', () {
      expect(sceneModel.sceneId, 'schiff_unterdeck');
      expect(sceneModel.states.length, 4);
      expect(sceneModel.states['s0']?.description,
          'Wächter wach, Held gefesselt, Ausgangslage');
      expect(sceneModel.states['s3']?.description,
          'Wächter benommen, auf Pfütze ausgerutscht, Säbel am Boden — WIN');
      expect(sceneModel.responses.length, greaterThan(0));
      expect(sceneModel.responses.keys,
          containsAll(['s0_tellJoke', 's0_sing', 's0_threaten']));
    });

    test('returns SceneResponse by responseId with lines array', () {
      final response = sceneModel.responseFor('s0_tellJoke');

      expect(response, isNotNull);
      expect(response?.lines, isNotEmpty);
      expect(response?.lines.length, 4);
    });

    test('ResponseLine parses dialog type correctly', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [
              {'type': 'dialog', 'speaker': 'Hero', 'text': 'Hello', 'audio': 'audio/hello.mp3'}
            ]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.dialog);
      expect(line?.speaker, 'Hero');
      expect(line?.text, 'Hello');
      expect(line?.audio, 'audio/hello.mp3');
    });

    test('ResponseLine parses sound type correctly', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'sound', 'file': 'sound.mp3', 'volume': 0.8}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.sound);
      expect(line?.file, 'sound.mp3');
      expect(line?.volume, 0.8);
    });

    test('ResponseLine parses sfx type as sound', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'sfx', 'file': 'sfx.mp3', 'volume': 0.6}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.sound);
      expect(line?.file, 'sfx.mp3');
      expect(line?.volume, 0.6);
    });

    test('SceneModel parses intro data correctly', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {},
        'intro': {
          'ambience': [
            {
              'file': 'audio/ambience/sea_waves.mp3',
              'type': 'loop',
              'volume': 0.5
            }
          ],
          'delayMs': 500,
          'lines': [
            {
              'type': 'dialog',
              'speaker': 'Narrator',
              'text': 'Willkommen',
              'audio': 'audio/dialog_welcome.mp3'
            }
          ]
        }
      };

      final model = SceneModel.fromJson(json);

      expect(model.intro, isNotNull);
      expect(model.intro?.delayMs, 500);
      expect(model.intro?.ambience.length, 1);
      expect(model.intro?.ambience.first.file, 'audio/ambience/sea_waves.mp3');
      expect(model.intro?.ambience.first.type, StateSoundIntervalType.loop);
      expect(model.intro?.lines.length, 1);
      expect(model.intro?.lines.first.type, LineType.dialog);
      expect(model.intro?.lines.first.audio, 'audio/dialog_welcome.mp3');
    });

    test('ResponseLine parses state type with transition', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'state', 'transition': 's1'}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.state);
      expect(line?.transition, 's1');
    });

    test('ResponseLine parses pause type with durationMs', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'pause', 'durationMs': 1000}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.pause);
      expect(line?.durationMs, 1000);
    });

    test('ResponseLine parses ambience type', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'ambience', 'file': 'ambience.mp3', 'volume': 0.5}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.ambience);
      expect(line?.file, 'ambience.mp3');
      expect(line?.volume, 0.5);
    });

    test('ResponseLine defaults to dialog type for unknown type string', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'unknown_type', 'text': 'fallback'}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.type, LineType.dialog);
    });

    test('ResponseLine nullable fields default to null when missing', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {
            'lines': [{'type': 'dialog'}]
          }
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');
      final line = response?.lines.first;

      expect(line?.speaker, isNull);
      expect(line?.text, isNull);
      expect(line?.audio, isNull);
      expect(line?.file, isNull);
      expect(line?.transition, isNull);
      expect(line?.volume, isNull);
      expect(line?.durationMs, isNull);
    });

    test('SceneResponse defaults to empty lines array when missing', () {
      final json = {
        'sceneId': 'test_scene',
        'states': {'s0': {'description': 'test'}},
        'responses': {
          's0_test': {}
        }
      };
      final model = SceneModel.fromJson(json);
      final response = model.responseFor('s0_test');

      expect(response?.lines, isEmpty);
    });

    test('missing responseId returns null safely', () {
      final response = sceneModel.responseFor('non_existent_response');

      expect(response, isNull);
    });
  });
}
