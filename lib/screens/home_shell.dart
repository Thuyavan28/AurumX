import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/market_controller.dart';
import '../utils/app_colors.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'markets_screen.dart';
import 'predictions_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;

  static const _tabs = [
    _TabSpec('Home', Icons.diamond_outlined, Icons.diamond_rounded),
    _TabSpec('Markets', Icons.public_outlined, Icons.public_rounded),
    _TabSpec('History', Icons.show_chart_rounded, Icons.show_chart_rounded),
    _TabSpec('Forecast', Icons.auto_graph_outlined, Icons.auto_graph_rounded),
    _TabSpec('Settings', Icons.tune_outlined, Icons.tune_rounded),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final market = context.read<MarketController>();
      market.startAutoRefresh();
      if (!market.hasData) market.refresh(initial: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final market = context.read<MarketController>();
    switch (state) {
      case AppLifecycleState.resumed:
        market.onResumed();
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        market.onPaused();
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onSelectTab: (tab) => setState(() => _index = tab)),
          const MarketsScreen(),
          const HistoryScreen(),
          const PredictionsScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: _AurumNavBar(
        index: _index,
        tabs: _tabs,
        onSelected: (value) => setState(() => _index = value),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class _AurumNavBar extends StatelessWidget {
  const _AurumNavBar({
    required this.index,
    required this.tabs,
    required this.onSelected,
  });

  final int index;
  final List<_TabSpec> tabs;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final background =
        isLight ? AppColors.lightSurface : AppColors.secondaryBackground;
    final borderColor = AppColors.accentGold(theme.brightness)
        .withValues(alpha: isLight ? 0.35 : 0.28);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Container(
              height: 70,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.10 : 0.50),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: _NavItem(
                        spec: tabs[i],
                        selected: i == index,
                        onTap: () => onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _TabSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final goldText = AppColors.accentGold(theme.brightness);
    final inactiveColor = theme.colorScheme.onSurface.withValues(alpha: 0.54);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: selected ? 16 : 12,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.gold
                    : (isLight
                        ? Colors.transparent
                        : Colors.transparent),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                selected ? spec.activeIcon : spec.icon,
                size: 20,
                color: selected ? AppColors.background : inactiveColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              spec.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: 0.2,
                color: selected ? goldText : inactiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
