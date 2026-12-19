import pandas as pd
from pathlib import Path
from tqdm import tqdm

from feature_extractor import extract_features

dataset_dir = Path("data/freetzan")
output_file = Path("data/music_features.csv")

df = pd.read_csv(dataset_dir / "metadata.csv")

# Resume previous progress if available

if output_file.exists():

    rows = pd.read_csv(output_file).to_dict("records")

else:

    rows = []

completed = {
    (row["track_id"], row["offset"])
    for row in rows
}


def save_progress():

    if rows:
        temp_file = output_file.with_suffix(".tmp")

        pd.DataFrame(rows).to_csv(temp_file, index=False)

        temp_file.replace(output_file)


try:

    for _, row in tqdm(
        df.iterrows(),
        total=len(df),
        desc="Extracting features"
    ):

        path = dataset_dir / row["path"]

        # Two 15-second segments from each song

        for offset in [0, 15]:

            key = (row["track_id"], offset)

            if key in completed:
                continue

            try:

                features = extract_features(
                    path,
                    offset=offset
                )

                features["track_id"] = row["track_id"]
                features["artist_id"] = row["artist_id"]
                features["genre"] = row["genre"]
                features["split"] = row["split"]
                features["offset"] = offset

                rows.append(features)
                completed.add(key)

                # Save every 20 segments

                if len(rows) % 20 == 0:
                    save_progress()

            except Exception as error:

                print("Feature extraction error:", path, error)

finally:

    save_progress()


result = pd.DataFrame(rows)

print("\nDataset saved!")
print("Dataset shape:", result.shape)

print("\nGenre distribution:")
print(result["genre"].value_counts())

print("\nDataset splits:")
print(result["split"].value_counts())