import math
import random

import pytest
from fastapi.testclient import TestClient

from main import app

client = TestClient(app)


def synthetic_closes(count: int = 400, start: float = 1800.0) -> list[float]:
    random.seed(7)
    price = start
    values = []
    for i in range(count):
        drift = 0.0004 * math.sin(i / 20)
        noise = random.uniform(-0.006, 0.006)
        price *= math.exp(drift + noise)
        values.append(round(price, 2))
    return values


def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_predict_returns_complete_payload():
    payload = {
        "metal": "gold",
        "horizon_days": 30,
        "closes": synthetic_closes(),
        "spot_usd_per_oz": 3570.2,
    }
    response = client.post("/predict", json=payload)
    assert response.status_code == 200, response.text
    body = response.json()

    assert body["target_price"] > 0
    assert body["lower"] <= body["target_price"] <= body["upper"]
    assert len(body["path"]) == 31
    assert body["metrics"]["test_points"] > 0
    assert 0 <= body["metrics"]["direction_accuracy"] <= 1
    assert body["data_points"] == len(payload["closes"])
    assert "not financial advice" in body["disclaimer"].lower()


def test_predict_rejects_short_series():
    payload = {
        "metal": "silver",
        "horizon_days": 7,
        "closes": [30.0] * 20,
        "spot_usd_per_oz": 41.0,
    }
    response = client.post("/predict", json=payload)
    assert response.status_code == 422


def test_predict_rejects_non_positive_prices():
    closes = synthetic_closes(200)
    closes[10] = -1
    payload = {
        "metal": "gold",
        "horizon_days": 7,
        "closes": closes,
        "spot_usd_per_oz": 3570.2,
    }
    response = client.post("/predict", json=payload)
    assert response.status_code == 422


@pytest.mark.parametrize("horizon", [1, 7, 90])
def test_predict_supports_horizons(horizon):
    payload = {
        "metal": "gold",
        "horizon_days": horizon,
        "closes": synthetic_closes(500),
        "spot_usd_per_oz": 3570.2,
    }
    response = client.post("/predict", json=payload)
    assert response.status_code == 200, response.text
    assert len(response.json()["path"]) == horizon + 1
