import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:aurumx/utils/app_colors.dart';
import 'package:aurumx/widgets/aurum_logo.dart';

void main() {
  testWidgets('AurumLogo renders at full progress', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: Center(child: AurumLogo(size: 120)),
        ),
      ),
    );
    expect(find.byType(AurumLogo), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AurumLogo renders mid draw-on animation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: AurumLogo(size: 90, progress: 0.5)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('MetallicText shows the wordmark', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: MetallicText('AurumX')),
        ),
      ),
    );
    expect(find.text('AurumX'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shimmering wordmark animates without errors', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: MetallicText('AurumX', shimmer: true)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });
}
