"""Read ten seconds of mono 48 kHz Float32 PCM from AuraSync."""
import contextlib
import sys
from pathlib import Path

import joblib
import numpy as np

samples = np.frombuffer(sys.stdin.buffer.read(), dtype="<f4")
if samples.size != 480000 or not np.isfinite(samples).all():
    raise ValueError("Expected ten seconds of finite audio")

with contextlib.redirect_stdout(sys.stderr):
    from clap_features import load_model, torch

    encoder = load_model()
    with torch.inference_mode():
        embedding = encoder.get_audio_embedding_from_data(
            x=samples.copy().reshape(1, -1), use_tensor=False
        )
    classifier = joblib.load(Path(__file__).parent / "models/selected_genre.joblib")
    scores = classifier.predict_proba(embedding)[0]
    winner = scores.argmax()
    prompts = ["energetic intense dance music", "happy upbeat joyful music", "sad melancholic music",
               "peaceful relaxing music", "romantic love song"]
    with torch.inference_mode():
        moods = encoder.get_text_embedding(prompts, use_tensor=False)
    best = int((embedding @ moods.T).argmax())
print(classifier.classes_[winner], float(scores[winner]), ["Energetic", "Happy", "Sad", "Peaceful", "Romantic"][best])
