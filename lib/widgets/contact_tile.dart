import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/contact_model.dart';
import '../models/lead_score.dart';
import '../utils/app_theme.dart';
import '../utils/contact_phone_utils.dart';
import '../utils/local_file_image.dart';

class ContactTile extends StatelessWidget {
  const ContactTile({
    super.key,
    required this.contact,
    required this.onTap,
  });

  final ContactModel contact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final avatarImage = _avatarProvider(contact.profilePhotoPath);
    final phoneEntries = resolveContactPhoneEntries(contact);
    final subtitleParts = <String>[
      if (contact.role.isNotEmpty) contact.role,
      if (contact.company.isNotEmpty) contact.company,
      if (phoneEntries.isNotEmpty) 'Primary: ${phoneEntries.first}',
      if (contact.tags.isNotEmpty) '#${contact.tags.first}',
    ];
    final leadColor = switch (contact.leadScore) {
      LeadScore.high => const Color(0xFF10B981),
      LeadScore.medium => const Color(0xFFF59E0B),
      LeadScore.low => const Color(0xFF64748B),
    };

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
          backgroundImage: avatarImage,
          child: avatarImage == null
              ? Text(
                  contact.name.isNotEmpty
                      ? contact.name.substring(0, 1).toUpperCase()
                      : '?',
                )
              : null,
        ),
        title: Text(contact.name.isEmpty ? 'Unnamed contact' : contact.name),
        subtitle: Text(
          subtitleParts.join(' • '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: leadColor.withOpacity(0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                contact.leadScore.label,
                style: TextStyle(
                  color: leadColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Icon(
              Icons.chevron_right,
              color: AppTheme.textSoft(context),
            ),
          ],
        ),
      ),
    );
  }

  ImageProvider<Object>? _avatarProvider(String? path) {
    final cleaned = path?.trim();
    if (cleaned == null || cleaned.isEmpty || kIsWeb) {
      return null;
    }
    return localFileImageProvider(cleaned);
  }
}
