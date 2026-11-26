"""AurumX optional forecasting backend.

A small FastAPI service that fits a RandomForest on daily gold/silver closes
and returns a forecast with a back-tested error estimate. The Flutter app is
fully functional without it; this is for people who want a heavier model.

Run from this folder:
    python -m venv .venv
    .venv\\Scripts\\activate        (Windows)
    pip install -r requirements.txt
    uvicorn main:app --host 0.0.0.0 --port 8000
"""

from __future__ import annotations

import math
from datetime import datetime, timezone
from typing import Literal

import numpy as np
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from sklearn.ensemble import RandomForestRegressor

MIN_POINTS = 60
MAX_POINTS = 4000

app = FastAPI(
    title="AurumX Forecast API",
    version="1.0.0",
    description=(
        "Optional RandomForest forecasting service for the AurumX Android app. "
        "Educational use only; not financial advice."
    ),
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


class PredictRequest(BaseModel):
    metal: Literal["gold", "silver"] = "gold"
    horizon_days: int = Field(default=30, ge=1, le=180)
    closes: list[float] = Field(..., min_length=MIN_POINTS, max_length=MAX_POINTS)
    spot_usd_per_oz: float = Field(..., gt=0)


class Metrics(BaseModel):
    mae: float
    rmse: float
    mape: float
    direction_accuracy: float
    test_points: int


class PredictResponse(BaseModel):
    metal: str
    horizon_days: int
    model: str
    target_price: float
    lower: float
    upper: float
    spot_usd_per_oz: float
    change_pct: float
    metrics: Metrics
    data_points: int
    trained_at: str
    path: list[dict]
    disclaimer: str


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "service": "aurumx-forecast", "version": "1.0.0"}


def _features(log_prices: np.ndarray, horizon: int) -> tuple[np.ndarray, np.ndarray]:
    rows: list[list[float]] = []
    targets: list[float] = []
    for t in range(30, len(log_prices) - horizon):
        window = log_prices[max(0, t - 60) : t + 1]
        rows.append(
            [
                log_prices[t] - log_prices[t - 1],
                log_prices[t] - log_prices[t - 5],
                log_prices[t] - log_prices[t - 20],
                log_prices[t] - float(window.mean()),
            ]
        )
        targets.append(log_prices[t + horizon] - log_prices[t])
    return np.asarray(rows, dtype=float), np.asarray(targets, dtype=float)


def _latest_features(log_prices: np.ndarray) -> np.ndarray:
    t = len(log_prices) - 1
    window = log_prices[max(0, t - 60) : t + 1]
    return np.asarray(
        [[
            log_prices[t] - log_prices[t - 1],
            log_prices[t] - log_prices[t - 5],
            log_prices[t] - log_prices[t - 20],
            log_prices[t] - float(window.mean()),
        ]],
        dtype=float,
    )


def _backtest(closes: np.ndarray, horizon: int) -> Metrics:
    log_prices = np.log(closes)
    x, y = _features(log_prices, horizon)
    if len(x) < 20:
        return Metrics(mae=0, rmse=0, mape=0, direction_accuracy=0.5, test_points=0)

    split = max(10, int(len(x) * 0.8))
    x_train, y_train = x[:split], y[:split]
    x_test, y_test = x[split:], y[split:]

    model = RandomForestRegressor(
        n_estimators=120,
        max_depth=6,
        min_samples_leaf=4,
        random_state=42,
        n_jobs=-1,
    )
    model.fit(x_train, y_train)
    predicted_returns = model.predict(x_test)

    # Reconstruct price errors on the matching slice of the series.
    offset = 30 + split
    base = closes[offset : offset + len(predicted_returns)]
    predicted = base * np.exp(predicted_returns)
    actual = base * np.exp(y_test)

    errors = predicted - actual
    mae = float(np.mean(np.abs(errors)))
    rmse = float(math.sqrt(float(np.mean(errors**2))))
    mape = float(np.mean(np.abs(errors) / np.maximum(actual, 1e-9)) * 100)

    direction_hits = 0
    checks = 0
    for i in range(1, len(predicted_returns)):
        if abs(predicted_returns[i] - predicted_returns[i - 1]) < 1e-9:
            continue
        if abs(y_test[i] - y_test[i - 1]) < 1e-9:
            continue
        checks += 1
        if np.sign(predicted_returns[i] - predicted_returns[i - 1]) == np.sign(
            y_test[i] - y_test[i - 1]
        ):
            direction_hits += 1

    return Metrics(
        mae=mae,
        rmse=rmse,
        mape=mape,
        direction_accuracy=direction_hits / checks if checks else 0.5,
        test_points=int(len(x_test)),
    )


@app.post("/predict", response_model=PredictResponse)
def predict(request: PredictRequest) -> PredictResponse:
    closes = np.asarray(request.closes, dtype=float)
    if not np.all(np.isfinite(closes)) or np.any(closes <= 0):
        raise HTTPException(status_code=422, detail="All closes must be positive numbers.")
    if len(closes) < MIN_POINTS:
        raise HTTPException(
            status_code=422,
            detail=f"At least {MIN_POINTS} daily closes are required.",
        )

    horizon = request.horizon_days
    log_prices = np.log(closes)
    x, y = _features(log_prices, horizon)
    if len(x) < 15:
        raise HTTPException(
            status_code=422,
            detail="Not enough history for this horizon. Use a shorter horizon.",
        )

    model = RandomForestRegressor(
        n_estimators=250,
        max_depth=8,
        min_samples_leaf=3,
        random_state=42,
        n_jobs=-1,
    )
    model.fit(x, y)

    features = _latest_features(log_prices)
    tree_predictions = np.asarray(
        [tree.predict(features)[0] for tree in model.estimators_]
    )
    expected_return = float(tree_predictions.mean())
    lower_return = float(np.quantile(tree_predictions, 0.10))
    upper_return = float(np.quantile(tree_predictions, 0.90))

    spot = request.spot_usd_per_oz
    target = spot * math.exp(expected_return)
    lower = spot * math.exp(lower_return)
    upper = spot * math.exp(upper_return)

    path = []
    for step in range(horizon + 1):
        fraction = step / horizon
        value = spot * math.exp(expected_return * fraction)
        spread = (upper - lower) / 2 * math.sqrt(fraction)
        path.append(
            {
                "price": value,
                "lower": max(0.0, value - spread),
                "upper": value + spread,
            }
        )

    metrics = _backtest(closes, horizon)

    return PredictResponse(
        metal=request.metal,
        horizon_days=horizon,
        model="RandomForest (log returns)",
        target_price=target,
        lower=lower,
        upper=upper,
        spot_usd_per_oz=spot,
        change_pct=(target - spot) / spot * 100,
        metrics=metrics,
        data_points=int(len(closes)),
        trained_at=datetime.now(timezone.utc).isoformat(),
        path=path,
        disclaimer=(
            "Statistical projection from historical prices only. "
            "Not financial advice; accuracy is not guaranteed."
        ),
    )
