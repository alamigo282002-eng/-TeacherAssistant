import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:provider/provider.dart';
import '../../core/theme/app_icon_style.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../auth/lock_provider.dart';
import '../auth/lock_screen.dart';
import '../groups/groups_screen.dart';
import '../home/home_screen.dart';
import '../reports/reports_screen.dart';
import '../schedule/schedule_screen.dart';
import '../settings/settings_provider.dart';
import '../students/students_screen.dart';

class MainShell extends StatefulWidget {
  final int initialTab;

  const MainShell({super.key, this.initialTab = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  late int _currentIndex;
  DateTime? _lastBackPressTime;
  late final List<Widget> _screens;
  final Map<int, bool> _tabSelectionActive = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
    _screens = [
      HomeScreen(onNavigateTab: _switchTab),
      GroupsScreen(
        onSelectionModeChanged: (active) => _tabSelectionActive[1] = active,
      ),
      StudentsScreen(
        onSelectionModeChanged: (active) => _tabSelectionActive[2] = active,
      ),
      const ScheduleScreen(),
      const ReportsScreen(),
    ];
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lockP = context.read<LockProvider>();
    if (!lockP.isLockEnabled) return;

    if (state == AppLifecycleState.paused) {
      lockP.onAppBackgrounded();
    } else if (state == AppLifecycleState.resumed) {
      lockP.onAppResumed();
      if (lockP.isLocked && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LockScreen()),
          (route) => false,
        );
      }
    }
  }

  void _switchTab(int index) {
    if (_currentIndex != index) {
      HapticFeedback.selectionClick();
      setState(() => _currentIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_tabSelectionActive[_currentIndex] == true) {
          // Child tab's own PopScope handles exiting selection mode on this Back press.
          return;
        }
        if (_currentIndex != 0) {
          _switchTab(0);
          return;
        }
        final now = DateTime.now();
        if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          AppSnackBar.show(
            context,
            message: 'اضغط مرة أخرى للخروج من التطبيق',
            duration: const Duration(seconds: 2),
            textStyle: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          );
          return;
        }
        SystemNavigator.pop();
      },
      child: Scaffold(
        extendBody: false,
        body: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: _buildModernBottomBar(isDark),
      ),
    );
  }

  Widget _buildModernBottomBar(bool isDark) {
    final settings = context.watch<SettingsProvider>();
    final iconStyle = settings.iconStyleEnum;
    final overrides = settings.customIconOverrides;

    final navItems = [
      NavItemData(
        label: 'الرئيسية',
        icon: AppIcons.get(AppIconKey.navHome, style: AppIconStyle.outlined, overrides: overrides),
        activeIcon: AppIcons.get(AppIconKey.navHome, style: iconStyle, overrides: overrides),
      ),
      NavItemData(
        label: 'المجموعات',
        icon: AppIcons.get(AppIconKey.navGroups, style: AppIconStyle.outlined, overrides: overrides),
        activeIcon: AppIcons.get(AppIconKey.navGroups, style: iconStyle, overrides: overrides),
      ),
      NavItemData(
        label: 'الطلاب',
        icon: AppIcons.get(AppIconKey.navStudents, style: AppIconStyle.outlined, overrides: overrides),
        activeIcon: AppIcons.get(AppIconKey.navStudents, style: iconStyle, overrides: overrides),
      ),
      NavItemData(
        label: 'الجدول',
        icon: AppIcons.get(AppIconKey.navSchedule, style: AppIconStyle.outlined, overrides: overrides),
        activeIcon: AppIcons.get(AppIconKey.navSchedule, style: iconStyle, overrides: overrides),
      ),
      NavItemData(
        label: 'المزيد',
        icon: AppIcons.get(AppIconKey.navMore, style: AppIconStyle.outlined, overrides: overrides),
        activeIcon: AppIcons.get(AppIconKey.navMore, style: iconStyle, overrides: overrides),
      ),
    ];

    final custom = context.customColors;
    final activeColor = custom.activeNavIcon;
    final inactiveColor = custom.inactiveNavIcon;
    final activeBg = custom.activeNavBg;
    final borderColor = custom.cardBorder;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(
            color: borderColor,
            width: 1.0,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.07),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(navItems.length, (index) {
              final item = navItems[index];
              final isSelected = _currentIndex == index;

              return Expanded(
                child: InkWell(
                  onTap: () => _switchTab(index),
                  borderRadius: BorderRadius.circular(16),
                  splashColor: activeColor.withValues(alpha: 0.1),
                  highlightColor: Colors.transparent,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected ? activeBg : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Animated Icon with dynamic state change & spring bounce
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          transform: Matrix4.translationValues(0, isSelected ? -2 : 0, 0),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            switchInCurve: Curves.easeOutBack,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) {
                              return ScaleTransition(
                                scale: Tween<double>(begin: 0.75, end: 1.0).animate(anim),
                                child: FadeTransition(opacity: anim, child: child),
                              );
                            },
                            child: Icon(
                              isSelected ? item.activeIcon : item.icon,
                              key: ValueKey<bool>(isSelected),
                              size: isSelected ? 24 : 22,
                              color: isSelected ? activeColor : inactiveColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),

                        // Animated Label
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          style: GoogleFonts.changa(
                            fontSize: isSelected ? 11.5 : 10.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? activeColor : inactiveColor,
                          ),
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class NavItemData {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const NavItemData({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

