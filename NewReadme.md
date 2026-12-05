# SignalShield Cargo

**GNSS-Based Cargo Tracking and Spoofing Detection System**

SignalShield Cargo is a cargo monitoring application developed using Flutter, FastAPI, and PostgreSQL. It combines vehicle tracking, offline navigation, GNSS data collection, and machine-learning experimentation for detecting potentially manipulated GNSS signals.

## 1. Technologies Used

- Flutter and Dart – Android mobile application.
- Python and FastAPI – Backend APIs.
- PostgreSQL – Backend database.
- SQLite – Local mobile data storage.
- MapLibre and OpenStreetMap – Offline navigation.
- PMTiles – Offline Pakistan map.
- Scikit-learn and Random Forest – GNSS detection prototype.
- RTL-SDR Blog V3/V4 – Planned hardware integration.

## 2. Mobile Application

Implemented:
- Driver login and authentication.
- Secure token storage.
- Dashboard with journey and system status cards.
- Responsive dashboard layout.
- Navigation through GoRouter.
- Logout functionality.
- Live-tracking screen.
- GNSS dataset collection screen.
- GNSS anomaly replay screen.

## 3. Offline Pakistan Map

Implemented an offline map using MapLibre and OpenStreetMap.

Completed work:
- Prepared the Pakistan map in PMTiles format (approximately 267 MB).
- Configured local map storage on Android.
- Integrated offline map rendering.
- Configured offline font rendering.
- Added vehicle location display.
- Added local map navigation functionality.

## 4. Petrol Stations and Map Routes

Prepared a local petrol station GeoJSON dataset containing approximately 3,806 point features.

Implemented:
- Local petrol station database using SQLite.
- Petrol station markers on the map.
- Station information popup.
- Get Direction functionality.
- Blue route drawing.
- Route distance calculation.
- Offline access to stored petrol station information.

## 5. GNSS Data Collection

Created a dedicated GNSS dataset collection module in Flutter.

Implemented:
- Start and stop collection sessions.
- Phone-based GNSS location collection.
- UTC timestamps.
- Latitude and longitude.
- Altitude and horizontal accuracy.
- Speed and heading information.
- Accuracy measurements where available.
- Mock-location indicator.
- Local SQLite storage.

Also integrated GNSS measurement state access into the live-tracking screen.

## 6. GNSS Dataset Preparation

Used the Jammertest 2024 dataset for spoofing-related experimentation.

Completed:
- Extracted dynamic GNSS scenarios.
- Processed navigation records.
- Converted coordinate values.
- Checked GNSS fix types and satellite counts.
- Checked horizontal accuracy and speed.
- Combined three dynamic sessions.
- Inspected missing and invalid records.
- Checked duplicate session/timestamp records.

Combined dataset:

```text
dynamic_spoofing_combined.csv
```

Total records: **4,851**

Additional planned dataset sources include TEXBAT and OAKBAT.

## 7. Machine Learning Model

Developed and successfully trained an initial Random Forest candidate model.

Training details:

| Item | Result |
|---|---|
| Model | Random Forest |
| Training records | 3,875 |
| Training sessions | dynamic_01, dynamic_02 |
| Features | 3 |
| Model format | Joblib |

Features used:
- Satellite count.
- Horizontal positioning accuracy.
- Speed accuracy.

Generated model:

```text
backend/models/signalshield_prototype_v2_candidate.joblib
```

Generated evaluation report:

```text
backend/datasets/interim/
gnss_model_v2_candidate_evaluation.csv
```

## 8. GNSS Anomaly Replay and Backend

Implemented backend and mobile components for GNSS replay.

Completed:
- GNSS replay API schemas.
- Latitude and longitude validation.
- Demo replay dataset preparation.
- Mobile GNSS analysis service.
- Backend communication for replay data.
- GNSS measurement API schema development.

Backend authentication includes:
- Login.
- Current-user information.
- Password change.
- Logout.
- JWT-based authentication.

## 9. Security Alerts and Map Monitoring

Developed the foundation for GNSS anomaly detection and security monitoring.

The intended detection workflow is:

```text
GNSS Data
    |
    v
Feature Extraction
    |
    v
Random Forest Model
    |
    v
Anomaly Decision
    |
    v
Alert Confirmation
    |
    v
Security Alert
```

The project includes alert-related backend permissions and dashboard monitoring areas. Full live alert-marker integration on the offline map remains to be completed and verified.

## 10. Offline Data Handling

Implemented local storage for GNSS collection and petrol station data.

The offline architecture allows:
- Local map access without internet.
- Access to stored petrol station information.
- GNSS data collection and local storage.

Backend synchronization and reliable upload of pending records remain further integration work.

## 11. Hardware Integration

Included RTL-SDR Blog V3/V4 in the system's hardware design.

The dashboard includes an RTL-SDR connection status indicator. Physical SDR signal acquisition and integration with the detection pipeline remain future implementation work.

---

## 12. Project Summary

SignalShield Cargo currently includes:

- Flutter-based cargo driver application.
- FastAPI backend.
- PostgreSQL database integration.
- Driver authentication.
- Responsive dashboard.
- Live-tracking functionality.
- Offline Pakistan map using MapLibre and PMTiles.
- Local petrol station database and map markers.
- Route drawing and distance calculation.
- GNSS dataset collection.
- GNSS measurement integration.
- Jammertest dataset preprocessing.
- Initial Random Forest candidate model.
- GNSS anomaly replay functionality.
- Foundation for security alerts and map-based monitoring.

**Project direction:** Develop an integrated cargo monitoring system that combines offline navigation, GNSS data collection, machine-learning-based anomaly detection, and RTL-SDR hardware monitoring.