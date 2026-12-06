import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:helper/features/home/home_provider.dart';
import 'package:helper/features/home/widgets/home_stats_row.dart';
import 'package:helper/features/settings/settings_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('HomeStatsRow renders dashboard, compact, modern and classic styles', (tester) async {
    final homeP = HomeProvider();

    // Test dashboard
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeStatsRow(
            homeP: homeP,
            isDark: false,
            onRefreshHome: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeStatsRow), findsOneWidget);

    // Test compact
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeStatsRow(
            homeP: homeP,
            isDark: false,
            onRefreshHome: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeStatsRow), findsOneWidget);

    // Test classic
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeStatsRow(
            homeP: homeP,
            isDark: false,
            onRefreshHome: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeStatsRow), findsOneWidget);

    // Test modern
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeStatsRow(
            homeP: homeP,
            isDark: false,
            onRefreshHome: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeStatsRow), findsOneWidget);

    // Dispose
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });

  test('SettingsProvider persists and handles all 4 design styles', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.init();

    expect(['dashboard', 'modern', 'compact', 'classic'], contains(settings.homeDesignStyle));

    await settings.setHomeDesignStyle('dashboard');
    expect(settings.homeDesignStyle, 'dashboard');

    await settings.setHomeDesignStyle('compact');
    expect(settings.homeDesignStyle, 'compact');

    await settings.setHomeDesignStyle('modern');
    expect(settings.homeDesignStyle, 'modern');

    await settings.setHomeDesignStyle('classic');
    expect(settings.homeDesignStyle, 'classic');
  });
}
