from pathlib import Path

repo_root = Path(__file__).resolve().parents[3]
path = repo_root / "backend" / "app" / "application" / "gnss" / "schemas.py"

content = path.read_text(encoding="utf-8")

old_record = '''    timestamp: datetime
    fix_type: Literal[3]
    satellite_count: int = Field(ge=1, le=100)
'''

new_record = '''    timestamp: datetime
    fix_type: Literal[3]
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)
    satellite_count: int = Field(ge=1, le=100)
'''

old_prediction = '''class GnssPrediction(APIModel):
    timestamp: datetime
    classification: Literal["normal", "anomaly"]
'''

new_prediction = '''class GnssPrediction(APIModel):
    timestamp: datetime
    latitude: float
    longitude: float
    classification: Literal["normal", "anomaly"]
'''

if old_record not in content:
    raise SystemExit("Could not find the expected GnssReplayRecord fields. No changes made.")

if old_prediction not in content:
    raise SystemExit("Could not find the expected GnssPrediction fields. No changes made.")

content = content.replace(old_record, new_record, 1)
content = content.replace(old_prediction, new_prediction, 1)

path.write_text(content, encoding="utf-8")

print("GNSS schemas updated successfully.")
print("Added validated latitude/longitude to GnssReplayRecord.")
print("Added latitude/longitude to GnssPrediction.")
