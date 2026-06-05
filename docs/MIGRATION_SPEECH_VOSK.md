# Migration: speech_to_text → Vosk (Dauerhaftes Offline-Speech-Recognition)

## Ziel
- Dauerhaftes Offline-Speech-Recognition ohne Timeout, ohne On/Off
- Parallele Audios (Ambience, SFX, Dialog) ohne gegenseitige Unterbrechung
- MIUI/Xiaomi-kompatibel
- TDD: Tests immer vor Implementierung
- Kein Internet erforderlich

---

## Abhängigkeiten

### pubspec.yaml
```yaml
dependencies:
  just_audio: ^0.9.x
  audio_session: ^0.1.x
  vosk_flutter: ^1.0.0        # Ersetzt speech_to_text
  # entfernen:
  # speech_to_text
```

### Vosk Modell
- Deutsches Modell herunterladen: https://alphacephei.com/vosk/models
- Empfohlen: vosk-model-small-de-0.15 (~45MB, schnell, ausreichend für Kommandos)
- Ablage: `assets/models/vosk-model-small-de-0.15/`
- In pubspec.yaml als Asset registrieren

---

## Phase 1 — Abhängigkeiten & Modell

**Agent Prompt:**
```
Du arbeitest an einem Flutter/Dart Audio-Textadventure-Projekt.

Aufgabe: Vosk einrichten als Ersatz für speech_to_text.

1. In pubspec.yaml:
   - `speech_to_text` entfernen
   - `vosk_flutter: ^1.0.0` unter dependencies hinzufügen
   - `assets/models/` unter flutter/assets registrieren

2. Lade das deutsche Vosk-Modell herunter:
   https://alphacephei.com/vosk/models → vosk-model-small-de-0.15
   Entpacken nach: assets/models/vosk-model-small-de-0.15/

3. flutter pub get ausführen

Tests in test/services/vosk_setup_test.dart:
- assets/models/vosk-model-small-de-0.15/ existiert
- pubspec.yaml enthält vosk_flutter
- pubspec.yaml enthält keinen Eintrag für speech_to_text

Alle Tests grün bevor du fertig bist.
```

---

## Phase 2 — VoskRecognizer

**Agent Prompt:**
```
Du arbeitest an lib/services/speech_service.dart in einem Flutter/Dart Audio-Textadventure-Projekt.

Aufgabe: SpeechToTextRecognizer durch VoskRecognizer ersetzen. SpeechService und matchVoiceCommand bleiben unverändert. Das SpeechRecognizer-Interface bleibt unverändert.

Implementiere VoskRecognizer:
- initialize(): Vosk-Modell laden aus 'assets/models/vosk-model-small-de-0.15', Recognizer mit sampleRate 16000 erstellen
- listen(): Stream subscriben, Vosk-JSON parsen (Felder "text" und "partial"), onResult aufrufen wenn Text nicht leer
- stop(): Subscription canceln, Recognizer stoppen
- Kein Timeout, kein Reconnect, kein pauseFor

_handleListenDone in SpeechService: Future.delayed und Reconnect-Loop entfernen. Nur noch enabled-Check.

Tests in test/services/vosk_recognizer_test.dart (Mocks verwenden):
- initialize() gibt true zurück wenn Modell geladen
- listen() subscribt auf Stream
- Vosk-JSON '{"text": "witz erzählen"}' → onResult("witz erzählen", true)
- Vosk-JSON '{"partial": "witz"}' → onResult("witz", false)
- Leeres JSON '{"text": ""}' → onResult wird nicht aufgerufen
- stop() cancelt Subscription
- matchVoiceCommand("witz erzählen") → "Witz erzählen"
- matchVoiceCommand("singen") → "Singen"
- matchVoiceCommand("drohen") → "Drohen"
- matchVoiceCommand("weiter") → "Weiter"
- matchVoiceCommand("unbekannt") → null

Alle Tests grün bevor du fertig bist.
```

---

## Phase 3 — NativeSoundService

**Agent Prompt:**
```
Du arbeitest an lib/services/native_sound_service.dart in einem Flutter/Dart Audio-Textadventure-Projekt.

Problem: Aktuell wird bei jedem play()-Call ein neuer AudioPlayer erstellt und der alte disposed. Das führt zu "Cannot complete a future with itself"-Crashes bei schnell aufeinanderfolgenden Calls.

Aufgabe: NativeSoundService komplett neu schreiben mit einem einzigen dauerhaften AudioPlayer.

Regeln:
- AudioPlayer einmal im Constructor erstellen, nie mehr dispose/new pro Call
- play(): stop() → setVolume() → setAudioSource() → play() — kein await auf play() selbst
- playAndWait(): stop() → setVolume() → setAudioSource() → play() → auf playerStateStream.firstWhere(ProcessingState.completed) warten mit timeout maxWaitMs
- dispose(): Player einmal disposen
- Dateinamen normalisieren: 'assets/' prefix wenn nicht vorhanden

Tests in test/services/native_sound_service_test.dart (MockAudioPlayer):
- play() ruft stop() vor setAudioSource() auf
- playAndWait() wartet auf ProcessingState.completed
- Zwei schnell aufeinanderfolgende play()-Calls werfen keine Exception
- dispose() ruft player.dispose() auf
- Dateiname ohne 'assets/' prefix wird korrekt normalisiert

Alle Tests grün bevor du fertig bist.
```

---

## Phase 4 — Android Config & Integration

**Agent Prompt:**
```
Du arbeitest an einem Flutter/Dart Audio-Textadventure-Projekt.

Aufgabe: Android-Konfiguration für stabiles paralleles Audio + Vosk.

1. In main.dart nach WidgetsFlutterBinding.ensureInitialized():
   AudioSession konfigurieren:
   - avAudioSessionCategory: ambient
   - androidAudioAttributes: contentType music, usage media
   - androidAudioFocusGainType: gainTransientMayDuck

2. In android/app/src/main/AndroidManifest.xml ergänzen:
   - RECORD_AUDIO
   - WAKE_LOCK
   - FOREGROUND_SERVICE

3. Verifiziere in game_screen.dart:
   - speechService.enabled = false während Dialog läuft
   - speechService.enabled = true wenn Dialog endet
   - Kein startListening()/stopListening()-Aufruf mehr nötig außer beim allerersten Start

Tests in test/integration/speech_audio_integration_test.dart:
- SpeechService.enabled=false → onResult wird nicht aufgerufen obwohl Wort erkannt
- SpeechService.enabled=true → onResult wird aufgerufen
- AudioSession-Konfiguration enthält gainTransientMayDuck

Alle Tests grün bevor du fertig bist.
```

---

## Reihenfolge
```
Phase 1 → Phase 2 → Phase 3 → Phase 4
```
Jede Phase: Tests schreiben → implementieren → alle Tests grün → nächste Phase.

---

## Geänderte Dateien

| Datei | Was ändert sich |
|---|---|
| `pubspec.yaml` | vosk_flutter rein, speech_to_text raus |
| `assets/models/` | Vosk Deutsches Modell |
| `lib/services/speech_service.dart` | VoskRecognizer ersetzt SpeechToTextRecognizer, kein Reconnect-Loop |
| `lib/services/native_sound_service.dart` | Dauerhafter einzelner Player, kein dispose/new pro Call |
| `main.dart` | AudioSession initialisieren |
| `android/app/src/main/AndroidManifest.xml` | Permissions ergänzen |
| `test/` | Tests für alle Services |

---

## Erwartetes Ergebnis
- Kein STT On/Off mehr im Logcat
- User kann jederzeit sprechen wenn Dialog endet
- Keine Audio-Crashes bei schnell aufeinanderfolgenden Dialogen
- Läuft stabil auf Xiaomi Redmi ohne MIUI-Interrupts
