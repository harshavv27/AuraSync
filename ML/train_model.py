import pandas as pd
import numpy as np
import joblib
import matplotlib.pyplot as plt

from pathlib import Path
from sklearn.ensemble import RandomForestClassifier
from sklearn.svm import SVC
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import (
    accuracy_score,
    f1_score,
    classification_report,
    ConfusionMatrixDisplay
)

# 1. Load dataset

df = pd.read_csv("data/music_features.csv")

# 2. Identify input features

metadata = [
    "track_id",
    "artist_id",
    "genre",
    "split",
    "offset"
]

feature_columns = [
    col for col in df.columns
    if col not in metadata
]

assert len(feature_columns) == 71

# 3. Remove invalid feature rows

df = df.replace([np.inf, -np.inf], np.nan)

before = len(df)

df = df.dropna(subset=feature_columns)

print("Invalid rows removed:", before - len(df))

# 4. Separate dataset splits

train = df[df["split"] == "train"]
valid = df[df["split"] == "valid"]
test = df[df["split"] == "test"]

X_train = train[feature_columns]
y_train = train["genre"]

print("Training samples:", len(train))
print("Validation samples:", len(valid))
print("Testing samples:", len(test))

# 5. Define models

models = {
    "Random Forest": RandomForestClassifier(
        n_estimators=300,
        random_state=42,
        n_jobs=-1
    ),

    "SVM": make_pipeline(
        StandardScaler(),
        SVC(
            kernel="rbf",
            C=10,
            probability=True,
            random_state=42
        )
    )
}


# 6. Evaluate at song level

def evaluate(model, dataset):

    probabilities = model.predict_proba(
        dataset[feature_columns]
    )

    predictions = pd.DataFrame(
        probabilities,
        columns=model.classes_
    )

    predictions["track_id"] = (
        dataset["track_id"].to_numpy()
    )

    # Average predictions from both segments

    average = predictions.groupby("track_id").mean()

    predicted = average.idxmax(axis=1)

    actual = (
        dataset.groupby("track_id")["genre"]
        .first()
        .reindex(predicted.index)
    )

    return actual, predicted


# 7. Train and compare models

best_model = None
best_name = None
best_score = -1

for name, model in models.items():

    print("\nTraining", name)

    model.fit(X_train, y_train)

    actual, predicted = evaluate(model, valid)

    accuracy = accuracy_score(actual, predicted)

    score = f1_score(
        actual, predicted, average="macro"
    )

    print("Validation accuracy:", round(accuracy * 100, 2), "%")
    print("Validation F1-score:", round(score, 4))

    if score > best_score:

        best_score = score
        best_model = model
        best_name = name


# 8. Final evaluation

print("\nBest model:", best_name)

actual, predicted = evaluate(best_model, test)

print("Test accuracy:",
      round(accuracy_score(actual, predicted) * 100, 2), "%")

print("\nClassification report:")
print(classification_report(actual, predicted, zero_division=0))


# 9. Display confusion matrix

fig, ax = plt.subplots(figsize=(10, 8))

ConfusionMatrixDisplay.from_predictions(
    actual,
    predicted,
    labels=best_model.classes_,
    cmap="Blues",
    xticks_rotation=45,
    ax=ax
)

plt.title("Music Genre Classification")

plt.tight_layout()

plt.savefig("data/confusion_matrix.png")


# 10. Save trained model

Path("models").mkdir(exist_ok=True)

joblib.dump(
    {
        "model": best_model,
        "features": feature_columns
    },
    "models/genre_model.joblib"
)

print("\nModel saved successfully!")

plt.show()
