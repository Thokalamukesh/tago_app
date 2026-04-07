import 'package:flutter/material.dart';

enum FollowUpTemplateType {
  yesYoungSummit2026,
  standard,
  blank,
}

extension FollowUpTemplateTypeX on FollowUpTemplateType {
  String get title => switch (this) {
        FollowUpTemplateType.yesYoungSummit2026 =>
          'Yes Young Summit 2026 Edition',
        FollowUpTemplateType.standard => 'Standard Edition',
        FollowUpTemplateType.blank => 'Blank Edition (Start from scratch)',
      };

  IconData get icon => switch (this) {
        FollowUpTemplateType.yesYoungSummit2026 => Icons.auto_awesome_rounded,
        FollowUpTemplateType.standard => Icons.mark_email_read_rounded,
        FollowUpTemplateType.blank => Icons.edit_note_rounded,
      };

  String? get aiContext => switch (this) {
        FollowUpTemplateType.yesYoungSummit2026 =>
          'meeting at Yes Young Summit 2026',
        FollowUpTemplateType.standard => 'our recent conversation',
        FollowUpTemplateType.blank => null,
      };

  String buildMessage({
    required String name,
  }) {
    final safeName = name.trim().isEmpty ? 'there' : name.trim();

    return switch (this) {
      FollowUpTemplateType.yesYoungSummit2026 =>
        'Hi $safeName, it was great meeting you at Yes Young Summit 2026. Let\'s stay connected.',
      FollowUpTemplateType.standard =>
        'Hi $safeName, it was great connecting with you. Let\'s stay connected.',
      FollowUpTemplateType.blank => 'Hi $safeName,',
    };
  }
}
