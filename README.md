<div align="center">

<img src="./docs/aurumx-hero.svg" alt="AurumX — Global Gold & Silver Intelligence" width="100%" />

<br />

[![Flutter](https://img.shields.io/badge/Flutter-3.50.1-F5C518?style=for-the-badge&logo=flutter&logoColor=080A0E&labelColor=11151C)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.14-F5C518?style=for-the-badge&logo=dart&logoColor=080A0E&labelColor=11151C)](https://dart.dev)
[![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20Chrome%20Web-16C784?style=for-the-badge&labelColor=11151C)](#direct-apk-download)
[![Tests](https://img.shields.io/badge/Tests-47%20Passed-16C784?style=for-the-badge&labelColor=11151C)](#verification)
[![Markets](https://img.shields.io/badge/Global%20Markets-128%20Countries-F5C518?style=for-the-badge&labelColor=11151C)](#global-markets--search)

<p>
  <strong>Live precious-metal bullion intelligence for Gold &amp; Silver</strong> — featuring dual <code>1g</code> &amp; <code>1 Carat (8g)</code> pricing, 128 searchable country markets, a Smart Buy timing comparison guide, multi-horizon price &amp; rate forecasts, and past-year rates back to 2000.
</p>

</div>

<img src="./docs/aurumx-pulse.svg" alt="Gold Divider" width="100%" />

## Direct APK Download

Install **AurumX** directly on any Android device (`Android 7.0+ / minSdk 24`):

| Artifact | Size | Direct Link |
| --- | --- | --- |
| **Standalone Release APK (52.5 MB)** | `55,040,461` bytes | [**Download `AurumX-v1.0.0.apk`**](https://github.com/Thuyavan28/AurumX/raw/main/AurumX-v1.0.0.apk) · ([Repo File](./AurumX-v1.0.0.apk)) |
| **Gradle build output** | `55,040,461` bytes | `build/app/outputs/flutter-apk/app-release.apk` |

> [!TIP]
> On Android, tap the downloaded `AurumX-v1.0.0.apk` file and allow installation from your browser/files app if prompted.

---

## Key Features

| Module | What AurumX Delivers |
| --- | --- |
| **Live Spot + Dual `1g` & `8g` Carat** | Live **Gold (24K)** & **Silver (999)** rates in `Per Gram (1g)`, `Per Carat (8g)`, or `Per Troy Oz`, plus an instant toggle to display **1g and 1 Carat (8g) side-by-side** across spot, retail, markets, and forecasts. |
| **128 Countries + Live Search** | Instant search across **128 global markets** by country name, ISO code, or currency, backed by 160+ live FX rates and purity breakdowns (`24K`, `22K`, `18K`, `14K`). |
| **Smart Buy Advisor** | Answers **"When is the best time to buy Gold or Silver?"** with a live **Gold vs. Silver Buy Timing Comparison Table**, dip buy targets, DCA/entry guidance, and 1-tap dip alert creation. |
| **Price & Rate Forecast** | Projections across **Tomorrow, 7D, 30D, 3M, and 6M** showing exact projected price, price increase/decrease (`+/-`), percentage rate (`+/- %`), 80% uncertainty band, and back-tested accuracy. |
| **Past Years Rates (2000–2026)** | Interactive **1D / 1W / 1M / 3M / 6M / 1Y / 5Y / MAX** charts plus an annual **Gold & Silver Past Years Table** comparing year-by-year amounts and YoY% changes back to 2000. |
| **Local Price Alerts** | Persistent alerts (SQLite on Android, `SharedPreferences` on Web) for price thresholds or daily `%` swings with local trigger history. |
| **Minted 3D Bullion Splash & Themes** | 3D rotating gold bullion coin launch animation with 72-tooth reeded rim and specular glint across **Aurum Dark**, **Midnight**, and **Daylight** themes. |

---

## Architecture & Data Flow

```mermaid
flowchart LR
    A["gold-api.com (Live Spot)"] --> D["MarketService"]
    B["xaus.com (Spot, Ratio & History)"] --> D
    C["open.er-api.com + frankfurter.dev (160+ FX & Historical FX)"] --> D
    D --> E["CacheService (Offline Fallback)"]
    D --> F["MarketController & HistoryController"]
    F --> G["AdvisorEngine (Best Time to Buy)"]
    F --> H["ForecastEngine (Multi-Horizon Rates)"]
    F --> I["PastYears (2000-2026 Table)"]
    F --> J["AlertsController (SQLite / Web Storage)"]
```

### Weight Units Supported

* **Gram (`1g`)** — standard metric bullion rate
* **Carat (`8g`)** — `1 carat = 8 grams` (`PriceUnit.carat`), convertible individually or shown alongside `1g` via **Show gram & carat (8g) together**
* **Troy Ounce (`31.1034768g`)** — international benchmark troy ounce

---

## Project Structure

```text
lib/
  main.dart                     App bootstrap, platform-safe init & providers
  app.dart                      MaterialApp & theme configuration
  data/countries.dart           128 global markets + instant search helper
  models/                       Metal, Country, AppSettings (PriceUnit), History, Prediction, Advisor, Alert
  services/
    api_client.dart             Web/IO-safe HTTP client with retries & friendly errors
    live_market_api.dart        gold-api.com, xaus.com & open.er-api.com integration
    market_service.dart         Spot alignment, 160+ FX merge, caching, unit/purity math
    historical_fx_service.dart  ECB historical daily FX conversion
    forecast_engine.dart        Log-linear + Holt smoothing projections & back-testing
    advisor_engine.dart         Gold & Silver timing heuristic & support/resistance
    alert_database*.dart        SQLite on Android/Desktop, SharedPreferences on Web
    notification_service.dart   Local notifications (Android) with Web safety guard
  state/                        ChangeNotifier controllers
  screens/                      Splash, HomeShell, Home, Markets, Country, History, Predictions, Advisor, Compare, Alerts, Settings
  utils/                        Gold palette, theme, constants, formatters, indicators, past_rates
  widgets/                      Minted AurumLogo, cards, charts, sparkline, unit pill, badges
docs/                           Animated SVG assets for README
test/                           Unit & widget tests (47 passing)
```

---

## Running Locally

### 1. Prerequisites

* **Flutter** `3.50.1+` / **Dart** `3.14+`
* **Android SDK** (for APK builds) or **Google Chrome** (for Web)

### 2. Run on Chrome (Web)

```powershell
flutter pub get
flutter run -d chrome --web-port=8081
```

### 3. Run or Build for Android

```powershell
flutter pub get
flutter run
flutter build apk --release
```

The release APK is generated at `build\app\outputs\flutter-apk\app-release.apk` (also copied to [`AurumX-v1.0.0.apk`](./AurumX-v1.0.0.apk)).

---

## Verification

| Check | Command | Result |
| --- | --- | --- |
| Static Analysis | `dart analyze` | **No issues found** |
| Unit & Widget Tests | `flutter test` | **47 tests passed** |
| Android Release APK | `flutter build apk --release` | **Built (`52.5 MB` / `55,040,461` bytes)** |

---

## Disclaimer

AurumX provides market estimates and statistical projections for informational purposes only, not financial or investment advice. Always confirm live rates with a local bullion dealer before buying or selling.

<div align="center">
  <img src="./docs/aurumx-pulse.svg" alt="AurumX Footer Divider" width="100%" />
</div>
