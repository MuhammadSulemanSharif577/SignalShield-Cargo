import json
from pathlib import Path

import pandas as pd

source = Path(
    r"C:\Users\PCP\Downloads\Jammertest_Preprocessed"
    r"\dynamic_spoofing_model_dataset.csv"
)

output = Path("dynamic03_api_replay.json")

df = pd.read_csv(source)

records = df[
    (df["session_id"] == "dynamic_03")
    & (df["fix_type"] == 3)
].copy()

records["timestamp"] = pd.to_datetime(
    records["timestamp"], utc=True
)

records = records.sort_values("timestamp")

required_features = [
    "satellite_count",
    "horizontal_accuracy_m",
    "speed_accuracy_mps",
    "velocity_down_mps",
]

if len(records) != 886:
    raise ValueError(
        f"Expected 886 valid records, found {len(records)}"
    )

if records[required_features].isna().any().any():
    raise ValueError("Missing values found in model features.")

if not records["timestamp"].is_monotonic_increasing:
    raise ValueError("Timestamps are not increasing.")

payload = {
    "records": [
        {
            "timestamp": row.timestamp.isoformat(),
            "fixType": 3,
            "satelliteCount": int(row.satellite_count),
            "horizontalAccuracyM": float(row.horizontal_accuracy_m),
            "speedAccuracyMps": float(row.speed_accuracy_mps),
            "velocityDownMps": float(row.velocity_down_mps),
        }
        for row in records.itertuples(index=False)
    ]
}

output.write_text(
    json.dumps(payload, indent=2),
    encoding="utf-8",
)

print("REPLAY REQUEST CREATED")
print("Records:", len(payload["records"]))
print("Output:", output.resolve())
print("First timestamp:", payload["records"][0]["timestamp"])
print("Last timestamp:", payload["records"][-1]["timestamp"])
