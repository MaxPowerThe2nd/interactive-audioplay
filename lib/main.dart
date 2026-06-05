import 'dart:convert';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'engine/scene_game_state.dart';
import 'models/scene_model.dart';
import 'services/tts_audio_service.dart';
import 'services/ambience_service.dart';
import 'services/state_sound_service_impl.dart';
import 'services/speech_service.dart';
import 'services/feedback_sound_service.dart';
import 'services/sound_service.dart';
import 'services/sound_service_factory.dart';
import 'ui/game_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await WakelockPlus.enable();

  final session = await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration(
    avAudioSessionCategory: AVAudioSessionCategory.ambient,
    avAudioSessionMode: AVAudioSessionMode.defaultMode,
    avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.mixWithOthers,
    androidAudioAttributes: AndroidAudioAttributes(
      contentType: AndroidAudioContentType.music,
      usage: AndroidAudioUsage.media,
    ),
    androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
    androidWillPauseWhenDucked: false,
  ));

  final rawJson = await rootBundle.loadString('assets/scenes/schiff_unterdeck/schiff_unterdeck.json');
  final jsonMap = jsonDecode(rawJson) as Map<String, dynamic>;
  final sceneModel = SceneModel.fromJson(jsonMap);

  final gameState = SceneGameState(
    scene: sceneModel.sceneId,
    sceneModel: sceneModel,
  );

  final audioService = TtsAudioService(sceneModel);
  final soundService = createSoundService();
  final ambienceService = AmbienceService();
  final stateSoundService = StateSoundServiceImpl();
  final speechService = SpeechService();
  final feedbackSoundService = FeedbackSoundService(createSoundService());
  runApp(AudioGameApp(
    gameState: gameState,
    audioService: audioService,
    soundService: soundService,
    ambienceService: ambienceService,
    stateSoundService: stateSoundService,
    speechService: speechService,
    feedbackSoundService: feedbackSoundService,
  ));
}

class AudioGameApp extends StatelessWidget {
  final SceneGameState gameState;
  final TtsAudioService audioService;
  final SoundService soundService;
  final AmbienceService ambienceService;
  final StateSoundServiceImpl stateSoundService;
  final SpeechService speechService;
  final FeedbackSoundService feedbackSoundService;

  const AudioGameApp({
    super.key,
    required this.gameState,
    required this.audioService,
    required this.soundService,
    required this.ambienceService,
    required this.stateSoundService,
    required this.speechService,
    required this.feedbackSoundService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Audio Textadventure',
      theme: ThemeData.dark(),
      home: AudioGamePage(
        gameState: gameState,
        audioService: audioService,
        soundService: soundService,
        ambienceService: ambienceService,
        stateSoundService: stateSoundService,
        speechService: speechService,
        feedbackSoundService: feedbackSoundService,
      ),
    );
  }
}
