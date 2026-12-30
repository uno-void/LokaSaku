import 'package:flutter/material.dart';

import 'pages.dart';
import 'reminder_service.dart';
import 'settings_page.dart';
import 'store.dart';
import 'theme_kit.dart';
import 'tx_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SakuTabungApp());
}

class SakuTabungApp extends StatefulWidget {
  const SakuTabungApp({super.key, this.store, this.showSplash = true});

  final FinanceStore? store;
  final bool showSplash;

  @override
  State<SakuTabungApp> createState() => _SakuTabungAppState();
}

class _SakuTabungAppState extends State<SakuTabungApp>
    with WidgetsBindingObserver {
  late final FinanceStore _store;
  late final bool _ownsStore;
  late bool _splashDone;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsStore = widget.store == null;
    _splashDone = !widget.showSplash;
    _store = widget.store ?? FinanceStore();
    if (!_store.isLoaded) {
      _store.load().then((_) {
        final s = _store.settings;
        if (s.reminderEnabled) {
          ReminderService.syncDailyReminder(
            enabled: true,
            hour: s.reminderHour,
            minute: s.reminderMinute,
          );
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _store.isLoaded) {
      _store.runDueRecurringTemplates();
      _store.runAutoArchiveIfEnabled();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsStore) _store.dispose();
    super.dispose();
  }

  void _openSettings(BuildContext navContext) {
    Navigator.of(navContext).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => SettingsPage(store: _store),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final s = _store.settings;
        final palette = AppPalette.of(s.themeMode);
        return MaterialApp(
          title: 'LokaSaku',
          debugShowCheckedModeBanner: false,
          theme: palette.toMaterialTheme(),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(s.fontScale.factor),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: (!_splashDone || !_store.isLoaded)
                ? _SplashScreen(
                    key: const ValueKey('splash'),
                    palette: palette,
                    onFinished: () {
                      if (mounted && !_splashDone) {
                        setState(() => _splashDone = true);
                      }
                    },
                  )
                : Builder(
                    key: const ValueKey('shell'),
                    builder: (innerContext) => _MainShell(
                      store: _store,
                      palette: palette,
                      tab: _tab,
                      onSelectTab: (i) => setState(() => _tab = i),
                      onAddTx: () => showAddTransactionSheet(
                        innerContext,
                        _store,
                        palette,
                      ),
                      onOpenSettings: () => _openSettings(innerContext),
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen({
    super.key,
    required this.palette,
    required this.onFinished,
  });

  final AppPalette palette;
  final VoidCallback onFinished;

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _textFade;
  late final Animation<double> _barProgress;
  late final Animation<double> _footerFade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _logoFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.48, curve: Curves.easeOutCubic),
      ),
    );
    _textFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.14, 0.52, curve: Curves.easeOut),
    );
    _barProgress = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.20, 0.95, curve: Curves.easeInOutCubic),
    );
    _footerFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.28, 0.65, curve: Curves.easeOut),
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onFinished();
      }
    });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Color _logoColor(AppPalette p) {
    if (p.isVoltLime) return const Color(0xFFC6F135);
    if (p.isCute) return const Color(0xFFE84382);
    return p.textPrimary;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return ThemedBackground(
      palette: p,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(28, 40, 28, 34),
                child: Column(
                  children: [
                    const Spacer(),
                    Opacity(
                      opacity: _logoFade.value,
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - _logoFade.value)),
                        child: Transform.scale(
                          scale: _logoScale.value,
                          child: ClipRect(
                            child: Align(
                              alignment: Alignment.center,
                              heightFactor: 0.70,
                              child: Image.asset(
                                'assets/logo_header.png',
                                width: 128,
                                height: 128,
                                fit: BoxFit.contain,
                                color: _logoColor(p),
                                colorBlendMode: BlendMode.srcIn,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.savings_rounded,
                                  size: 72,
                                  color: _logoColor(p),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Opacity(
                      opacity: _textFade.value,
                      child: Transform.translate(
                        offset: Offset(0, 8 * (1 - _textFade.value)),
                        child: Column(
                          children: [
                            Text(
                              'LokaSaku',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Catatan Keuangan & Tabungan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Opacity(
                      opacity: _textFade.value,
                      child: SizedBox(
                        width: 132,
                        child: AnimatedProgressBar(
                          value: _barProgress.value,
                          height: 5,
                          color: p.isSageMint ? const Color(0xFF0E1510) : p.accent,
                          backgroundColor: p.surfaceAlt,
                          palette: p,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Opacity(
                      opacity: _footerFade.value,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: p.border.withValues(alpha: 0.8),
                                width: 1.1,
                              ),
                            ),
                            child: Text(
                              'by uno-void',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'v2.0.1 · 100% Offline',
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({
    required this.store,
    required this.palette,
    required this.tab,
    required this.onSelectTab,
    required this.onAddTx,
    required this.onOpenSettings,
  });

  final FinanceStore store;
  final AppPalette palette;
  final int tab;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAddTx;
  final VoidCallback onOpenSettings;

  Widget _buildActivePage() {
    switch (tab) {
      case 1:
        return GoalsPage(
          key: const ValueKey('tab_goals'),
          store: store,
          palette: palette,
          onOpenSettings: onOpenSettings,
        );
      case 2:
        return RecapPage(
          key: const ValueKey('tab_recap'),
          store: store,
          palette: palette,
          onOpenSettings: onOpenSettings,
        );
      case 3:
        return HistoryPage(
          key: const ValueKey('tab_history'),
          store: store,
          palette: palette,
        );
      default:
        return HomePage(
          key: const ValueKey('tab_home'),
          store: store,
          palette: palette,
          onJumpTab: onSelectTab,
          onOpenSettings: onOpenSettings,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ThemedBackground(
      palette: palette,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: store.isLoaded
              ? AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: child,
                  ),
                  child: _buildActivePage(),
                )
              : const Center(child: CircularProgressIndicator()),
        ),
        bottomNavigationBar: _FintechCapsuleNav(
          palette: palette,
          tab: tab,
          onSelectTab: onSelectTab,
          onAddTx: onAddTx,
        ),
      ),
    );
  }
}

/// Sleek 5-slot floating fintech capsule bottom nav with centered (+) quick record button.
class _FintechCapsuleNav extends StatelessWidget {
  const _FintechCapsuleNav({
    required this.palette,
    required this.tab,
    required this.onSelectTab,
    required this.onAddTx,
  });

  final AppPalette palette;
  final int tab;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAddTx;

  @override
  Widget build(BuildContext context) {
    final p = palette;

    final Color barBg = p.isSageMint
        ? const Color(0xFF0E1510)
        : p.isVoltLime
            ? const Color(0xFFCFF64E)
            : p.surface;

    final Color activeColor = p.isSageMint
        ? const Color(0xFF8AE868)
        : p.isVoltLime
            ? const Color(0xFF0E1608)
            : p.accent;

    final Color activeBg = p.isSageMint
        ? const Color(0xFF8AE868).withValues(alpha: 0.16)
        : p.isVoltLime
            ? const Color(0xFF141E0C).withValues(alpha: 0.14)
            : p.accent.withValues(alpha: 0.11);

    final Color inactiveColor = p.isSageMint
        ? const Color(0xFF8E9F90)
        : p.isVoltLime
            ? const Color(0xFF2D421B)
            : p.textSecondary;

    final Color addBg = p.isSageMint
        ? const Color(0xFF8AE868)
        : p.isVoltLime
            ? const Color(0xFF141E0C)
            : p.accent;

    final Color addFg = p.isSageMint
        ? const Color(0xFF0E1510)
        : p.isVoltLime
            ? const Color(0xFFC6F135)
            : p.onAccent;

    final Color? borderColor = p.isSageMint || p.isVoltLime
        ? null
        : p.border.withValues(alpha: 0.85);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: barBg,
            borderRadius: BorderRadius.circular(30),
            border: borderColor != null
                ? Border.all(color: borderColor, width: 1.1)
                : null,
            boxShadow: [
              BoxShadow(
                color: p.isVoltLime
                    ? const Color(0xFFC6F135).withValues(alpha: 0.24)
                    : Colors.black.withValues(
                        alpha: p.isSageMint ? 0.28 : 0.10,
                      ),
                offset: const Offset(0, 8),
                blurRadius: 20,
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _NavSlot(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Beranda',
                  selected: tab == 0,
                  activeColor: activeColor,
                  activeBg: activeBg,
                  inactiveColor: inactiveColor,
                  onTap: () => onSelectTab(0),
                ),
              ),
              Expanded(
                child: _NavSlot(
                  icon: Icons.flag_outlined,
                  activeIcon: Icons.flag_rounded,
                  label: 'Rencana',
                  selected: tab == 1,
                  activeColor: activeColor,
                  activeBg: activeBg,
                  inactiveColor: inactiveColor,
                  onTap: () => onSelectTab(1),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Tooltip(
                  message: 'Catat Transaksi',
                  child: Material(
                    color: addBg,
                    shape: const CircleBorder(),
                    elevation: 0,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onAddTx,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(
                          Icons.add_rounded,
                          size: 27,
                          color: addFg,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _NavSlot(
                  icon: Icons.pie_chart_outline_rounded,
                  activeIcon: Icons.pie_chart_rounded,
                  label: 'Rekap',
                  selected: tab == 2,
                  activeColor: activeColor,
                  activeBg: activeBg,
                  inactiveColor: inactiveColor,
                  onTap: () => onSelectTab(2),
                ),
              ),
              Expanded(
                child: _NavSlot(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: 'Riwayat',
                  selected: tab == 3,
                  activeColor: activeColor,
                  activeBg: activeBg,
                  inactiveColor: inactiveColor,
                  onTap: () => onSelectTab(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.activeBg,
    required this.inactiveColor,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final Color activeColor;
  final Color activeBg;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  selected ? activeIcon : icon,
                  size: 21,
                  color: selected ? activeColor : inactiveColor,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? activeColor : inactiveColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
