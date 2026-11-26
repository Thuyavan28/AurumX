import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/alert_database.dart';
import 'services/cache_service.dart';
import 'services/market_service.dart';
import 'services/notification_service.dart';
import 'state/advisor_controller.dart';
import 'state/alerts_controller.dart';
import 'state/history_controller.dart';
import 'state/market_controller.dart';
import 'state/prediction_controller.dart';
import 'state/settings_controller.dart';
import 'utils/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.secondaryBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  final prefs = await SharedPreferences.getInstance();
  final cache = CacheService(prefs);
  final settings = SettingsController(prefs);

  final database = await AlertDatabase.open();
  final notifications = NotificationService();
  final alerts = AlertsController(
    database: database,
    notifications: notifications,
    settings: settings,
  );
  await alerts.initialize();

  final marketService = MarketService(cache: cache);
  final market = MarketController(
    service: marketService,
    settings: settings,
    alerts: alerts,
  );
  final history = HistoryController(
    service: marketService,
    settings: settings,
  );
  final predictions = PredictionController(
    history: history,
    settings: settings,
  );
  final advisor = AdvisorController(history: history);

  runApp(
    MultiProvider(
      providers: [
        Provider<CacheService>.value(value: cache),
        ChangeNotifierProvider<SettingsController>.value(value: settings),
        ChangeNotifierProvider<AlertsController>.value(value: alerts),
        ChangeNotifierProvider<MarketController>.value(value: market),
        ChangeNotifierProvider<HistoryController>.value(value: history),
        ChangeNotifierProvider<PredictionController>.value(value: predictions),
        ChangeNotifierProvider<AdvisorController>.value(value: advisor),
      ],
      child: const AurumXApp(),
    ),
  );
}
