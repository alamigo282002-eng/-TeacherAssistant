import 'package:flutter/material.dart';
import '../../../core/widgets/brand_pattern_background.dart';

enum OnboardingStepType {
  profile,      // 1: Teacher & Profile
  subjects,     // 2: Subjects Selection
  setupMode,    // 3: Quick vs Custom Setup
  themeFont,    // 4: Appearance & Font Scale
  security,     // 5: PIN & Security
  permissions,  // 6: Contacts & Permissions
  community,    // 7: Egypt Teachers Group
  features,     // 8: Features & Ready
}

/// خلفية الأونبوردينج المبنية على باترن الهوية الرسمي
/// (قبعة تخرج / كتاب مفتوح / دائرة / نقطة / قلم) بنفس ألوان التطبيق.
class OnboardingPatternBackground extends StatelessWidget {
  final OnboardingStepType stepType;
  final bool isDark;
  final Widget child;

  const OnboardingPatternBackground({
    super.key,
    required this.stepType,
    required this.isDark,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return BrandPatternBackground(
      isDark: isDark,
      offset: stepType.index,
      child: child,
    );
  }
}
