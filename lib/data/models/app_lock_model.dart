import 'dart:convert';

class AppLockModel {
  final int id;
  final bool isEnabled;
  final String? pinHash;
  final String? salt;
  final bool useBiometric;
  final String? securityQuestion;
  final String? securityAnswerHash;
  final String? securityAnswer; // Fallback for auto-migration

  AppLockModel({
    this.id = 1,
    this.isEnabled = false,
    this.pinHash,
    this.salt,
    this.useBiometric = false,
    this.securityQuestion,
    this.securityAnswerHash,
    this.securityAnswer,
  });

  AppLockModel copyWith({
    int? id,
    bool? isEnabled,
    String? pinHash,
    String? salt,
    bool? useBiometric,
    String? securityQuestion,
    String? securityAnswerHash,
    String? securityAnswer,
  }) {
    return AppLockModel(
      id: id ?? this.id,
      isEnabled: isEnabled ?? this.isEnabled,
      pinHash: pinHash ?? this.pinHash,
      salt: salt ?? this.salt,
      useBiometric: useBiometric ?? this.useBiometric,
      securityQuestion: securityQuestion ?? this.securityQuestion,
      securityAnswerHash: securityAnswerHash ?? this.securityAnswerHash,
      securityAnswer: securityAnswer ?? this.securityAnswer,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'is_locked': isEnabled ? 1 : 0,
      'lock_type': 'pin',
      'pin_hash': pinHash,
      'salt': salt,
      'use_biometric': useBiometric ? 1 : 0,
      'security_question': securityQuestion,
      'security_answer_hash': securityAnswerHash,
      'security_answer': securityAnswer,
    };
  }

  factory AppLockModel.fromMap(Map<String, dynamic> map) {
    return AppLockModel(
      id: map['id'] as int? ?? 1,
      isEnabled: (map['is_locked'] as int? ?? 0) == 1,
      pinHash: map['pin_hash'] as String?,
      salt: map['salt'] as String?,
      useBiometric: (map['use_biometric'] as int? ?? 0) == 1,
      securityQuestion: map['security_question'] as String?,
      securityAnswerHash: map['security_answer_hash'] as String?,
      securityAnswer: map['security_answer'] as String?,
    );
  }

  String toJson() => json.encode(toMap());

  factory AppLockModel.fromJson(String source) => AppLockModel.fromMap(json.decode(source) as Map<String, dynamic>);
}
