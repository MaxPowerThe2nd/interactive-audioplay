import 'package:flutter/foundation.dart';

enum AudioState { SPRECHEND, BEREIT, WARTEND }

class AudioStateManager extends ValueNotifier<AudioState> {
  AudioStateManager() : super(AudioState.BEREIT);

  void setSprechend() => value = AudioState.SPRECHEND;
  void setBereit() => value = AudioState.BEREIT;
  void setWartend() => value = AudioState.WARTEND;
}
