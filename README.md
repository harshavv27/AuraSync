# AuraSync

Open `dist/AuraSync.app` or run `swift run AuraSync` with the macOS Spotify desktop player. The Settings window opens automatically on launch. The ♫ AuraSync menu shows the current song and opens Settings. Choose Offline demo to explore the artwork and simulated pulses without playing music. Quit to reveal your usual desktop.

## Desktop

Settings offers a live preview, track progress, automatic or pinned collections, manual artwork rotation, dimming, caption size, and motion controls. The desktop layer sits behind icons on the primary display. Reduce Motion disables the zoom, transitions and pulses. Tracks without synced lyrics show the song title. Spotify entries with no artist information leave the desktop clear.

## Live playback

Allow Automation access to Spotify when macOS prompts. MusicBrainz receives the artist name and LRCLIB receives the song, artist, album and duration. Unrecognized artists fall back to indie-chill. The overlay follows Spotify's playback position, including seeks.

Enable **Analyze Spotify audio locally** in Settings for reactive pulses and genre prediction. macOS may request Screen & System Audio Recording access. If it requires a restart, quit and reopen AuraSync. The capture filter targets Spotify and only audio samples are consumed. The app sends a ten-second mono sample to the local Python process through a pipe. Artist tags provide artwork while the model loads or when capture or inference fails. A manual collection overrides predictions.

The Swift app bundles artwork. Audio inference depends on the ML folder at the original build location, including the .venv-clap Python environment, cached encoder resources, checkpoint under data/clap and models/clap_genre.joblib. Rebuild after moving the project. The desktop and artist-tag features work independently of Python.

## Build and evaluation

Use Swift 6.4 on macOS. Run `scripts/package-app.sh` to generate a locally signed release app. Run `swift test` for artwork and lyric tests. Set AURASYNC_TEST_PCM to the absolute path of a 10-second 48 kHz mono little-endian Float32 raw audio file to exercise the Swift-to-CLAP bridge during tests.

From this checkout, run `ML/.venv-clap/bin/python ML/predict_genre.py --clap /path/to/song.mp3` for three ranked genres or `ML/.venv/bin/python ML/predict_genre.py /path/to/song.mp3` for the acoustic-feature model. Rebuild the CLAP classifier using `ML/.venv/bin/python ML/train_clap.py` with the saved embeddings. The classifier achieved 62% accuracy and 0.612 macro F1 on 100 held-out tracks using three averaged segments per track. Live mode uses one segment and has no separate accuracy measurement.
