import pandas as pd
from pathlib import Path

repo_root = Path(__file__).resolve().parents[3]
datasets = repo_root / "backend" / "datasets"

model = pd.read_csv(
    datasets / "processed" / "dynamic_spoofing_model_dataset.csv"
)

source = pd.read_csv(
    datasets / "interim" / "dynamic_spoofing_combined.csv"
)

demo = model[
    (model["session_id"] == "dynamic_03") &
    (model["fix_type"] == 3)
].copy()

coordinates = source[
    (source["session_id"] == "dynamic_03") &
    (source["fixType"] == 3)
][["session_id", "real_time", "latitude_deg", "longitude_deg"]].copy()

demo["match_time"] = pd.to_datetime(demo["timestamp"], utc=True)
coordinates["match_time"] = pd.to_datetime(
    coordinates["real_time"], utc=True
)

print("Demo records:", len(demo))
print("Coordinate records:", len(coordinates))
print(
    "Duplicate coordinate timestamps:",
    coordinates.duplicated(["session_id", "match_time"]).sum()
)

merged = demo.merge(
    coordinates,
    on=["session_id", "match_time"],
    how="left",
    validate="one_to_one"
)

print("Matched coordinates:", merged["latitude_deg"].notna().sum())
print("Missing coordinates:", merged["latitude_deg"].isna().sum())
print(
    "Invalid coordinate rows:",
    (
        merged["latitude_deg"].isna() |
        merged["longitude_deg"].isna()
    ).sum()
)

print("\nFirst matched record:")
print(
    merged[
        ["timestamp", "latitude_deg", "longitude_deg"]
    ].head(1).to_string(index=False)
)

print("\nLast matched record:")
print(
    merged[
        ["timestamp", "latitude_deg", "longitude_deg"]
    ].tail(1).to_string(index=False)
)