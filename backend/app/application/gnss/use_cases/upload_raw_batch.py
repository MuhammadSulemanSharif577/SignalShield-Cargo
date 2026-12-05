from app.application.gnss.raw_schemas import (
    GnssRawBatchRequest,
    GnssRawBatchResponse,
)
from app.application.authentication.use_cases.access_service import Principal
from app.core.errors import APIError
from app.infrastructure.repositories.gnss_raw_repository import (
    SQLAlchemyGnssRawRepository,
)


class UploadGnssRawBatch:
    def __init__(self, repository: SQLAlchemyGnssRawRepository):
        self.repository = repository

    def execute(
        self,
        request: GnssRawBatchRequest,
        principal: Principal,
    ) -> GnssRawBatchResponse:
        user_id = principal.user.id
        driver_id = principal.user.driver_id

        if user_id is None or not driver_id:
            raise APIError(
                403,
                "driver_profile_required",
                "A linked driver profile is required to upload raw GNSS data.",
            )

        result = self.repository.save_batch(
            request=request,
            user_id=user_id,
            driver_id=driver_id,
        )

        return GnssRawBatchResponse(**result)
