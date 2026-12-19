import librosa
import librosa.display
import matplotlib.pyplot as plt

path = "data/freetzan/audio/train/rock/071616.mp3"

y, sr = librosa.load(path, sr=22050)

print("Sampling rate:", sr)
print("Total samples:", len(y))
print("Duration:", len(y) / sr, "seconds")

plt.figure(figsize=(12, 4))

librosa.display.waveshow(y, sr=sr)

plt.title("Rock Music - Audio Waveform")
plt.xlabel("Time (seconds)")
plt.ylabel("Amplitude")

plt.tight_layout()
plt.show()

# Generate Mel spectrogram

mel = librosa.feature.melspectrogram(
    y=y,
    sr=sr,
    n_fft=2048,
    hop_length=512,
    n_mels=128
)

# Convert power to decibels

mel_db = librosa.power_to_db(mel, ref=mel.max())

# Display spectrogram

plt.figure(figsize=(12, 5))

librosa.display.specshow(
    mel_db,
    sr=sr,
    hop_length=512,
    x_axis="time",
    y_axis="mel",
    cmap="magma"
)

plt.colorbar(label="Decibels")
plt.title("Rock Music - Mel Spectrogram")
plt.tight_layout()

plt.savefig("data/rock_spectrogram.png")

plt.show()