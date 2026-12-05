from pathlib import Path

import joblib
import pandas as pd
from sklearn.ensemble import IsolationForest


ROOT = Path(__file__).resolve().parents[2]

DATASET = ROOT / "datasets" / "processed" / "dynamic_spoofing_model_dataset.csv"
MODEL_OUTPUT = ROOT / "models" / "signalshield_prototype_v2_candidate.joblib"
EVALUATION_OUTPUT = ROOT / "datasets" / "interim" / "gnss_model_v2_candidate_evaluation.csv"

FEATURES = [
    "satellite_count",
    "horizontal_accuracy_m",
    "speed_accuracy_mps",
]

TRAINING_SESSIONS = ["dynamic_01", "dynamic_02"]


def main():
    data = pd.read_csv(DATASET)

    required = ["session_id", *FEATURES]
    missing_columns = sorted(set(required) - set(data.columns))
    if missing_columns:
        raise ValueError(f"Missing dataset columns: {missing_columns}")

    if data[required].isna().any().any():
        raise ValueError("Training data contains missing feature values.")

    training_data = data[data["session_id"].isin(TRAINING_SESSIONS)].copy()

    if training_data.empty:
        raise ValueError("No records found for the selected training sessions.")

    X_train = training_data[FEATURES].astype(float)

    model = IsolationForest(
        n_estimators=200,
        contamination="auto",
        max_samples="auto",
        max_features=1.0,
        bootstrap=False,
        n_jobs=-1,
        random_state=42,
    )

    model.fit(X_train)

    # Evaluate each session independently. No labels are assumed.
    evaluation = data[["session_id"]].copy()
    evaluation["prediction"] = model.predict(data[FEATURES].astype(float))
    evaluation["decision_score"] = model.decision_function(
        data[FEATURES].astype(float)
    )
    evaluation["is_anomaly"] = evaluation["prediction"] == -1

    summary = (
        evaluation.groupby("session_id")
        .agg(
            records=("is_anomaly", "size"),
            anomalies=("is_anomaly", "sum"),
            mean_decision_score=("decision_score", "mean"),
        )
        .reset_index()
    )

    summary["anomaly_rate_percent"] = (
        summary["anomalies"] / summary["records"] * 100
    )

    bundle = {
        "model": model,
        "features": FEATURES,
        "algorithm": "IsolationForest",
        "version": "SignalShield Prototype V2 Candidate",
        "random_state": 42,
        "training_sessions": TRAINING_SESSIONS,
        "training_records": len(training_data),
        "training_description": (
            "Experimental Jammertest reference sessions; "
            "labels are unverified. Retrained without receiver vertical velocity."
        ),
        "alert_persistence_records": 5,
    }

    MODEL_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    EVALUATION_OUTPUT.parent.mkdir(parents=True, exist_ok=True)

    joblib.dump(bundle, MODEL_OUTPUT)
    summary.to_csv(EVALUATION_OUTPUT, index=False)

    print("Candidate model trained successfully.")
    print(f"Training records: {len(training_data)}")
    print(f"Training sessions: {TRAINING_SESSIONS}")
    print(f"Features: {FEATURES}")
    print(f"Candidate artifact: {MODEL_OUTPUT}")
    print(f"Evaluation report: {EVALUATION_OUTPUT}")
    print("\nSession evaluation:")
    print(summary.to_string(index=False))


if __name__ == "__main__":
    main()
