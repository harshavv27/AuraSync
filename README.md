# AuraSync 2

AuraSync brings synchronized lyrics, animated wallpapers and a compact music player to macOS. Choose Spotify or Apple Music, or try the offline demo with illustrated artwork and simulated audio.

[Download the latest release](https://github.com/harshavv27/AuraSync/releases/latest) · [Model evaluation](ML/report/evaluation.txt) · [Confusion matrix](ML/report/confusion.png)

<img src="scripts/player.png" width="350" alt="AuraSync settings and track preview">

## Keep lyrics above your work

Turn on **Player → Floating lyrics above other apps**. The panel stays on the primary display across Spaces. Clicks pass through to the app underneath. Use **Lyrics & audio** to choose top or bottom, change opacity and type size, or turn off desktop captions independently. Karaoke estimates word timing between lyric lines. Songs without synced lyrics display their title and artist.

<img src="scripts/lyrics.png" width="660" alt="Floating lyrics with the current word highlighted">

The mini player sits under the camera or in the upper right corner. Use its buttons to go back, pause or skip. The ♫ AuraSync menu also provides shortcuts for floating lyrics (⇧⌘L) and the next wallpaper (⌘N) while the app is active.

<img src="scripts/mini.png" width="360" alt="Compact player with track progress and playback buttons">

## Make it yours

- **Art** lets you drop in images, dim the wallpaper, pin a collection and remember favorites for individual artists. Enable all displays to mirror the wallpaper. Automatic mode uses artist tags and saved preferences.
- **Atmosphere** adds moving stars, clouds, rain or a skyline. Mood and song section labels are estimates. Repeated lines suggest a chorus, and a strong bass onset can indicate an energy peak. Energy saver suspends animated effects and audio analysis.
- **Recap** shows local listening time, weekly moods, top genres, artists and recent plays. You can disable history or clear it here. Demo playback is excluded.
- **Player** includes launch at login. macOS may require approval under Login Items.

## Install and run

Open the DMG and drag AuraSync to Applications. Builds are locally signed and have no Apple notarization. Alternatively, use Swift 6 on macOS 13 or later and run `swift run AuraSync --demo` or `scripts/package-app.sh`. The script creates `dist/AuraSync.app` and `dist/AuraSync.dmg`. Quit from the menu bar to reveal your usual desktop.

Allow Automation access to your chosen desktop player. MusicBrainz receives the artist name, LRCLIB receives track metadata, and Spotify provides cover art. Synced lyrics are cached locally. Artist tags and online lyrics work independently of Python.

## Optional local audio analysis

Enable **Lyrics & audio → Analyze player audio locally** and grant macOS capture access to use the 23-band spectrum and bass pulses. The capture filter targets the selected player. A ten-second, 48 kHz mono sample is passed in memory to the local CLAP helper. The app uses artist tags if the model is unavailable or its genre confidence is low.

The DMG excludes the Python environment and multi-gigabyte model weights. For local inference, use the original build checkout or copy the ML folder to `~/Library/Application Support/AuraSync/ML`. Create a Python 3.12 environment there named `.venv-clap` and install the packages listed in `ML/requirements-live.txt`. Place the LAION CLAP music checkpoint at `data/clap/music_audioset_epoch_15_esc_90.14.pt` under ML. Run `.venv-clap/bin/python predict_genre.py --clap /path/to/song.mp3` from ML once online to populate the encoder cache. The app uses offline inference.

## Evaluation

With the local FreeTzan dataset under ML/data/freetzan, run `ML/clap_features.py`, `ML/train_clap.py` and `ML/evaluate.py` in sequence. The validation split selected an RBF SVM. It classified 65 of 100 test tracks correctly with macro F1 of 0.642. The baseline achieved 62% accuracy. These scores use three averaged segments per track. Accuracy for single-segment live inference and prompt-based moods is unmeasured.

Run `swift test` for artwork, spectrum and seeking checks. Set AURASYNC_TEST_PCM to the absolute path of ten seconds of raw little-endian Float32 mono audio at 48 kHz to exercise the Python bridge too.
