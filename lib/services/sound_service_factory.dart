import 'package:flutter/foundation.dart' show kIsWeb;
import 'native_sound_service.dart';
import 'sound_service.dart';
import 'web_sound_service.dart';

SoundService createSoundService() {
  return kIsWeb ? WebSoundService() : NativeSoundService();
}
