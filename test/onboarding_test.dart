import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/features/onboarding/onboarding_screen.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('OnboardingScreen displays Step 1 Profile setup', (tester) async {
    final settingsProvider = SettingsProvider();
    await settingsProvider.init();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settingsProvider,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: OnboardingScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Teacher profile data
    expect(find.text('أهلاً بك في Tutorly'), findsOneWidget);
    expect(find.text('اسم المعلم'), findsOneWidget);
    expect(find.text('رقم هاتف الواتساب'), findsOneWidget);
    expect(find.text('التالي'), findsOneWidget);
  });
}
