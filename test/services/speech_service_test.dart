import 'package:flutter_test/flutter_test.dart';
import 'package:audio_game/services/speech_service.dart';

class FakeSpeechRecognizer implements SpeechRecognizer {
  bool initializeCalled = false;
  bool listenCalled = false;
  bool stopCalled = false;
  void Function(String words, bool isFinal)? onWords;
  void Function()? onListenDone;

  @override
  Future<bool> initialize() async {
    initializeCalled = true;
    return true;
  }

  @override
  Future<void> listen({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function() onDone,
  }) async {
    listenCalled = true;
    onWords = onResult;
    onListenDone = onDone;
  }

  @override
  void stop() {
    stopCalled = true;
  }
}

void main() {
  group('matchVoiceCommand', () {
    test('"witz" maps to Witz erzählen', () {
      expect(matchVoiceCommand('witz'), 'Witz erzählen');
    });

    test('"witz erzählen" maps to Witz erzählen', () {
      expect(matchVoiceCommand('witz erzählen'), 'Witz erzählen');
    });

    test('"erzähl einen witz" maps to Witz erzählen', () {
      expect(matchVoiceCommand('erzähl einen witz'), 'Witz erzählen');
    });

    test('"singen" maps to Singen', () {
      expect(matchVoiceCommand('singen'), 'Singen');
    });

    test('"sing" maps to Singen', () {
      expect(matchVoiceCommand('sing'), 'Singen');
    });

    test('"drohen" maps to Drohen', () {
      expect(matchVoiceCommand('drohen'), 'Drohen');
    });

    test('"threaten" maps to Drohen', () {
      expect(matchVoiceCommand('threaten'), 'Drohen');
    });

    test('"weiter" maps to Weiter', () {
      expect(matchVoiceCommand('weiter'), 'Weiter');
    });

    test('unrecognized text returns null', () {
      expect(matchVoiceCommand('hallo welt'), isNull);
    });

    test('empty text returns null', () {
      expect(matchVoiceCommand(''), isNull);
    });

    test('matching is case-insensitive', () {
      expect(matchVoiceCommand('WITZ'), 'Witz erzählen');
      expect(matchVoiceCommand('WEITER'), 'Weiter');
    });
  });

  group('SpeechService', () {
    late FakeSpeechRecognizer recognizer;
    late SpeechService service;
    String? lastResult;

    setUp(() {
      recognizer = FakeSpeechRecognizer();
      service = SpeechService(recognizer: recognizer);
      service.onResult = (command) => lastResult = command;
      lastResult = 'unset';
    });

    test('startListening starts recognizer regardless of enabled', () async {
      service.enabled = false;
      await service.startListening();
      expect(recognizer.listenCalled, isTrue);
    });

    test('startListening starts recognizer when enabled', () async {
      service.enabled = true;
      await service.startListening();
      expect(recognizer.listenCalled, isTrue);
    });

    test('stopListening stops recognizer', () async {
      service.enabled = true;
      await service.startListening();
      service.stopListening();
      expect(recognizer.stopCalled, isTrue);
    });

    test('recognized text invokes onResult with matched command on stop', () async {
      service.enabled = true;
      await service.startListening();
      recognizer.onWords?.call('bitte singen', true);
      service.stopListening();
      expect(lastResult, 'Singen');
    });

    test('unrecognized text invokes onResult with null on stop', () async {
      service.enabled = true;
      await service.startListening();
      recognizer.onWords?.call('irgendwas', true);
      service.stopListening();
      expect(lastResult, isNull);
    });

    test('does not invoke onResult when disabled', () async {
      service.enabled = false;
      await service.startListening();
      recognizer.onWords?.call('weiter', true);
      expect(lastResult, 'unset');
    });

    test('onRawResult invoked when enabled=false and word recognized', () async {
      String? rawResult;
      service.enabled = false;
      service.onRawResult = (command) => rawResult = command;
      await service.startListening();
      recognizer.onWords?.call('weiter', true);
      expect(rawResult, 'Weiter');
      expect(lastResult, 'unset');
    });

    test('onResult invoked when enabled=true and word recognized', () async {
      service.enabled = true;
      await service.startListening();
      recognizer.onWords?.call('singen', true);
      expect(lastResult, 'Singen');
    });

    test('initialize delegates to recognizer', () async {
      final ok = await service.initialize();
      expect(recognizer.initializeCalled, isTrue);
      expect(ok, isTrue);
    });
  });
}
