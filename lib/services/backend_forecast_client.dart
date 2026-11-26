import '../models/metal.dart';
import '../models/prediction.dart';
import 'api_client.dart';

/// Optional bridge to the bundled FastAPI RandomForest service.
///
/// The app never depends on it: if the URL is empty or the server is down,
/// the on-device models are used instead.
class BackendForecastClient {
  BackendForecastClient({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;

  Future<PredictionResult> predict({
    required String baseUrl,
    required Metal metal,
    required ForecastHorizon horizon,
    required List<double> closes,
    required double spotUsdPerOz,
  }) async {
    final url = '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/predict';
    final json = await _client.postJson(url, {
      'metal': metal.name,
      'horizon_days': horizon.days,
      'closes': closes,
      'spot_usd_per_oz': spotUsdPerOz,
    });
    if (json is! Map) {
      throw ApiException('The forecast server returned an unexpected response.');
    }
    final map = Map<String, dynamic>.from(json);

    final target = (map['target_price'] as num?)?.toDouble();
    final lower = (map['lower'] as num?)?.toDouble();
    final upper = (map['upper'] as num?)?.toDouble();
    if (target == null || lower == null || upper == null) {
      throw ApiException('The forecast server response was incomplete.');
    }

    final metricsRaw = map['metrics'];
    final metrics = metricsRaw is Map
        ? Map<String, dynamic>.from(metricsRaw)
        : <String, dynamic>{};

    final pathRaw = map['path'];
    final path = <ForecastPoint>[];
    if (pathRaw is List) {
      for (var i = 0; i < pathRaw.length; i++) {
        final item = pathRaw[i];
        if (item is! Map) continue;
        final point = Map<String, dynamic>.from(item);
        final price = (point['price'] as num?)?.toDouble();
        if (price == null) continue;
        path.add(
          ForecastPoint(
            time: DateTime.now().add(Duration(days: i)),
            price: price,
            lower: (point['lower'] as num?)?.toDouble() ?? price,
            upper: (point['upper'] as num?)?.toDouble() ?? price,
          ),
        );
      }
    }
    if (path.isEmpty) {
      path.addAll([
        ForecastPoint(
          time: DateTime.now(),
          price: spotUsdPerOz,
          lower: spotUsdPerOz,
          upper: spotUsdPerOz,
        ),
        ForecastPoint(
          time: DateTime.now().add(Duration(days: horizon.days)),
          price: target,
          lower: lower,
          upper: upper,
        ),
      ]);
    }

    final changePct = (target - spotUsdPerOz) / spotUsdPerOz * 100;

    return PredictionResult(
      metal: metal,
      horizon: horizon,
      currentPriceUsdPerOz: spotUsdPerOz,
      targetPriceUsdPerOz: target,
      lowerUsdPerOz: lower,
      upperUsdPerOz: upper,
      changePct: changePct,
      trend: changePct > 0.35
          ? ForecastTrend.up
          : (changePct < -0.35 ? ForecastTrend.down : ForecastTrend.flat),
      modelName: map['model']?.toString() ?? 'Random forest (backend)',
      metrics: ValidationMetrics(
        mae: (metrics['mae'] as num?)?.toDouble() ?? 0,
        rmse: (metrics['rmse'] as num?)?.toDouble() ?? 0,
        mape: (metrics['mape'] as num?)?.toDouble() ?? 0,
        directionAccuracy:
            (metrics['direction_accuracy'] as num?)?.toDouble() ?? 0.5,
        testPoints: (metrics['test_points'] as num?)?.toInt() ?? 0,
      ),
      trainedAt: DateTime.tryParse(map['trained_at']?.toString() ?? '') ??
          DateTime.now(),
      dataPoints: (map['data_points'] as num?)?.toInt() ?? closes.length,
      forecastPoints: path,
      usedBackend: true,
      warnings: [
        'Random-forest estimate from the local Python service. '
            'Still a statistical projection, not advice.',
      ],
    );
  }

  Future<bool> health(String baseUrl) async {
    try {
      final url = '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/health';
      final json = await _client.getJson(url);
      return json is Map && json['status'] == 'ok';
    } on ApiException {
      return false;
    }
  }
}
