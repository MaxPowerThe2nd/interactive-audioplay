import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/services/speech_service.dart';

class MockVoskRecognizerPlatform implements VoskRecognizerPlatform {
  bool initializeCalled = false;
  bool startListeningCalled = false;
  bool stopListeningCalled = false;
  void Function(String json)? onJson;
  final StreamController<String> jsonStream = StreamController<String>.broadcast();

  @override
  Future<bool> initializeModel() async {
    initializeCalled = true;
    return true;
  }

  @override
  Future<void> startListening({
    required void Function(String json) onJson,
  }) async {
    startListeningCalled = true;
    this.onJson = onJson;
    jsonStream.stream.listen(onJson);
  }

  @override
  Future<void> stopListening() async {
    stopListeningCalled = true;
    await jsonStream.close();
  }

  void emitJson(String json) => onJson?.call(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LiveVoskRecognizerPlatform.startListening', () {
    test('subscribes result and partial streams before start()', () async {
      final order = <String>[];
      final platform = LiveVoskRecognizerPlatform(
        speechBindings: VoskSpeechServiceBindings(
          onResult: () {
            order.add('subscribe_result');
            return const Stream<String>.empty();
          },
          onPartial: () {
            order.add('subscribe_partial');
            return const Stream<String>.empty();
          },
          start: () async {
            order.add('start');
          },
        ),
      );

      await platform.startListening(onJson: (_) {});

      expect(order, ['subscribe_result', 'subscribe_partial', 'start']);
    });
  });

  group('VoskRecognizer', () {
    late MockVoskRecognizerPlatform platform;
    late VoskRecognizer recognizer;

    setUp(() {
      platform = MockVoskRecognizerPlatform();
      recognizer = VoskRecognizer(platform: platform);
    });

    test('initialize() returns true when model loaded', () async {
      final ok = await recognizer.initialize();
      expect(ok, isTrue);
      expect(platform.initializeCalled, isTrue);
    });

    test('listen() subscribes on stream', () async {
      await recognizer.initialize();
      await recognizer.listen(
        onResult: (_, __) {},
        onDone: () {},
      );
      expect(platform.startListeningCalled, isTrue);
    });

    test('Vosk JSON {"text": "witz erzählen"} → onResult("witz erzählen", true)', () async {
      String? words;
      bool? isFinal;
      await recognizer.initialize();
      await recognizer.listen(
        onResult: (w, f) {
          words = w;
          isFinal = f;
        },
        onDone: () {},
      );
      platform.emitJson('{"text": "witz erzählen"}');
      expect(words, 'witz erzählen');
      expect(isFinal, isTrue);
    });

    test('Vosk JSON {"partial": "witz"} → onResult("witz", false)', () async {
      String? words;
      bool? isFinal;
      await recognizer.initialize();
      await recognizer.listen(
        onResult: (w, f) {
          words = w;
          isFinal = f;
        },
        onDone: () {},
      );
      platform.emitJson('{"partial": "witz"}');
      expect(words, 'witz');
      expect(isFinal, isFalse);
    });

    test('empty JSON {"text": ""} → onResult not called', () async {
      var called = false;
      await recognizer.initialize();
      await recognizer.listen(
        onResult: (_, __) => called = true,
        onDone: () {},
      );
      platform.emitJson('{"text": ""}');
      expect(called, isFalse);
    });

    test('stop() cancels subscription', () async {
      await recognizer.initialize();
      await recognizer.listen(
        onResult: (_, __) {},
        onDone: () {},
      );
      recognizer.stop();
      expect(platform.stopListeningCalled, isTrue);
    });
  });

  group('parseVoskRecognitionJson / matchVoiceCommand', () {
    test('matchVoiceCommand("witz erzählen") → "Witz erzählen"', () {
      expect(matchVoiceCommand('witz erzählen'), 'Witz erzählen');
    });

    test('matchVoiceCommand("singen") → "Singen"', () {
      expect(matchVoiceCommand('singen'), 'Singen');
    });

    test('matchVoiceCommand("drohen") → "Drohen"', () {
      expect(matchVoiceCommand('drohen'), 'Drohen');
    });

    test('matchVoiceCommand("weiter") → "Weiter"', () {
      expect(matchVoiceCommand('weiter'), 'Weiter');
    });

    test('matchVoiceCommand("unbekannt") → null', () {
      expect(matchVoiceCommand('unbekannt'), isNull);
    });
  });
}
