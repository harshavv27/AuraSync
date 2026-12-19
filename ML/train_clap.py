"""Select a linear genre classifier on validation tracks, then evaluate on test tracks."""
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, f1_score
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

root = Path(__file__).resolve().parent
df = pd.read_csv(root / "data/freetzan/metadata.csv")
features = np.stack([np.load(root / f"data/clap_embeddings/{track}.npy") for track in df.track_id])
train, valid, test = (df.split == split for split in ("train", "valid", "test"))
best_score = -1
for strength in (0.01, 0.1, 1, 10):
    candidate = make_pipeline(StandardScaler(), LogisticRegression(C=strength, max_iter=2000))
    candidate.fit(features[train], df.genre[train])
    score = f1_score(df.genre[valid], candidate.predict(features[valid]), average="macro")
    if score > best_score:
        best_score, model = score, candidate

predictions = model.predict(features[test])
print(f"Validation macro F1 {best_score:.3f}")
print(f"Test tracks {test.sum()}, accuracy {accuracy_score(df.genre[test], predictions):.3f}, "
      f"macro F1 {f1_score(df.genre[test], predictions, average='macro'):.3f}")
joblib.dump(model, root / "models/clap_genre.joblib")
