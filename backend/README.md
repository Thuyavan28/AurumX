# AurumX Forecast Backend (optional)

A small FastAPI service that fits a `RandomForestRegressor` on daily gold or
silver closes and returns a forecast path with a back-tested error estimate.

The Android app works completely without this service. It is here for people
who want a heavier model than the on-device linear/Holt engines.

## Setup

```powershell
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000
```

Open <http://localhost:8000/docs> for the interactive API documentation.

## Endpoints

### `GET /health`

```json
{ "status": "ok", "service": "aurumx-forecast", "version": "1.0.0" }
```

### `POST /predict`

Request:

```json
{
  "metal": "gold",
  "horizon_days": 30,
  "closes": [1800.0, 1802.4, 1799.1, "..."],
  "spot_usd_per_oz": 3570.2
}
```

* `closes`: 60–4000 positive daily closes, oldest first.
* `horizon_days`: 1–180.
* `spot_usd_per_oz`: the live spot used to anchor the path.

Response (abridged):

```json
{
  "metal": "gold",
  "horizon_days": 30,
  "model": "RandomForest (log returns)",
  "target_price": 3612.44,
  "lower": 3440.1,
  "upper": 3790.8,
  "change_pct": 1.18,
  "metrics": {
    "mae": 18.4,
    "rmse": 24.1,
    "mape": 0.71,
    "direction_accuracy": 0.58,
    "test_points": 40
  },
  "data_points": 365,
  "trained_at": "2026-11-26T10:00:00+00:00",
  "path": [{ "price": 3570.2, "lower": 3570.2, "upper": 3570.2 }],
  "disclaimer": "Statistical projection ... Not financial advice."
}
```

## How the model works

1. Log-transform the closes.
2. Build features at each day: 1-day, 5-day and 20-day log returns plus the
   deviation from the 60-day mean.
3. Target: the log return over `horizon_days`.
4. Fit a RandomForest (250 trees, depth 8).
5. Use the spread across trees (10th–90th percentile) as the uncertainty band.
6. Back-test on the last 20% of samples and report MAE, RMSE, MAPE and
   directional accuracy.

## Connect the app

1. Keep the server running.
2. In AurumX: **Settings → Optional forecast backend**.
3. Enter `http://10.0.2.2:8000` (Android emulator) or
   `http://<computer-ip>:8000` (physical device on the same network).
4. Tap the Wi-Fi icon to test. A green check means the next forecast will use
   the Python model.

## Tests

```powershell
python -m pytest tests -q
```

The suite covers health, a complete prediction payload, rejection of short or
non-positive series, and several horizons.

## Notes and limits

* No authentication. Run it only on a trusted local network.
* No price fetching: the app sends the closes it already has.
* Educational use only; not financial advice.
