
from dataclasses import dataclass
from datetime import datetime

PERSISTENCE_THRESHOLD = 5
MAXIMUM_RECORD_GAP_SECONDS = 2.0


@dataclass(frozen=True)
class DetectionRecord:
    timestamp: datetime
    is_anomaly: bool
    decision_score: float


@dataclass(frozen=True)
class PersistentAlertEpisode:
    episode_number: int
    started_at: datetime
    ended_at: datetime
    record_count: int
    duration_seconds: float
    median_decision_score: float


def apply_persistence(
        records: list[DetectionRecord],
        threshold: int = PERSISTENCE_THRESHOLD,
        max_gap_seconds: float = MAXIMUM_RECORD_GAP_SECONDS,
) -> tuple[list[bool], list[PersistentAlertEpisode]]:
    if threshold < 1:
        raise ValueError("Persistence threshold must be at least 1.")

    if max_gap_seconds <= 0:
        raise ValueError("Maximum record gap must be positive.")

    import statistics

    persistent_flags = [False] * len(records)
    episodes = []
    run = []

    def finish_run():
        if len(run) >= threshold:
            for index, _ in run:
                persistent_flags[index] = True

            episode_records = [record for _, record in run]
            scores = [
                record.decision_score for record in episode_records
            ]

            episodes.append(
                PersistentAlertEpisode(
                    episode_number=len(episodes) + 1,
                    started_at=episode_records[0].timestamp,
                    ended_at=episode_records[-1].timestamp,
                    record_count=len(episode_records),
                    duration_seconds=(
                            episode_records[-1].timestamp
                            - episode_records[0].timestamp
                    ).total_seconds(),
                    median_decision_score=statistics.median(scores),
                )
            )

        run.clear()

    previous_timestamp = None

    for index, record in enumerate(records):
        if previous_timestamp is not None:
            gap = (record.timestamp - previous_timestamp).total_seconds()

            if gap <= 0:
                raise ValueError(
                    "Detection records must have increasing timestamps."
                )

            if gap > max_gap_seconds:
                finish_run()

        if record.is_anomaly:
            run.append((index, record))
        else:
            finish_run()

        previous_timestamp = record.timestamp

    finish_run()

    return persistent_flags, episodes


class LivePersistenceTracker:
    """Maintains anomaly persistence across successive live records."""

    def __init__(
            self,
            threshold: int = PERSISTENCE_THRESHOLD,
            maximum_gap_seconds: float = MAXIMUM_RECORD_GAP_SECONDS,
    ):
        if threshold < 1:
            raise ValueError("Persistence threshold must be at least 1.")

        if maximum_gap_seconds <= 0:
            raise ValueError("Maximum record gap must be positive.")

        self.threshold = threshold
        self.maximum_gap_seconds = maximum_gap_seconds
        self.last_timestamp: datetime | None = None
        self.consecutive_anomalies = 0
        self.alert_active = False
        self.episode_started_at: datetime | None = None

    def process(self, record: DetectionRecord) -> bool:
        if self.last_timestamp is not None:
            gap = (
                    record.timestamp - self.last_timestamp
            ).total_seconds()

            if gap <= 0:
                raise ValueError(
                    "Detection records must have increasing timestamps."
                )

            if gap > self.maximum_gap_seconds:
                self._reset_run()

        self.last_timestamp = record.timestamp

        if not record.is_anomaly:
            self._reset_run()
            return False

        if self.consecutive_anomalies == 0:
            self.episode_started_at = record.timestamp

        self.consecutive_anomalies += 1

        if self.consecutive_anomalies >= self.threshold:
            self.alert_active = True

        return self.alert_active

    def _reset_run(self) -> None:
        self.consecutive_anomalies = 0
        self.alert_active = False
        self.episode_started_at = None
