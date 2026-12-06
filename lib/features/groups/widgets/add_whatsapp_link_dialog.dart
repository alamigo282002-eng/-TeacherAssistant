import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/models/group_model.dart';
import '../../../data/repositories/group_repository.dart';
import '../../home/home_provider.dart';
import '../groups_provider.dart';

class GroupWhatsAppHelper {
  /// Opens the group's WhatsApp link if available, or prompts to add one if missing.
  static Future<void> openOrAddWhatsAppGroup(
    BuildContext context,
    GroupModel group, {
    VoidCallback? onUpdated,
  }) async {
    if (group.hasWhatsAppLink) {
      await launchWhatsAppUrl(context, group.whatsappLink!);
    } else {
      await showAddLinkDialog(context, group, onUpdated: onUpdated);
    }
  }

  /// Safely launches a WhatsApp URL.
  static Future<void> launchWhatsAppUrl(BuildContext context, String rawUrl) async {
    var url = rawUrl.trim();
    if (url.isEmpty) return;

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }

    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        AppToast.showError(
          context,
          'تعذر فتح الرابط. يرجى التأكد من صحة الرابط وتثبيت واتساب.',
          belowAppBar: true,
        );
      }
    } catch (_) {
      if (context.mounted) {
        AppToast.showError(
          context,
          'رابط واتساب غير صالح',
          belowAppBar: true,
        );
      }
    }
  }

  /// Shows the dialog to add or edit the WhatsApp group invite link.
  static Future<void> showAddLinkDialog(
    BuildContext context,
    GroupModel group, {
    VoidCallback? onUpdated,
  }) async {
    await showDialog(
      context: context,
      builder: (ctx) => AddWhatsAppLinkDialog(group: group, onUpdated: onUpdated),
    );
  }
}

class AddWhatsAppLinkDialog extends StatefulWidget {
  final GroupModel group;
  final VoidCallback? onUpdated;

  const AddWhatsAppLinkDialog({
    super.key,
    required this.group,
    this.onUpdated,
  });

  @override
  State<AddWhatsAppLinkDialog> createState() => _AddWhatsAppLinkDialogState();
}

class _AddWhatsAppLinkDialogState extends State<AddWhatsAppLinkDialog> {
  late TextEditingController _linkController;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _linkController = TextEditingController(text: widget.group.whatsappLink ?? '');
  }

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() {
        _linkController.text = data.text!.trim();
        _errorMessage = null;
      });
    }
  }

  Future<void> _saveLink() async {
    final rawLink = _linkController.text.trim();
    if (rawLink.isEmpty) {
      setState(() {
        _errorMessage = 'يرجى إدخال أو لصق رابط جروب الواتساب';
      });
      return;
    }

    // Format url
    var formattedLink = rawLink;
    if (!formattedLink.startsWith('http://') && !formattedLink.startsWith('https://')) {
      formattedLink = 'https://$formattedLink';
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final updatedGroup = widget.group.copyWith(whatsappLink: formattedLink);

      // 1. Update in DB directly
      final repo = GroupRepository();
      await repo.update(updatedGroup);

      // 2. Notify Providers if mounted
      if (mounted) {
        try {
          context.read<GroupsProvider>().loadGroups(silent: true);
        } catch (_) {}

        try {
          context.read<HomeProvider>().loadData();
        } catch (_) {}
      }

      widget.onUpdated?.call();

      if (!mounted) return;

      AppToast.showSuccess(
        context,
        'تم حفظ رابط جروب الواتساب لمجموعة "${widget.group.name}" بنجاح',
        belowAppBar: true,
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = 'حدث خطأ أثناء حفظ الرابط: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      backgroundColor: isDark ? AppColors.darkCard : Colors.white,
      contentPadding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF25D366).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Color(0xFF25D366),
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'رابط جروب الواتساب',
                  style: GoogleFonts.changa(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.ink,
                  ),
                ),
                Text(
                  widget.group.name,
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'أدخل أو الصق رابط دعوة جروب الواتساب الخاص بهذه المجموعة للانضمام والمراسلة المباشرة:',
              style: GoogleFonts.alexandria(
                fontSize: 12.5,
                color: isDark ? AppColors.darkMuted : AppColors.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),

            // Link Input Field
            TextField(
              controller: _linkController,
              autofocus: true,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              style: GoogleFonts.alexandria(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
              decoration: InputDecoration(
                hintText: 'https://chat.whatsapp.com/XXXXX',
                hintTextDirection: TextDirection.ltr,
                hintStyle: GoogleFonts.alexandria(
                  fontSize: 12,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
                prefixIcon: const Icon(Icons.link_rounded, size: 20, color: Color(0xFF25D366)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste_rounded, size: 20),
                  tooltip: 'لصق من الحافظة',
                  onPressed: _pasteFromClipboard,
                  color: AppColors.primary,
                ),
                filled: true,
                fillColor: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFF25D366),
                    width: 1.6,
                  ),
                ),
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.error_outline_rounded, size: 14, color: AppColors.red),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: GoogleFonts.alexandria(fontSize: 11.5, color: AppColors.red),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 10),

            // Quick Paste Pill Button
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _pasteFromClipboard,
                icon: const Icon(Icons.paste_rounded, size: 15, color: Color(0xFF25D366)),
                label: Text(
                  'لصق الرابط المنسوخ',
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF16A34A),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: Text(
            'إلغاء',
            style: GoogleFonts.alexandria(
              fontSize: 13,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveLink,
          style: ElevatedButton.styleFrom(
            backgroundColor: isDark ? AppColors.darkPrimary : const Color(0xFF16A34A),
            foregroundColor: isDark ? AppColors.darkOnPrimary : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            elevation: 2,
          ),
          child: _isSaving
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: isDark ? AppColors.darkOnPrimary : Colors.white,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.save_rounded, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'حفظ الرابط',
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
