import os
from pathlib import Path

import librosa
import laion_clap
import numpy as np
import pandas as pd
import torch


# 1. Configuration

DATASET = Path(__file__).resolve().parent / Path("data/freetzan")
OUTPUT = Path(__file__).resolve().parent / Path("data/clap_embeddings")

CHECKPOINT = Path(__file__).resolve().parent / Path(
    "data/clap/music_audioset_epoch_15_esc_90.14.pt"
)

def load_model():
    torch.set_num_threads(min(4, os.cpu_count() or 1))


    # 2. Load pretrained CLAP model

    print("Loading CLAP model...")

    model = laion_clap.CLAP_Module(
        enable_fusion=False,
        amodel="HTSAT-base",
        device="cpu"
    )

    model.load_ckpt(str(CHECKPOINT), verbose=False)

    model.eval()

    print("CLAP model loaded successfully!")
    return model

# 4. Extract embeddings from an audio file

def extract_embedding(path, model):

    audio, sr = librosa.load(
        path,
        sr=48000,
        mono=True,
        duration=30
    )

    total_samples = 48000 * 30

    audio = audio[:total_samples]

    if len(audio) < total_samples:

        audio = np.pad(
            audio,
            (0, total_samples - len(audio))
        )

    # Divide audio into three 10-second segments

    segments = audio.reshape(3, 480000)

    with torch.inference_mode():

        embeddings = model.get_audio_embedding_from_data(
            x=segments,
            use_tensor=False
        )

    # Average the three embeddings

    result = embeddings.mean(axis=0)

    if result.shape != (512,):
        raise ValueError("Unexpected embedding shape")

    if not np.isfinite(result).all():
        raise ValueError("Invalid embedding values")

    return result


if __name__ == "__main__":
    OUTPUT.mkdir(parents=True, exist_ok=True)
    model = load_model()
    # 3. Load dataset metadata

    df = pd.read_csv(DATASET / "metadata.csv")

    print("Total audio clips:", len(df))


    # 5. Process every audio clip

    for index, row in enumerate(df.itertuples(), start=1):

        output_file = OUTPUT / f"{row.track_id}.npy"

        # Skip already completed files

        if output_file.exists():
            continue

        audio_path = DATASET / row.path

        embedding = extract_embedding(audio_path, model)

        # Save each completed embedding safely

        temporary_file = OUTPUT / f"{row.track_id}.tmp.npy"

        np.save(temporary_file, embedding)

        temporary_file.replace(output_file)

        print(
            f"[{index}/{len(df)}]",
            row.genre,
            "Features:",
            len(embedding),
            flush=True
        )


    print("\nFeature extraction completed!")

    print(
        "Total saved embeddings:",
        len(list(OUTPUT.glob("*.npy")))
    )
