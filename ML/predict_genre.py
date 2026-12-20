"""Rank genres for one local audio file using AuraSync's tuned classifier."""
import argparse
from pathlib import Path

import joblib
import librosa
import numpy as np
import pandas as pd

from feature_extractor import extract_features


def predict(path):
    artifact = joblib.load(Path(__file__).parent / "models/tuned_genre_model.joblib")
    duration = librosa.get_duration(path=path)
    offsets = [0, 15] if duration >= 30 else [0]
    rows = [extract_features(path, offset) for offset in offsets]
    frame = pd.DataFrame(rows)[artifact["features"]]
    model = artifact["model"]
    scores = np.mean(model.predict_proba(frame), axis=0)
    return sorted(zip(model.classes_, scores), key=lambda pair: pair[1], reverse=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("audio", type=Path)
    parser.add_argument("--clap", action="store_true", help="Use the CLAP audio encoder and linear classifier")
    args = parser.parse_args()
    if not args.audio.is_file():
        parser.error("Audio file does not exist.")
    if args.clap:
        from clap_features import extract_embedding, load_model
        embedding = extract_embedding(args.audio, load_model())
        model = joblib.load(Path(__file__).parent / "models/selected_genre.joblib")
        scores = model.predict_proba(embedding.reshape(1, -1))[0]
        ranked = sorted(zip(model.classes_, scores), key=lambda pair: pair[1], reverse=True)
    else:
        ranked = predict(args.audio)
    for genre, score in ranked[:3]:
        print(f"{genre}: {score:.1%}")
