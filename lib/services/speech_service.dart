import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:vosk_flutter_fixed/vosk_flutter.dart' as vosk;

typedef SpeechResultCallback = void Function(String? command);

typedef SpeechRawResultCallback = void Function(String? command);

String? matchVoiceCommand(String input) {
  final normalized = input.toLowerCase().trim();
  if (normalized.isEmpty) return null;
  if (normalized.contains('witz erzählen') || normalized.contains('witz')) {
    return 'Witz erzählen';
  }
  if (normalized.contains('singen') || normalized.contains('sing')) {
    return 'Singen';
  }
  if (normalized.contains('drohen') || normalized.contains('threaten')) {
    return 'Drohen';
  }
  if (normalized.contains('weiter')) {
    return 'Weiter';
  }
  return null;
}

/// Parses Vosk JSON (`text` = final, `partial` = partial). Returns false if empty.
@visibleForTesting
bool parseVoskRecognitionJson(
  String json,
  void Function(String recognizedWords, bool isFinal) onResult,
) {
  try {
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    final isFinal = decoded.containsKey('text');
    final text = (decoded['text'] ?? decoded['partial']) as String?;
    if (text == null || text.trim().isEmpty) {
      return false;
    }
    onResult(text, isFinal);
    return true;
  } catch (_) {
    return false;
  }
}

abstract class SpeechRecognizer {
  Future<bool> initialize();
  Future<void> listen({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function() onDone,
  });
  void stop();
}

@visibleForTesting
abstract class VoskRecognizerPlatform {
  Future<bool> initializeModel();
  Future<void> startListening({
    required void Function(String json) onJson,
  });
  Future<void> stopListening();
}

/// Injectable Vosk [SpeechService] bindings for unit tests (stream subscribe order).
@visibleForTesting
class VoskSpeechServiceBindings {
  const VoskSpeechServiceBindings({
    required this.onResult,
    required this.onPartial,
    required this.start,
    this.stop,
  });

  final Stream<String> Function() onResult;
  final Stream<String> Function() onPartial;
  final Future<void> Function() start;
  final Future<void> Function()? stop;
}

class LiveVoskRecognizerPlatform implements VoskRecognizerPlatform {
  LiveVoskRecognizerPlatform({
    vosk.VoskFlutterPlugin? plugin,
    this.modelAssetPrefix = 'assets/models/vosk-model-small-de-0.15',
    this.sampleRate = 16000,
    @visibleForTesting this.speechBindings,
  }) : _plugin = speechBindings != null
            ? plugin
            : (plugin ?? vosk.VoskFlutterPlugin.instance());

  final vosk.VoskFlutterPlugin? _plugin;
  final String modelAssetPrefix;
  final int sampleRate;

  @visibleForTesting
  final VoskSpeechServiceBindings? speechBindings;

  vosk.Model? _model;
  vosk.Recognizer? _recognizer;
  vosk.SpeechService? _speechService;
  StreamSubscription<String>? _resultSubscription;
  StreamSubscription<String>? _partialSubscription;

  @override
  Future<bool> initializeModel() async {
    try {
      final modelPath = await _ensureModelOnDisk();
      _model = await _plugin!.createModel(modelPath);
      _recognizer = await _plugin!.createRecognizer(
        model: _model!,
        sampleRate: sampleRate,
      );
      _speechService = await _plugin!.initSpeechService(_recognizer!);
      return true;
    } catch (e) {
      print('[Vosk] initialize failed: $e');
      return false;
    }
  }

  Future<String> _ensureModelOnDisk() async {
    const modelName = 'vosk-model-small-de-0.15';
    final documentsDir = await getApplicationDocumentsDirectory();
    final targetDir = Directory(p.join(documentsDir.path, modelName));
    if (await targetDir.exists()) {
      return targetDir.path;
    }

    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assetKeys = manifest
        .listAssets()
        .where((key) => key.startsWith('$modelAssetPrefix/'))
        .toList();

    if (assetKeys.isEmpty) {
      throw StateError('No Vosk model assets found under $modelAssetPrefix/');
    }

    await targetDir.create(recursive: true);
    for (final assetKey in assetKeys) {
      final relativePath = assetKey.substring(modelAssetPrefix.length + 1);
      final file = File(p.join(targetDir.path, relativePath));
      await file.parent.create(recursive: true);
      final bytes = await rootBundle.load(assetKey);
      await file.writeAsBytes(bytes.buffer.asUint8List());
    }

    return targetDir.path;
  }

  @override
  Future<void> startListening({
    required void Function(String json) onJson,
  }) async {
    final bindings = speechBindings;
    if (bindings != null) {
      _resultSubscription = bindings.onResult().listen(onJson);
      _partialSubscription = bindings.onPartial().listen(onJson);
      await bindings.start();
      return;
    }
    if (_speechService == null) return;
    _resultSubscription = _speechService!.onResult().listen(onJson);
    _partialSubscription = _speechService!.onPartial().listen(onJson);
    await _speechService!.start();
  }

  @override
  Future<void> stopListening() async {
    await _resultSubscription?.cancel();
    await _partialSubscription?.cancel();
    _resultSubscription = null;
    _partialSubscription = null;
    final bindings = speechBindings;
    if (bindings?.stop != null) {
      await bindings!.stop!();
      return;
    }
    await _speechService?.stop();
  }
}

class VoskRecognizer implements SpeechRecognizer {
  VoskRecognizer({VoskRecognizerPlatform? platform})
      : _platform = platform ?? LiveVoskRecognizerPlatform();

  final VoskRecognizerPlatform _platform;
  bool _initialized = false;
  bool _listening = false;
  StreamSubscription<void>? _listenActiveMarker;

  @override
  Future<bool> initialize() async {
    final ok = await _platform.initializeModel();
    if (ok) {
      _initialized = true;
      print('[Vosk] initialized successfully');
    }
    return ok;
  }

  @override
  Future<void> listen({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function() onDone,
  }) async {
    if (!_initialized || _listening) return;
    _listening = true;
    print('[Vosk] listen started');
    await _platform.startListening(
      onJson: (json) => parseVoskRecognitionJson(json, onResult),
    );
    _listenActiveMarker = const Stream<void>.empty().listen((_) {});
  }

  @override
  void stop() {
    if (!_listening) return;
    _listenActiveMarker?.cancel();
    _listenActiveMarker = null;
    _listening = false;
    unawaited(_platform.stopListening());
  }
}

class SpeechService {
  SpeechService({SpeechRecognizer? recognizer})
      : _recognizer = recognizer ?? VoskRecognizer();

  final SpeechRecognizer _recognizer;
  bool _listening = false;

  bool enabled = false;

  SpeechResultCallback? onResult;

  /// Invoked for every recognized command, regardless of [enabled].
  SpeechRawResultCallback? onRawResult;

  Future<bool> initialize() => _recognizer.initialize();

  Future<void> startListening() async {
    print('[SpeechService] startListening called, enabled=$enabled _listening=$_listening');
    if (_listening) return;
    _listening = true;
    await _recognizer.listen(
      onResult: _handleRecognizedWords,
      onDone: _handleListenDone,
    );
  }

  void stopListening() {
    if (!_listening) return;
    _recognizer.stop();
    _listening = false;
  }

  void _handleRecognizedWords(String words, bool isFinal) {
    print('[SpeechService] onResult: words="$words" isFinal=$isFinal enabled=$enabled');
    final command = matchVoiceCommand(words);
    if (command != null) {
      onRawResult?.call(command);
    } else if (isFinal) {
      onRawResult?.call(null);
    }
    if (!enabled) return;
    if (command != null) {
      onResult?.call(command);
      return;
    }
    if (!isFinal) return;
    onResult?.call(null);
  }

  void _handleListenDone() {
    if (!_listening) return;
    _listening = false;
    if (!enabled) return;
  }

  void dispose() {
    enabled = false;
    stopListening();
  }
}
