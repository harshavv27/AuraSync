import pandas as pd

df = pd.read_csv("data/freetzan/metadata.csv")

print("Dataset shape:")
print(df.shape)

print("\nColumn names:")
print(df.columns.tolist())

print("\nFirst 5 records:")
print(df[["track_id", "genre", "artist_name", "split"]].head())

print("\nGenre distribution:")
print(df["genre"].value_counts())

print("\nDataset splits:")
print(df["split"].value_counts())

print("\nFirst audio file path:")
print(df["path"].iloc[0])