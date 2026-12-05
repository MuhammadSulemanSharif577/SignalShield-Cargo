import pandas as pd
from pathlib import Path

repo_root = Path(__file__).resolve().parents[3]
datasets = repo_root / "backend" / "datasets"

files = {
    "dynamic_spoofing_combined.csv": datasets / "interim" / "dynamic_spoofing_combined.csv",
    "dynamic_spoofing_model_dataset.csv": datasets / "processed" / "dynamic_spoofing_model_dataset.csv",
}

for name, path in files.items():
    df = pd.read_csv(path, nrows=3)

    print(f"\n========== {name} ==========")
    print("Columns:", df.columns.tolist())
    print(df.head(2).to_string(index=False))