import 'dart:convert';

class TrashItemModel {
  final String id;
  final String entityType; // 'student', 'group', 'note', 'exam'
  final String entityId;
  final String title;
  final String subtitle;
  final String dataJson;
  final DateTime deletedAt;

  const TrashItemModel({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.title,
    this.subtitle = '',
    required this.dataJson,
    required this.deletedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'entity_type': entityType,
      'entity_id': entityId,
      'title': title,
      'subtitle': subtitle,
      'data_json': dataJson,
      'deleted_at': deletedAt.toIso8601String(),
    };
  }

  factory TrashItemModel.fromMap(Map<String, dynamic> map) {
    return TrashItemModel(
      id: map['id'] as String,
      entityType: map['entity_type'] as String,
      entityId: map['entity_id'] as String,
      title: map['title'] as String,
      subtitle: map['subtitle'] as String? ?? '',
      dataJson: map['data_json'] as String,
      deletedAt: DateTime.tryParse(map['deleted_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> get decodedData {
    try {
      return jsonDecode(dataJson) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  int get daysRemaining {
    final diff = DateTime.now().difference(deletedAt).inDays;
    final remaining = 30 - diff;
    return remaining < 0 ? 0 : remaining;
  }

  bool get isExpired => daysRemaining <= 0;

  String get entityTypeLabel {
    switch (entityType) {
      case 'student':
        return 'طالب';
      case 'group':
        return 'مجموعة / فصل';
      case 'note':
        return 'ملاحظة';
      case 'exam':
        return 'اختبار';
      default:
        return 'عنصر';
    }
  }
}
