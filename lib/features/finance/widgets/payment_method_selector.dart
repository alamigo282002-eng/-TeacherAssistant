import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';

/// خيار طريقة الدفع المتوافق مع قيم `payment_transactions.payment_method` وفلتر السجل.
class PaymentMethodOption {
  final String key;
  final String label;
  final IconData icon;

  const PaymentMethodOption({
    required this.key,
    required this.label,
    required this.icon,
  });
}

/// شريط اختيار طريقة الدفع الهادئ والمتناسق مع هوية التطبيق.
class PaymentMethodSelector extends StatelessWidget {
  static const List<PaymentMethodOption> options = [
    PaymentMethodOption(
      key: 'cash',
      label: 'نقداً',
      icon: Icons.payments_outlined,
    ),
    PaymentMethodOption(
      key: 'vodafone_cash',
      label: 'فودافون كاش',
      icon: Icons.phone_android_rounded,
    ),
    PaymentMethodOption(
      key: 'instapay',
      label: 'إنستاباي',
      icon: Icons.send_to_mobile_rounded,
    ),
    PaymentMethodOption(
      key: 'bank_transfer',
      label: 'تحويل بنكي',
      icon: Icons.account_balance_outlined,
    ),
  ];

  static String labelFor(String method) {
    switch (method) {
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

  final String selectedMethod;
  final ValueChanged<String> onSelected;

  const PaymentMethodSelector({
    super.key,
    required this.selectedMethod,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final warmNeutralBg = colorScheme.onSurface.withValues(alpha: isDark ? 0.07 : 0.04);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'طريقة الدفع',
          style: GoogleFonts.ibmPlexSansArabic(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: mutedCol,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: options.map((opt) {
            final isSelected = selectedMethod == opt.key;
            return InkWell(
              onTap: () => onSelected(opt.key),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected
                      ? primaryCol.withValues(alpha: isDark ? 0.18 : 0.12)
                      : warmNeutralBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? primaryCol.withValues(alpha: isDark ? 0.55 : 0.45)
                        : cardBorder,
                    width: isSelected ? 1.2 : 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      opt.icon,
                      size: 15,
                      color: isSelected ? primaryCol : mutedCol,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      opt.label,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? primaryCol : colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
