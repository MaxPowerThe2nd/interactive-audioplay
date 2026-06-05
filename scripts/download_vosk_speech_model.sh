#!/bin/bash
# Downloads the Vosk German model required for speech recognition.
# Run once after cloning: bash scripts/download_model.sh

set -e

MODEL_DIR="assets/models/vosk-model-small-de-0.15"
MODEL_URL="https://alphacephei.com/vosk/models/vosk-model-small-de-0.15.zip"
ZIP_FILE="/tmp/vosk-model-small-de-0.15.zip"

if [ -d "$MODEL_DIR" ]; then
  echo "Model already exists at $MODEL_DIR, skipping download."
  exit 0
fi

echo "Downloading Vosk model..."
curl -L "$MODEL_URL" -o "$ZIP_FILE"

echo "Extracting..."
mkdir -p assets/models
unzip -q "$ZIP_FILE" -d assets/models/

echo "Done. Model extracted to $MODEL_DIR"