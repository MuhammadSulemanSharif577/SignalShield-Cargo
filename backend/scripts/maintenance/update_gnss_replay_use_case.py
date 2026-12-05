from pathlib import Path

repo_root = Path(__file__).resolve().parents[3]
path = repo_root / "backend" / "app" / "application" / "gnss" / "use_cases" / "analyze_replay.py"

content = path.read_text(encoding="utf-8")

old = '''            GnssPrediction(
                timestamp=record.timestamp,
                classification=(
'''

new = '''            GnssPrediction(
                timestamp=record.timestamp,
                latitude=record.latitude,
                longitude=record.longitude,
                classification=(
'''

if old not in content:
    raise SystemExit("Expected prediction construction not found. No changes made.")

content = content.replace(old, new, 1)
path.write_text(content, encoding="utf-8")

print("Replay use case updated successfully.")
print("Coordinates are copied into prediction responses.")
print("Model feature extraction remains unchanged.")
