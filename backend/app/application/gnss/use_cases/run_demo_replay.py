from pydantic import ValidationError

from app.application.gnss.schemas import (
    GnssReplayRequest,
    GnssReplayResponse,
)
from app.application.gnss.use_cases.analyze_replay import AnalyzeGnssReplay
from app.infrastructure.gnss.demo_dataset_loader import (
    GnssDemoDatasetError,
    load_demo_dataset,
)


class RunGnssDemoReplay:
    def execute(self) -> GnssReplayResponse:
        try:
            dataset = load_demo_dataset()
            request = GnssReplayRequest.model_validate(dataset)
        except (GnssDemoDatasetError, ValidationError) as exc:
            raise GnssDemoDatasetError(
                "The GNSS demonstration dataset failed validation."
            ) from exc

        return AnalyzeGnssReplay().execute(request)
