import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'models/app_settings.dart';
import 'screens/splash_screen.dart';
import 'state/settings_controller.dart';
import 'utils/app_colors.dart';
import 'utils/app_theme.dart';
import 'utils/constants.dart';

class AurumXApp extends StatelessWidget {
  const AurumXApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final isLight = settings.theme == AppThemeChoice.light;

    // Keep system bars legible in every theme. The splash is always dark, so
    // light icons are correct there; the light theme needs dark icons.
    final overlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: isLight
          ? AppColors.lightSurface
          : AppColors.secondaryBackground,
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarDividerColor: Colors.transparent,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(settings.theme),
        home: const SplashScreen(),
      ),
    );
  }
}
