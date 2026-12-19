import pandas as pd
import numpy as np
import joblib

from sklearn.ensemble import RandomForestClassifier
from sklearn.ensemble import ExtraTreesClassifier
from sklearn.svm import SVC
from sklearn.preprocessing import StandardScaler
from sklearn.pipeline import Pipeline
from sklearn.metrics import accuracy_score, f1_score
from pathlib import Path


# 1. Load dataset

df = pd.read_csv("data/music_features.csv")

metadata = [
    "track_id",
    "artist_id",
    "genre",
    "split",
    "offset"
]

features = [
    col for col in df.columns
    if col not in metadata
]

df = df.replace([np.inf, -np.inf], np.nan)
df = df.dropna(subset=features)


# 2. Separate training and validation data

train = df[df["split"] == "train"]
valid = df[df["split"] == "valid"]

X_train = train[features]
y_train = train["genre"]

X_valid = valid[features]


# 3. Create different model configurations

models = {}

for trees in [200, 500]:

    for depth in [None, 20]:

        name = f"Random Forest: {trees}, {depth}"

        models[name] = RandomForestClassifier(
            n_estimators=trees,
            max_depth=depth,
            random_state=42,
            n_jobs=-1
        )


for trees in [300, 500]:

    name = f"Extra Trees: {trees}"

    models[name] = ExtraTreesClassifier(
        n_estimators=trees,
        random_state=42,
        n_jobs=-1
    )


for c in [1, 10, 100]:

    for gamma in ["scale", 0.01]:

        name = f"SVM: C={c}, gamma={gamma}"

        models[name] = Pipeline([
            ("scaler", StandardScaler()),

            ("svm", SVC(
                C=c,
                gamma=gamma,
                kernel="rbf",
                probability=True,
                random_state=42
            ))
        ])


# 4. Train and evaluate every configuration

best_score = -1
best_model = None
best_name = None

results = []

print("Starting hyperparameter tuning...\n")

for name, model in models.items():

    print("Training:", name)

    model.fit(X_train, y_train)

    probabilities = model.predict_proba(X_valid)

    predictions = pd.DataFrame(
        probabilities,
        columns=model.classes_
    )

    predictions["track_id"] = valid[
        "track_id"
    ].to_numpy()

    averaged = predictions.groupby(
        "track_id"
    ).mean()

    predicted = averaged.idxmax(axis=1)

    actual = valid.groupby(
        "track_id"
    )["genre"].first()

    actual = actual.reindex(predicted.index)

    accuracy = accuracy_score(actual, predicted)

    f1 = f1_score(
        actual,
        predicted,
        average="macro"
    )

    print(f"Accuracy: {accuracy * 100:.2f}%")
    print(f"F1 Score: {f1:.4f}")
    print("-" * 40)

    results.append({
        "model": name,
        "accuracy": accuracy,
        "f1": f1
    })

    if f1 > best_score:

        best_score = f1
        best_model = model
        best_name = name


# 5. Display model rankings

results_df = pd.DataFrame(results)

results_df = results_df.sort_values(
    "f1",
    ascending=False
)

print("\nMODEL RANKINGS\n")

print(results_df.to_string(index=False))

print("\nBest model:", best_name)
print("Best validation F1:", best_score)


# 6. Save the improved candidate model

Path("models").mkdir(exist_ok=True)

joblib.dump(
    {
        "model": best_model,
        "features": features
    },
    "models/tuned_genre_model.joblib"
)

results_df.to_csv(
    "data/tuning_results.csv",
    index=False
)

print("\nTuned model saved successfully!")