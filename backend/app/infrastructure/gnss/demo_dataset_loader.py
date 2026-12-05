import json
from functools import lru_cache
from pathlib import Path


class GnssDemoDatasetError(Exception):
    """Raised when the fixed GNSS demonstration dataset is unavailable."""


@lru_cache(maxsize=1)
def load_demo_dataset() -> dict:
    backend_root = Path(__file__).resolve().parents[3]
    dataset_path = (
        backend_root
        / "datasets"
        / "demo"
        / "dynamic03_api_replay.json"
    )

    try:
        with dataset_path.open("r", encoding="utf-8") as dataset_file:
            data = json.load(dataset_file)
    except (OSError, json.JSONDecodeError) as exc:
        raise GnssDemoDatasetError(
            "The GNSS demonstration dataset could not be loaded."
        ) from exc

    if not isinstance(data, dict) or not isinstance(data.get("records"), list):
        raise GnssDemoDatasetError(
            "The GNSS demonstration dataset has an invalid structure."
        )

    return data
