import 'package:flutter/material.dart';

enum ExpenseCategory {
  general,
  other,
}

extension ExpenseCategoryExt on ExpenseCategory {
  String get id {
    switch (this) {
      case ExpenseCategory.general:
        return 'general';
      case ExpenseCategory.other:
        return 'other';
    }
  }

  String get label {
    switch (this) {
      case ExpenseCategory.general:
        return 'عام';
      case ExpenseCategory.other:
        return 'أخرى';
    }
  }

  IconData get icon {
    switch (this) {
      case ExpenseCategory.general:
        return Icons.receipt_long_rounded;
      case ExpenseCategory.other:
        return Icons.more_horiz_rounded;
    }
  }

  Color get color {
    switch (this) {
      case ExpenseCategory.general:
        return const Color(0xFF10B981); // Emerald / Green
      case ExpenseCategory.other:
        return const Color(0xFF6B7280); // Slate / Grey
    }
  }

  static ExpenseCategory fromId(String id) {
    switch (id) {
      case 'general':
      case 'عام':
        return ExpenseCategory.general;
      case 'other':
      case 'أخرى':
      default:
        return ExpenseCategory.other;
    }
  }
}

class ExpenseModel {
  final String id;
  final String title;
  final double amount;
  final ExpenseCategory category;
  final String? customCategory;
  final String? groupId;
  final String? groupName;
  final DateTime date;
  final String notes;
  final DateTime createdAt;

  const ExpenseModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    this.customCategory,
    this.groupId,
    this.groupName,
    required this.date,
    this.notes = '',
    required this.createdAt,
  });

  String get categoryLabel {
    if (customCategory != null && customCategory!.trim().isNotEmpty) {
      return customCategory!.trim();
    }
    return category.label;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'category': customCategory != null && customCategory!.trim().isNotEmpty
          ? customCategory!.trim()
          : category.id,
      'group_id': groupId ?? '',
      'group_name': groupName ?? '',
      'date': date.toIso8601String(),
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ExpenseModel.fromMap(Map<String, dynamic> map) {
    final rawCat = map['category'] as String? ?? 'other';
    final isEnum = ExpenseCategory.values.any((c) => c.id == rawCat);
    String? customCategory;
    ExpenseCategory cat;

    if (isEnum) {
      cat = ExpenseCategoryExt.fromId(rawCat);
      customCategory = null;
    } else {
      cat = ExpenseCategory.other;
      // الحفاظ على مسميات التصنيفات القديمة إن وجدت لعرضها كـ customCategory
      switch (rawCat) {
        case 'rent':
          customCategory = 'إيجار قاعة / سنتر';
          break;
        case 'printing':
          customCategory = 'تصوير ومذكرات';
          break;
        case 'rewards':
          customCategory = 'هدايا ومكافآت';
          break;
        case 'tools':
          customCategory = 'أدوات ومستلزمات';
          break;
        case 'transport':
          customCategory = 'مواصلات وانتقالات';
          break;
        case 'hospitality':
          customCategory = 'ضيافة وبوفيه';
          break;
        default:
          customCategory = rawCat;
          break;
      }
    }

    return ExpenseModel(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: (map['amount'] as num).toDouble(),
      category: cat,
      customCategory: customCategory,
      groupId: (map['group_id'] as String?)?.isNotEmpty == true ? map['group_id'] as String : null,
      groupName: (map['group_name'] as String?)?.isNotEmpty == true ? map['group_name'] as String : null,
      date: DateTime.parse(map['date'] as String),
      notes: map['notes'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  ExpenseModel copyWith({
    String? id,
    String? title,
    double? amount,
    ExpenseCategory? category,
    String? customCategory,
    String? groupId,
    String? groupName,
    DateTime? date,
    String? notes,
    DateTime? createdAt,
  }) {
    return ExpenseModel(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      customCategory: customCategory ?? this.customCategory,
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
