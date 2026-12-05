
from fastapi import APIRouter, Depends

from app.application.authentication.use_cases.access_service import Principal
from app.application.gnss.schemas import (
    GnssReplayRequest,
    GnssReplayResponse,
)
from app.application.gnss.live_schemas import (
    GnssLiveRecord,
    GnssLiveResponse,
)

from sqlalchemy.orm import Session

from app.application.gnss.raw_schemas import (
    GnssRawBatchRequest,
    GnssRawBatchResponse,
)
from app.application.gnss.use_cases.upload_raw_batch import UploadGnssRawBatch
from app.infrastructure.database.connection import get_db
from app.infrastructure.repositories.gnss_raw_repository import (
    SQLAlchemyGnssRawRepository,
)


from app.application.gnss.use_cases.analyze_live import AnalyzeGnssLive
from app.application.gnss.use_cases.analyze_replay import AnalyzeGnssReplay
from app.application.gnss.use_cases.run_demo_replay import RunGnssDemoReplay
from app.core.errors import APIError
from app.infrastructure.gnss.demo_dataset_loader import GnssDemoDatasetError
from app.infrastructure.gnss.model_loader import GnssModelLoadError
from app.presentation.authentication.dependencies import require_permissions


router = APIRouter(tags=["GNSS"])

# Shared instance preserves live persistence between API requests.
_live_analyzer = AnalyzeGnssLive()


@router.post(
    "/gnss/analyze/live",
    response_model=GnssLiveResponse,
)
def analyze_gnss_live(
        request: GnssLiveRecord,
        principal: Principal = Depends(require_permissions("driver:access")),
):
    try:
        return _live_analyzer.execute(request)
    except GnssModelLoadError as exc:
        raise APIError(
            503,
            "gnss_model_unavailable",
            "The GNSS anomaly detection model is currently unavailable.",
        ) from exc


@router.post(
    "/gnss/analyze/replay",
    response_model=GnssReplayResponse,
)
def analyze_gnss_replay(
        request: GnssReplayRequest,
        principal: Principal = Depends(require_permissions("analysis:view")),
):
    try:
        return AnalyzeGnssReplay().execute(request)
    except GnssModelLoadError as exc:
        raise APIError(
            503,
            "gnss_model_unavailable",
            "The GNSS anomaly detection model is currently unavailable.",
        ) from exc


@router.get(
    "/gnss/demo/replay",
    response_model=GnssReplayResponse,
)
def run_gnss_demo_replay(
        principal: Principal = Depends(require_permissions("driver:access")),
):
    try:
        return RunGnssDemoReplay().execute()
    except GnssDemoDatasetError as exc:
        raise APIError(
            503,
            "gnss_demo_dataset_unavailable",
            "The GNSS demonstration dataset is currently unavailable.",
        ) from exc
    except GnssModelLoadError as exc:
        raise APIError(
            503,
            "gnss_model_unavailable",
            "The GNSS anomaly detection model is currently unavailable.",
        ) from exc



@router.post(
    "/gnss/raw/batches",
    response_model=GnssRawBatchResponse,
)
def upload_gnss_raw_batch(
        request: GnssRawBatchRequest,
        principal: Principal = Depends(require_permissions("driver:access")),
        db: Session = Depends(get_db),
):
    repository = SQLAlchemyGnssRawRepository(db)
    use_case = UploadGnssRawBatch(repository)

    return use_case.execute(request, principal)