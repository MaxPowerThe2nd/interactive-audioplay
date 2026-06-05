import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const modelPath = 'assets/models/vosk-model-small-de-0.15';
  late String pubspecContents;

  setUpAll(() async {
    pubspecContents = await File('pubspec.yaml').readAsString();
  });

  test('assets/models/vosk-model-small-de-0.15/ exists', () {
    final modelDir = Directory(modelPath);
    expect(modelDir.existsSync(), isTrue, reason: 'Expected Vosk model at $modelPath');
    expect(
      File('$modelPath/am/final.mdl').existsSync() ||
          File('$modelPath/conf/model.conf').existsSync(),
      isTrue,
      reason: 'Model directory should contain Vosk model files',
    );
  });

  test('pubspec.yaml contains vosk_flutter_fixed', () {
    expect(pubspecContents, contains('vosk_flutter_fixed:'));
  });

  test('pubspec.yaml contains no speech_to_text dependency', () {
    final hasSpeechToTextDep = RegExp(
      r'^\s*speech_to_text\s*:',
      multiLine: true,
    ).hasMatch(pubspecContents);
    expect(hasSpeechToTextDep, isFalse);
  });
}
