# Audio Game Projekt-Dokumentation

**Stand:** 02.06.2026

## Projektüberblick
Das Projekt ist ein Flutter-basiertes Audio-Adventure mit JSON-gesteuerten Szenen, dialogorientierter Audiowiedergabe und zustandsbasierter Spielmechanik. Der Fokus liegt aktuell auf einer spielbaren Kernszene (`schiff_unterdeck`) mit belastbarer Audio-Pipeline (Dialog, SFX, Musik, Ambience, State-Sounds) für Web und Desktop.

## Aktueller Entwicklungsstand
- Die Szene wird vollständig aus `assets/scenes/schiff_unterdeck/schiff_unterdeck.json` geladen.
- Dialogzeilen mit `audio` werden als Datei abgespielt; bei fehlender Datei greift TTS-Fallback.
- Intro-Ambience unterstützt dauerhaftes Looping (`type: loop`) und zufällige Trigger (`type: random`).
- Die `sing`-Abläufe unterstützen Musik-Fade-Out/Fade-In (`ambience_fadeout`, `ambience_fadein`).
- Statusabhängige Sounds (`stateSounds`) sind integriert (z. B. Gähnen in `s1`, Schnarchen in `s2`).
- UI-Interaktion ist während laufender Audiosequenzen kontrolliert/blockiert, um saubere Story-Abläufe sicherzustellen.
- Kernlogik für Zustandswechsel (`s0` -> `s1` -> `s2` -> `s3`) ist umgesetzt und testseitig abgesichert.

## Aktuelle Spielmechanik
- Der Spieler interagiert über Befehlsaktionen wie `Witz erzählen`, `Singen` und `Drohen`.
- Jede Aktion löst eine definierte Response-Sequenz aus Dialog, SFX, Musik-Events und optionalem Zustandssprung aus.
- Das Spiel ist ein Audio-First-Erlebnis: Atmosphäre und Fortschritt werden primär akustisch vermittelt.
- Fehlende oder unbekannte Befehle werden über `unknown_command` mit systemischem Audio-/Textfeedback beantwortet.
- Der Spielfluss ist zustandsbasiert: Dieselbe Aktion kann je nach aktuellem Zustand andere Reaktionen und Übergänge erzeugen.

## Spielerlebnis in `schiff_unterdeck.json`
Der Spieler startet gefesselt im Unterdeck eines Schiffs. Während im Hintergrund leise Wellen und Musik laufen und sporadisch Tropfgeräusche auftreten, provoziert der Wächter den Helden mit Spottdialogen.  

Im Verlauf versucht der Spieler, den Wächter durch Humor, Gesang und Einschüchterung zu manipulieren. Dadurch verändert sich der Zustand des Gegners schrittweise: erst abgelenkt (`s1`), dann schläfrig/schlafend (`s2`) und schließlich kampfunfähig (`s3`).  

Das Erlebnis ist deutlich dramaturgisch aufgebaut:
- **Intro:** Lage, Figuren und Bedrohung werden akustisch etabliert.
- **Konfliktphase:** Der Spieler testet mehrere Taktiken; je nach Entscheidung fällt die Reaktion des Wächters unterschiedlich aus.
- **Steigerung:** Akustische Hinweise (z. B. Gähnen, Schnarchen) signalisieren Fortschritt.
- **Auflösung:** Bei korrekter Abfolge folgt ein Endsegment mit Sieg-Moment und Victory-Musik.

## Vollständiger Projektaufbau (Ordnerstruktur)
Hinweis: Der Ordner `Xcode.app/` liegt aktuell im Projektpfad und ist sehr groß; er gehört nicht zur eigentlichen Flutter-Spielcodebasis.

```text
AudioGame/
├── README.md
├── analysis_options.yaml
├── pubspec.yaml
├── pubspec.lock
├── docs/
│   └── project_documentation.md
├── scripts/
│   └── map_audio.py
├── assets/
│   ├── onboarding.json
│   ├── sounds/
│   │   ├── feedback_recognized.mp3
│   │   └── feedback_unknown.mp3
│   └── scenes/
│       └── schiff_unterdeck/
│           ├── schiff_unterdeck.json
│           └── audio/
├── lib/
│   ├── main.dart
│   ├── engine/
│   │   ├── game_engine.dart
│   │   ├── game_state.dart
│   │   ├── response_player.dart
│   │   └── scene_game_state.dart
│   ├── models/
│   │   ├── scene_model.dart
│   │   └── timeline_event.dart
│   ├── services/
│   │   ├── ambience_service.dart
│   │   ├── audio_players_sound_service.dart
│   │   ├── audio_service.dart
│   │   ├── audio_state_manager.dart
│   │   ├── feedback_sound_service.dart
│   │   ├── intro_timeline.dart
│   │   ├── sound_service.dart
│   │   ├── speech_service.dart
│   │   ├── state_sound_service.dart
│   │   ├── state_sound_service_impl.dart
│   │   └── tts_audio_service.dart
│   └── ui/
│       └── game_screen.dart
├── test/
│   ├── widget_test.dart
│   ├── engine/
│   │   ├── game_state_test.dart
│   │   └── response_player_test.dart
│   ├── models/
│   │   └── scene_model_test.dart
│   └── services/
│       ├── feedback_sound_service_test.dart
│       ├── speech_service_test.dart
│       └── state_sound_service_test.dart
├── android/
│   ├── app/
│   └── gradle/
├── ios/
│   ├── Flutter/
│   ├── Runner/
│   ├── Runner.xcodeproj/
│   ├── Runner.xcworkspace/
│   └── RunnerTests/
├── macos/
│   ├── Flutter/
│   ├── Pods/
│   ├── Runner/
│   ├── Runner.xcodeproj/
│   ├── Runner.xcworkspace/
│   └── RunnerTests/
├── linux/
│   ├── flutter/
│   └── runner/
├── windows/
│   ├── flutter/
│   └── runner/
├── web/
│   ├── index.html
│   ├── manifest.json
│   └── icons/
├── web_demo/
│   ├── index.html
│   ├── app.js
│   └── styles.css
└── Xcode.app/
```

## Nächste sinnvolle Schritte
- Weitere Szenen als eigene JSON-Pakete ergänzen (inkl. eigener Audio-Ordner und Zustandsgraphen).
- Command/Intent-Erkennung robuster machen (Synonyme, Varianten, Feedback bei unklaren Inputs).
- Save/Resume-Mechanik für Szenenfortschritt einführen.
- Content-Pipeline für Audio-Assets (Validierung, Lautstärke-Normalisierung, fehlende Dateien) automatisieren.
