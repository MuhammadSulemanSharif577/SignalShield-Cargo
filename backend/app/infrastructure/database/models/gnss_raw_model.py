from datetime import datetime

from sqlalchemy import (
    BigInteger,
    DateTime,
    Float,
    ForeignKey,
    Index,
    Integer,
    String,
    UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.core.time import utcnow
from app.infrastructure.database.base import Base


class GnssRawSessionModel(Base):
    __tablename__ = "gnss_raw_sessions"

    __table_args__ = (
        Index("idx_gnss_raw_sessions_driver", "driver_id", "start_time"),
    )

    session_id: Mapped[str] = mapped_column(String(128), primary_key=True)
    # Keep the original binding even if the journey is later deleted.
    journey_id: Mapped[str | None] = mapped_column(String(64))

    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="RESTRICT"),
        nullable=False,
        index=True,
    )

    driver_id: Mapped[str] = mapped_column(
        ForeignKey("drivers.id", ondelete="RESTRICT"),
        nullable=False,
    )

    start_time: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
    )

    end_time: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
    )

    status: Mapped[str] = mapped_column(
        String(16),
        nullable=False,
        default="active",
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utcnow,
    )

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utcnow,
        onupdate=utcnow,
    )


class GnssRawEpochModel(Base):
    __tablename__ = "gnss_raw_epochs"

    __table_args__ = (
        UniqueConstraint(
            "session_id",
            "client_epoch_id",
            name="uq_gnss_raw_epoch_client_id",
        ),
        Index("idx_gnss_raw_epochs_session", "session_id"),
        Index("idx_gnss_raw_epochs_timestamp", "timestamp"),
    )

    epoch_id: Mapped[int] = mapped_column(
        Integer,
        primary_key=True,
        autoincrement=True,
    )

    session_id: Mapped[str] = mapped_column(
        ForeignKey("gnss_raw_sessions.session_id", ondelete="CASCADE"),
        nullable=False,
    )

    client_epoch_id: Mapped[int] = mapped_column(
        BigInteger,
        nullable=False,
    )

    timestamp: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
    )

    clock_time_nanos: Mapped[int | None] = mapped_column(BigInteger)
    full_bias_nanos: Mapped[int | None] = mapped_column(BigInteger)
    bias_nanos: Mapped[float | None] = mapped_column(Float)
    drift_nanos_per_second: Mapped[float | None] = mapped_column(Float)

    hardware_clock_discontinuity_count: Mapped[int | None] = mapped_column(
        Integer,
    )

    measurement_count: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
    )

    event_elapsed_realtime_nanos: Mapped[int | None] = mapped_column(
        BigInteger,
    )

    location_elapsed_realtime_nanos: Mapped[int | None] = mapped_column(
        BigInteger,
    )

    location_timestamp_ms: Mapped[int | None] = mapped_column(BigInteger)
    location_latitude: Mapped[float | None] = mapped_column(Float)
    location_longitude: Mapped[float | None] = mapped_column(Float)
    location_altitude: Mapped[float | None] = mapped_column(Float)

    location_horizontal_accuracy_m: Mapped[float | None] = mapped_column(
        Float,
    )

    location_speed_mps: Mapped[float | None] = mapped_column(Float)
    location_speed_accuracy_mps: Mapped[float | None] = mapped_column(Float)
    location_satellite_count: Mapped[int | None] = mapped_column(Integer)

    location_time_difference_nanos: Mapped[int | None] = mapped_column(
        BigInteger,
    )


class GnssRawMeasurementModel(Base):
    __tablename__ = "gnss_raw_measurements"

    __table_args__ = (
        Index("idx_gnss_raw_measurements_epoch", "epoch_id"),
    )

    measurement_id: Mapped[int] = mapped_column(
        Integer,
        primary_key=True,
        autoincrement=True,
    )

    epoch_id: Mapped[int] = mapped_column(
        ForeignKey("gnss_raw_epochs.epoch_id", ondelete="CASCADE"),
        nullable=False,
    )

    svid: Mapped[int] = mapped_column(Integer, nullable=False)
    constellation_type: Mapped[int] = mapped_column(Integer, nullable=False)
    time_offset_nanos: Mapped[float] = mapped_column(Float, nullable=False)
    state: Mapped[int] = mapped_column(Integer, nullable=False)
    cn0_db_hz: Mapped[float] = mapped_column(Float, nullable=False)

    pseudorange_rate_mps: Mapped[float] = mapped_column(
        Float,
        nullable=False,
    )

    pseudorange_rate_uncertainty_mps: Mapped[float] = mapped_column(
        Float,
        nullable=False,
    )

    accumulated_delta_range_state: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
    )

    accumulated_delta_range_m: Mapped[float] = mapped_column(
        Float,
        nullable=False,
    )

    accumulated_delta_range_uncertainty_m: Mapped[float] = mapped_column(
        Float,
        nullable=False,
    )

    carrier_frequency_hz: Mapped[float | None] = mapped_column(Float)

    received_sv_time_nanos: Mapped[int] = mapped_column(
        BigInteger,
        nullable=False,
    )

    received_sv_time_uncertainty_nanos: Mapped[int] = mapped_column(
        BigInteger,
        nullable=False,
    )

    multipath_indicator: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
    )
