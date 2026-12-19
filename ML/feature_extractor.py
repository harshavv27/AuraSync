import librosa
import numpy as np


def extract_features(path, offset=0):

    # 1. Load 15 seconds of audio

    y, sr = librosa.load(
        path,
        sr=22050,
        offset=offset,
        duration=15
    )

    features = {}

    # 2. Extract tempo

    tempo, beats = librosa.beat.beat_track(
        y=y, sr=sr
    )

    features["tempo"] = float(
        np.asarray(tempo).reshape(-1)[0]
    )

    # 3. Extract RMS energy

    rms = librosa.feature.rms(y=y)

    features["rms_mean"] = float(np.mean(rms))
    features["rms_std"] = float(np.std(rms))

    # 4. Extract spectral centroid

    centroid = librosa.feature.spectral_centroid(
        y=y, sr=sr
    )

    features["centroid_mean"] = float(np.mean(centroid))
    features["centroid_std"] = float(np.std(centroid))

    # 5. Extract zero-crossing rate

    zcr = librosa.feature.zero_crossing_rate(y)

    features["zcr_mean"] = float(np.mean(zcr))

    # 6. Calculate bass energy ratio

    spectrum = np.abs(
        librosa.stft(y, n_fft=2048)
    ) ** 2

    frequencies = librosa.fft_frequencies(
        sr=sr, n_fft=2048
    )

    bass = (frequencies >= 20) & (frequencies <= 250)

    features["bass_ratio"] = float(
        np.sum(spectrum[bass]) /
        (np.sum(spectrum) + 1e-10)
    )

    # 7. Extract MFCC features

    mfcc = librosa.feature.mfcc(
        y=y, sr=sr, n_mfcc=20
    )

    for i in range(20):

        features[f"mfcc_{i+1}_mean"] = float(
            np.mean(mfcc[i])
        )

        features[f"mfcc_{i+1}_std"] = float(
            np.std(mfcc[i])
        )

    # 8. Extract chroma features

    chroma = librosa.feature.chroma_stft(
        y=y, sr=sr
    )

    for i in range(12):

        features[f"chroma_{i+1}_mean"] = float(
            np.mean(chroma[i])
        )

        features[f"chroma_{i+1}_std"] = float(
            np.std(chroma[i])
        )

    return features


# Test the feature extractor

if __name__ == "__main__":

    path = "data/freetzan/audio/train/rock/071616.mp3"

    features = extract_features(path)

    for name, value in features.items():
        print(name, ":", round(value, 4))

    print("\nTotal features:", len(features))