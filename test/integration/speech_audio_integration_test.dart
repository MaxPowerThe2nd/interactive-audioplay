import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/services/speech_service.dart';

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

void main() {
  group('SpeechService enabled gating', () {
    late FakeSpeechRecognizer recognizer;
    late SpeechService service;
    String? lastResult;

    setUp(() {
      recognizer = FakeSpeechRecognizer();
      service = SpeechService(recognizer: recognizer);
      service.onResult = (command) => lastResult = command;
      lastResult = 'unset';
    });

    test('enabled=false → onResult not called despite recognized word', () async {
      service.enabled = false;
      await service.startListening();
      recognizer.onWords?.call('witz erzählen', true);
      expect(lastResult, 'unset');
    });

    test('enabled=true → onResult is called', () async {
      service.enabled = true;
      await service.startListening();
      recognizer.onWords?.call('witz erzählen', true);
      expect(lastResult, 'Witz erzählen');
    });
  });

  group('Android audio configuration', () {
    test('main.dart AudioSession uses gainTransientMayDuck', () async {
      final mainDart = await File('lib/main.dart').readAsString();
      expect(mainDart, contains('AndroidAudioFocusGainType.gainTransientMayDuck'));
      expect(mainDart, contains('AVAudioSessionCategory.ambient'));
      expect(mainDart, contains('AndroidAudioContentType.music'));
      expect(mainDart, contains('AndroidAudioUsage.media'));
    });

    test('AndroidManifest contains required permissions', () async {
      final manifest =
          await File('android/app/src/main/AndroidManifest.xml').readAsString();
      expect(manifest, contains('android.permission.RECORD_AUDIO'));
      expect(manifest, contains('android.permission.WAKE_LOCK'));
      expect(manifest, contains('android.permission.FOREGROUND_SERVICE'));
    });

    test('game_screen uses enabled flag without extra start/stop during dialog', () async {
      final gameScreen = await File('lib/ui/game_screen.dart').readAsString();
      expect(gameScreen, contains('widget.speechService.enabled = false'));
      expect(gameScreen, contains('widget.speechService.enabled = true'));
      final startCount = 'startListening()'.allMatches(gameScreen).length;
      final stopCount = 'stopListening()'.allMatches(gameScreen).length;
      expect(startCount, greaterThanOrEqualTo(2));
      expect(stopCount, 0);
    });
  });
}
