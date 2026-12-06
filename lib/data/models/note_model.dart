import 'dart:convert';

class NoteModel {
  final String id;
  final String type; // 'general', 'student', 'group'
  final String? targetId; // student_id or group_id, nullable for general
  final String content;
  final String color; // Hex string, e.g. '#FEF3C7'
  final bool isPinned;
  final String category; // 'general', 'urgent', 'homework', 'exam', 'behavior'
  final DateTime createdAt;
  final DateTime? updatedAt;

  NoteModel({
    required this.id,
    required this.type,
    this.targetId,
    required this.content,
    this.color = '#FEF3C7',
    this.isPinned = false,
    this.category = 'general',
    required this.createdAt,
    this.updatedAt,
  });

  NoteModel copyWith({
    String? id,
    String? type,
    String? targetId,
    String? content,
    String? color,
    bool? isPinned,
    String? category,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NoteModel(
      id: id ?? this.id,
      type: type ?? this.type,
      targetId: targetId ?? this.targetId,
      content: content ?? this.content,
      color: color ?? this.color,
      isPinned: isPinned ?? this.isPinned,
      category: category ?? this.category,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'type': type,
      'target_id': targetId,
      'content': content,
      'color': color,
      'is_pinned': isPinned ? 1 : 0,
      'category': category,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  factory NoteModel.fromMap(Map<String, dynamic> map) {
    return NoteModel(
      id: map['id'] as String,
      type: map['type'] as String,
      targetId: map['target_id'] as String?,
      content: map['content'] as String,
      color: (map['color'] as String?) ?? '#FEF3C7',
      isPinned: (map['is_pinned'] as int? ?? 0) == 1,
      category: (map['category'] as String?) ?? 'general',
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: map['updated_at'] != null ? DateTime.parse(map['updated_at'] as String) : null,
    );
  }

  String toJson() => json.encode(toMap());

  factory NoteModel.fromJson(String source) => NoteModel.fromMap(json.decode(source) as Map<String, dynamic>);
}
