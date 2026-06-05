# AudioGame

An interactive audio adventure game built with Flutter.
The player navigates a story entirely through voice commands and audio feedback — no screen required.

## Requirements

- Flutter SDK >= 3.38.4
- Dart >= 3.11.0
- Android target (primary deployment)

## Setup

**1. Clone the repository**
```bash
git clone https://github.com/DEIN-USERNAME/DEIN-REPO.git
cd audio_game
```

**2. Download the Vosk speech model**
```bash
bash scripts/download_model.sh
```

**3. Install dependencies**
```bash
flutter pub get
```

**4. Run the app**
```bash
flutter run
```

## Project Structure

- `lib/` – Flutter/Dart source code
- `assets/scenes/` – Scene definitions (JSON) and audio files
- `assets/sounds/` – Shared sound effects
- `scripts/` – Utility scripts (model download, audio mapping)
- `tool/` – Dart dev tools
- `docs/` – Project documentation
- `test/` – Unit tests

## Notes

The Vosk model (`assets/models/`) is not included in the repository due to its size (~91 MB).
Run `bash scripts/download_model.sh` once after cloning to fetch it automatically.