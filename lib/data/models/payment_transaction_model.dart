
class PaymentTransactionModel {
  final String id;
  final String paymentId;
  final String studentId;
  final double amount;
  final DateTime date;
  final String? sessionDate;
  final String paymentMethod;
  final String note;
  final DateTime createdAt;

  const PaymentTransactionModel({
    required this.id,
    required this.paymentId,
    required this.studentId,
    required this.amount,
    required this.date,
    this.sessionDate,
    this.paymentMethod = 'cash',
    this.note = '',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'payment_id': paymentId,
      'student_id': studentId,
      'amount': amount,
      'date': date.toIso8601String(),
      if (sessionDate != null) 'session_date': sessionDate,
      'payment_method': paymentMethod,
      'note': note,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory PaymentTransactionModel.fromMap(Map<String, dynamic> map) {
    return PaymentTransactionModel(
      id: map['id'] as String,
      paymentId: map['payment_id'] as String,
      studentId: map['student_id'] as String,
      amount: (map['amount'] as num).toDouble(),
      date: DateTime.parse(map['date'] as String),
      sessionDate: map['session_date'] as String?,
      paymentMethod: map['payment_method'] as String? ?? 'cash',
      note: map['note'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  PaymentTransactionModel copyWith({
    String? id,
    String? paymentId,
    String? studentId,
    double? amount,
    DateTime? date,
    String? sessionDate,
    String? paymentMethod,
    String? note,
    DateTime? createdAt,
  }) {
    return PaymentTransactionModel(
      id: id ?? this.id,
      paymentId: paymentId ?? this.paymentId,
      studentId: studentId ?? this.studentId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      sessionDate: sessionDate ?? this.sessionDate,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  String get paymentMethodLabel {
    switch (paymentMethod) {
      case 'vodafone_cash':
        return 'فودافون كاش';
      case 'instapay':
        return 'إنستاباي';
      case 'bank_transfer':
        return 'تحويل بنكي';
      case 'other':
        return 'أخرى';
      case 'cash':
      default:
        return 'نقداً';
    }
  }
}
