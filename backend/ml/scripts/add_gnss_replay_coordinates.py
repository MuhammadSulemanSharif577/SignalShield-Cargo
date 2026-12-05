import json
import shutil
import pandas as pd
from pathlib import Path

repo_root = Path(__file__).resolve().parents[3]
backend = repo_root / "backend"
base = backend / "datasets" / "interim"
json_path = backend / "datasets" / "demo" / "dynamic03_api_replay.json"

source = pd.read_csv(base / "dynamic_spoofing_combined.csv")

coordinates = source[
    (source["session_id"] == "dynamic_03") &
    (source["fixType"] == 3)
][["real_time", "latitude_deg", "longitude_deg"]].copy()

coordinates["match_time"] = pd.to_datetime(
    coordinates["real_time"], format="mixed", utc=True
)

with json_path.open("r", encoding="utf-8") as file:
    dataset = json.load(file)

records = dataset["records"]
replay = pd.DataFrame(records)

replay["match_time"] = pd.to_datetime(
    replay["timestamp"], format="mixed", utc=True
)

merged = replay.merge(
    coordinates[["match_time", "latitude_deg", "longitude_deg"]],
    on="match_time",
    how="left",
    validate="one_to_one"
)

if len(merged) != 886:
    raise ValueError(f"Expected 886 records, found {len(merged)}")

if merged[["latitude_deg", "longitude_deg"]].isna().any().any():
    raise ValueError("Missing coordinates. Original JSON was not changed.")

if not merged["latitude_deg"].between(-90, 90).all():
    raise ValueError("Invalid latitude values.")

if not merged["longitude_deg"].between(-180, 180).all():
    raise ValueError("Invalid longitude values.")

updated_records = []

for index, row in merged.iterrows():
    record = dict(records[index])
    record["latitude"] = float(row["latitude_deg"])
    record["longitude"] = float(row["longitude_deg"])
    updated_records.append(record)

backup_path = json_path.with_suffix(".json.bak")
shutil.copy2(json_path, backup_path)

dataset["records"] = updated_records

with json_path.open("w", encoding="utf-8") as file:
    json.dump(dataset, file, indent=2)

print("Coordinate integration successful.")
print("Updated records:", len(updated_records))
print("Backup:", backup_path)
print("First record:", updated_records[0])
print("Last record:", updated_records[-1])
print("Updated JSON:", json_path)
