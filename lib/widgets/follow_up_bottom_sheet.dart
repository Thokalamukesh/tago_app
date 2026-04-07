import 'package:flutter/material.dart';

import '../models/follow_up_template.dart';
import '../screens/contacts/message_preview_screen.dart';
import '../utils/app_theme.dart';

Future<FollowUpTemplateType?> showFollowUpTemplateBottomSheet({
  required BuildContext context,
  required String contactId,
  required String contactName,
  String emailAddress = '',
  String phoneNumber = '',
}) async {
  final selected = await showModalBottomSheet<FollowUpTemplateType>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return FollowUpTemplateBottomSheet(
        onSelected: (template) {
          Navigator.of(context).pop(template);
        },
      );
    },
  );

  if (!context.mounted || selected == null) {
    return selected;
  }

  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => MessagePreviewScreen(
        contactId: contactId,
        templateType: selected,
        contactName: contactName,
        emailAddress: emailAddress,
        phoneNumber: phoneNumber,
      ),
    ),
  );

  return selected;
}

class FollowUpTemplateBottomSheet extends StatelessWidget {
  const FollowUpTemplateBottomSheet({
    super.key,
    required this.onSelected,
  });

  final ValueChanged<FollowUpTemplateType> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final panelColor = AppTheme.panel(context);
    final textStrong = AppTheme.textStrong(context);
    final textSoft = AppTheme.textSoft(context);
    final outline = AppTheme.outline(context);

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: panelColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black
                  .withOpacity(AppTheme.isDark(context) ? 0.28 : 0.12),
              blurRadius: 24,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: outline,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Follow-up Email Templates',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: textStrong,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose a template to preview and send.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: textSoft,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ...FollowUpTemplateType.values.map(
              (template) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TemplateOptionTile(
                  title: template.title,
                  icon: template.icon,
                  onTap: () => onSelected(template),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateOptionTile extends StatelessWidget {
  const _TemplateOptionTile({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = AppTheme.elevatedSurface(context);
    final textStrong = AppTheme.textStrong(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppTheme.secondary.withOpacity(0.55),
            width: 1.4,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppTheme.secondary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppTheme.secondary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: textStrong,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.secondary,
            ),
          ],
        ),
      ),
    );
  }
}
