"""Compare CLAP classifiers by validation F1 and report the selected model once."""
from pathlib import Path
import joblib
import numpy as np
import pandas as pd
from sklearn.svm import SVC
from sklearn.metrics import ConfusionMatrixDisplay, classification_report, f1_score
import matplotlib.pyplot as plt

root = Path(__file__).resolve().parent
df = pd.read_csv(root / "data/freetzan/metadata.csv")
x = np.stack([np.load(root / f"data/clap_embeddings/{track}.npy") for track in df.track_id])
train, valid, test = (df.split == split for split in ("train", "valid", "test"))
original = joblib.load(root / "models/clap_genre.joblib")
models = {"baseline": original}
for kernel in ("linear", "rbf"):
    for strength in (1, 10, 100):
        model = SVC(kernel=kernel, C=strength, probability=True, random_state=42)
        model.fit(x[train], df.genre[train])
        models[f"{kernel}-{strength}"] = model


def predict(model, rows):
    return model.classes_[model.predict_proba(x[rows]).argmax(axis=1)]


scores = {name: f1_score(df.genre[valid], predict(model, valid), average="macro")
          for name, model in models.items()}
winner = max(scores, key=scores.get)
best = models[winner]
report = root / "report"
report.mkdir(exist_ok=True)
pred = predict(best, test)
results = classification_report(df.genre[test], pred, digits=3, zero_division=0)
print(scores, winner, results)
(report / "evaluation.txt").write_text("Validation macro F1\n" +
    "\n".join(f"{name} {score:.3f}" for name, score in scores.items()) +
    f"\nSelected {winner}\nTest split\n{results}")
fig, ax = plt.subplots(figsize=(10, 9))
ConfusionMatrixDisplay.from_predictions(df.genre[test], pred, ax=ax, cmap="Purples", xticks_rotation=45)
fig.tight_layout()
fig.savefig(report / "confusion.png", dpi=130)
joblib.dump(best, root / "models/selected_genre.joblib")
