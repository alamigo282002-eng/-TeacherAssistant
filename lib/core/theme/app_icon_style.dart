import 'package:flutter/material.dart';

/// ═══════════════════════════════════════════════════════════════════════════════
/// 🎨 APP ICON STYLES & CENTRAL ICON CUSTOMIZATION SYSTEM
/// Provides consistent icon styles across the app and allows customization.
/// ═══════════════════════════════════════════════════════════════════════════════

enum AppIconStyle {
  outlined,
  filled,
}

enum AppIconKey {
  // Navigation
  navHome,
  navGroups,
  navStudents,
  navSchedule,
  navMore,

  // Main Features
  featureAttendance,
  featureExams,
  featureFinance,
  featureNotes,
  featureCertificates,
  featureSettings,
  featureNotifications,
  featureBackup,
  featureTrash,

  // Universal Actions
  actionAdd,
  actionEdit,
  actionDelete,
  actionSearch,
  actionFilter,
  actionShare,
  actionCopy,
  actionCheck,
  actionClose,
  actionMore,
  actionRefresh,
  actionCalendar,
}

class AppIconStyleInfo {
  final AppIconStyle style;
  final String id;
  final String label;
  final String description;
  final IconData sampleIcon;

  const AppIconStyleInfo({
    required this.style,
    required this.id,
    required this.label,
    required this.description,
    required this.sampleIcon,
  });
}

class AppIcons {
  static const List<AppIconStyleInfo> availableStyles = [
    AppIconStyleInfo(
      style: AppIconStyle.outlined,
      id: 'outlined',
      label: 'خط مفرغ (Outline)',
      description: 'أيقونات خطية أنيقة وخفيفة بصرياً تعطي مظهراً نظيفاً وعصرياً',
      sampleIcon: Icons.home_outlined,
    ),
    AppIconStyleInfo(
      style: AppIconStyle.filled,
      id: 'filled',
      label: 'مصمت بارز (Filled)',
      description: 'أيقونات صلبة قوية الوضوح والتباين لسهولة التمييز الفوري',
      sampleIcon: Icons.home,
    ),
  ];

  static AppIconStyle parseStyle(String? id) {
    if (id == 'filled') return AppIconStyle.filled;
    return AppIconStyle.outlined;
  }

  // -------------------------------------------------------------
  // Comprehensive Style-to-Icon Mapping (Outlined & Filled only)
  // -------------------------------------------------------------
  static const Map<AppIconStyle, Map<AppIconKey, IconData>> _styleMap = {
    // 1. OUTLINED (Default)
    AppIconStyle.outlined: {
      AppIconKey.navHome: Icons.home_outlined,
      AppIconKey.navGroups: Icons.groups_outlined,
      AppIconKey.navStudents: Icons.school_outlined,
      AppIconKey.navSchedule: Icons.calendar_month_outlined,
      AppIconKey.navMore: Icons.grid_view_outlined,
      AppIconKey.featureAttendance: Icons.how_to_reg_outlined,
      AppIconKey.featureExams: Icons.assignment_outlined,
      AppIconKey.featureFinance: Icons.account_balance_wallet_outlined,
      AppIconKey.featureNotes: Icons.sticky_note_2_outlined,
      AppIconKey.featureCertificates: Icons.workspace_premium_outlined,
      AppIconKey.featureSettings: Icons.settings_outlined,
      AppIconKey.featureNotifications: Icons.notifications_none_outlined,
      AppIconKey.featureBackup: Icons.cloud_outlined,
      AppIconKey.featureTrash: Icons.delete_outline_rounded,
      AppIconKey.actionAdd: Icons.add_circle_outline_rounded,
      AppIconKey.actionEdit: Icons.edit_outlined,
      AppIconKey.actionDelete: Icons.delete_outline_rounded,
      AppIconKey.actionSearch: Icons.search_rounded,
      AppIconKey.actionFilter: Icons.filter_alt_outlined,
      AppIconKey.actionShare: Icons.share_outlined,
      AppIconKey.actionCopy: Icons.copy_outlined,
      AppIconKey.actionCheck: Icons.check_circle_outline_rounded,
      AppIconKey.actionClose: Icons.close_rounded,
      AppIconKey.actionMore: Icons.more_vert_rounded,
      AppIconKey.actionRefresh: Icons.sync_rounded,
      AppIconKey.actionCalendar: Icons.calendar_today_outlined,
    },

    // 2. FILLED
    AppIconStyle.filled: {
      AppIconKey.navHome: Icons.home,
      AppIconKey.navGroups: Icons.groups,
      AppIconKey.navStudents: Icons.school,
      AppIconKey.navSchedule: Icons.calendar_month,
      AppIconKey.navMore: Icons.grid_view,
      AppIconKey.featureAttendance: Icons.how_to_reg,
      AppIconKey.featureExams: Icons.assignment,
      AppIconKey.featureFinance: Icons.account_balance_wallet,
      AppIconKey.featureNotes: Icons.sticky_note_2,
      AppIconKey.featureCertificates: Icons.workspace_premium,
      AppIconKey.featureSettings: Icons.settings,
      AppIconKey.featureNotifications: Icons.notifications,
      AppIconKey.featureBackup: Icons.cloud,
      AppIconKey.featureTrash: Icons.delete,
      AppIconKey.actionAdd: Icons.add_circle,
      AppIconKey.actionEdit: Icons.edit,
      AppIconKey.actionDelete: Icons.delete,
      AppIconKey.actionSearch: Icons.search,
      AppIconKey.actionFilter: Icons.filter_alt,
      AppIconKey.actionShare: Icons.share,
      AppIconKey.actionCopy: Icons.content_copy,
      AppIconKey.actionCheck: Icons.check_circle,
      AppIconKey.actionClose: Icons.close,
      AppIconKey.actionMore: Icons.more_vert,
      AppIconKey.actionRefresh: Icons.refresh,
      AppIconKey.actionCalendar: Icons.event,
    },
  };

  /// Resolves the icon for given [key] using [style] and optional custom [overrides].
  static IconData get(
    AppIconKey key, {
    AppIconStyle style = AppIconStyle.outlined,
    Map<String, String>? overrides,
  }) {
    // Check if there is an individual custom icon override for this key
    if (overrides != null && overrides.containsKey(key.name)) {
      final overrideIcon = _lookupOverride(overrides[key.name]!);
      if (overrideIcon != null) return overrideIcon;
    }

    final styleMap = _styleMap[style] ?? _styleMap[AppIconStyle.outlined]!;
    return styleMap[key] ?? _styleMap[AppIconStyle.outlined]![key]!;
  }

  // Individual Icon Option Choices for Customization
  static const Map<AppIconKey, List<({String id, String label, IconData icon})>> customizableIcons = {
    AppIconKey.navHome: [
      (id: 'home_rounded', label: 'منزل حديث', icon: Icons.home_rounded),
      (id: 'home_outlined', label: 'منزل خطي', icon: Icons.home_outlined),
      (id: 'dashboard', label: 'لوحة التحكم', icon: Icons.dashboard_rounded),
      (id: 'grid', label: 'شبكة العمل', icon: Icons.grid_view_rounded),
    ],
    AppIconKey.navGroups: [
      (id: 'groups_rounded', label: 'مجموعة طلاب', icon: Icons.groups_rounded),
      (id: 'class_rounded', label: 'فصل دراسي', icon: Icons.class_rounded),
      (id: 'diversity_3', label: 'فريق عمل', icon: Icons.diversity_3_rounded),
      (id: 'group_work', label: 'حلقات دراسية', icon: Icons.group_work_rounded),
    ],
    AppIconKey.navStudents: [
      (id: 'school_rounded', label: 'طاقية تخرج', icon: Icons.school_rounded),
      (id: 'person_rounded', label: 'طالب شخصي', icon: Icons.person_rounded),
      (id: 'face_rounded', label: 'وجه مبتسم', icon: Icons.face_rounded),
      (id: 'badge_rounded', label: 'بطاقة طالب', icon: Icons.badge_rounded),
    ],
    AppIconKey.navSchedule: [
      (id: 'calendar_month', label: 'تقويم شهري', icon: Icons.calendar_month_rounded),
      (id: 'calendar_today', label: 'تقويم يومي', icon: Icons.calendar_today_rounded),
      (id: 'access_time', label: 'ساعة وتوقيت', icon: Icons.access_time_rounded),
      (id: 'date_range', label: 'جدول زمني', icon: Icons.date_range_rounded),
    ],
    AppIconKey.featureFinance: [
      (id: 'wallet', label: 'محفظة مالية', icon: Icons.account_balance_wallet_rounded),
      (id: 'payments', label: 'دفعات ونقود', icon: Icons.payments_rounded),
      (id: 'money', label: 'عملة نقدية', icon: Icons.monetization_on_rounded),
      (id: 'credit_card', label: 'بطاقة ذكية', icon: Icons.credit_card_rounded),
    ],
    AppIconKey.featureAttendance: [
      (id: 'how_to_reg', label: 'تسجيل حضور', icon: Icons.how_to_reg_rounded),
      (id: 'checklist', label: 'قائمة تدقيق', icon: Icons.checklist_rounded),
      (id: 'fact_check', label: 'رصد الحصص', icon: Icons.fact_check_rounded),
      (id: 'co_present', label: 'حضور تفاعلي', icon: Icons.co_present_rounded),
    ],
    AppIconKey.featureExams: [
      (id: 'assignment', label: 'ورقة اختبار', icon: Icons.assignment_rounded),
      (id: 'quiz', label: 'كويز سريع', icon: Icons.quiz_rounded),
      (id: 'grade', label: 'درجات وتقييم', icon: Icons.grade_rounded),
      (id: 'menu_book', label: 'كتاب امتحانات', icon: Icons.menu_book_rounded),
    ],
    AppIconKey.featureNotes: [
      (id: 'sticky_note_2', label: 'ملحوظة لاصقة', icon: Icons.sticky_note_2_rounded),
      (id: 'edit_note', label: 'تعديل ملحوظة', icon: Icons.edit_note_rounded),
      (id: 'description', label: 'مستند كتابي', icon: Icons.description_rounded),
      (id: 'push_pin', label: 'تثبيت ملحوظة', icon: Icons.push_pin_rounded),
    ],
  };

  static IconData? _lookupOverride(String iconId) {
    for (final list in customizableIcons.values) {
      for (final item in list) {
        if (item.id == iconId) return item.icon;
      }
    }
    return null;
  }
}
