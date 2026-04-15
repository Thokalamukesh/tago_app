import 'package:flutter/material.dart';

const String defaultPublicCardTemplateId = 'classic';

class PublicCardTemplate {
  const PublicCardTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.previewGradient,
    required this.backgroundColor,
    required this.stageGradient,
    required this.surfaceColor,
    required this.surfaceBorderColor,
    required this.topBarColor,
    required this.primaryColor,
    required this.primaryForegroundColor,
    required this.secondaryColor,
    required this.secondaryForegroundColor,
    required this.accentColor,
    required this.textPrimaryColor,
    required this.textSecondaryColor,
    required this.textMutedColor,
    required this.iconPanelColor,
    required this.iconBackgroundColor,
    required this.quickPanelColor,
    required this.glowTopColor,
    required this.glowBottomColor,
    required this.successBackgroundColor,
    required this.successBorderColor,
    required this.paperColors,
  });

  final String id;
  final String name;
  final String description;
  final List<Color> previewGradient;
  final Color backgroundColor;
  final List<Color> stageGradient;
  final Color surfaceColor;
  final Color surfaceBorderColor;
  final Color topBarColor;
  final Color primaryColor;
  final Color primaryForegroundColor;
  final Color secondaryColor;
  final Color secondaryForegroundColor;
  final Color accentColor;
  final Color textPrimaryColor;
  final Color textSecondaryColor;
  final Color textMutedColor;
  final Color iconPanelColor;
  final Color iconBackgroundColor;
  final Color quickPanelColor;
  final Color glowTopColor;
  final Color glowBottomColor;
  final Color successBackgroundColor;
  final Color successBorderColor;
  final List<Color> paperColors;
}

const List<PublicCardTemplate> publicCardTemplates = <PublicCardTemplate>[
  PublicCardTemplate(
    id: 'classic',
    name: 'Classic',
    description: 'Clean white card with bright blue accents.',
    previewGradient: <Color>[Color(0xFFF8FAFF), Color(0xFFDDEBFF)],
    backgroundColor: Color(0xFFF7F8FC),
    stageGradient: <Color>[Color(0xFFFFFFFF), Color(0xFFF4F8FF)],
    surfaceColor: Color(0xFFFFFFFF),
    surfaceBorderColor: Color(0xFFE5E7EB),
    topBarColor: Color(0xFFFFFFFF),
    primaryColor: Color(0xFF2563EB),
    primaryForegroundColor: Color(0xFFFFFFFF),
    secondaryColor: Color(0xFFFFFFFF),
    secondaryForegroundColor: Color(0xFF2563EB),
    accentColor: Color(0xFF2563EB),
    textPrimaryColor: Color(0xFF111827),
    textSecondaryColor: Color(0xFF374151),
    textMutedColor: Color(0xFF6B7280),
    iconPanelColor: Color(0xFFF8FAFC),
    iconBackgroundColor: Color(0xFFFFFFFF),
    quickPanelColor: Color(0xFFF8FAFC),
    glowTopColor: Color(0xFFDDEBFF),
    glowBottomColor: Color(0xFFE7F0FF),
    successBackgroundColor: Color(0xFFF0FDF4),
    successBorderColor: Color(0xFFBBF7D0),
    paperColors: <Color>[
      Color(0xFFFFFFFF),
      Color(0xFFEAF4FF),
      Color(0xFFFDF7E9),
      Color(0xFFF8ECFF),
    ],
  ),
  PublicCardTemplate(
    id: 'midnight',
    name: 'Midnight',
    description: 'Deep navy layout with electric highlights.',
    previewGradient: <Color>[Color(0xFF111827), Color(0xFF1D4ED8)],
    backgroundColor: Color(0xFF081120),
    stageGradient: <Color>[Color(0xFF101A30), Color(0xFF162540)],
    surfaceColor: Color(0xFF0F172A),
    surfaceBorderColor: Color(0xFF24324D),
    topBarColor: Color(0xFF0F172A),
    primaryColor: Color(0xFF38BDF8),
    primaryForegroundColor: Color(0xFF06121D),
    secondaryColor: Color(0xFF172033),
    secondaryForegroundColor: Color(0xFFE2E8F0),
    accentColor: Color(0xFF7DD3FC),
    textPrimaryColor: Color(0xFFF8FAFC),
    textSecondaryColor: Color(0xFFCBD5E1),
    textMutedColor: Color(0xFF94A3B8),
    iconPanelColor: Color(0xFF142032),
    iconBackgroundColor: Color(0xFF1E293B),
    quickPanelColor: Color(0xFF0B1425),
    glowTopColor: Color(0xFF1D4ED8),
    glowBottomColor: Color(0xFF0891B2),
    successBackgroundColor: Color(0xFF052E2B),
    successBorderColor: Color(0xFF0F766E),
    paperColors: <Color>[
      Color(0xFFDBEAFE),
      Color(0xFFBAE6FD),
      Color(0xFFE2E8F0),
      Color(0xFFBFDBFE),
    ],
  ),
  PublicCardTemplate(
    id: 'sunset',
    name: 'Sunset',
    description: 'Warm orange and coral gradients for bold intros.',
    previewGradient: <Color>[Color(0xFFFFF1E8), Color(0xFFFFB487)],
    backgroundColor: Color(0xFFFFF6EF),
    stageGradient: <Color>[Color(0xFFFFFFFF), Color(0xFFFFE2CF)],
    surfaceColor: Color(0xFFFFFBF8),
    surfaceBorderColor: Color(0xFFF7C9A8),
    topBarColor: Color(0xFFFFFCFA),
    primaryColor: Color(0xFFEA580C),
    primaryForegroundColor: Color(0xFFFFFFFF),
    secondaryColor: Color(0xFFFFFFFF),
    secondaryForegroundColor: Color(0xFFB45309),
    accentColor: Color(0xFFF97316),
    textPrimaryColor: Color(0xFF431407),
    textSecondaryColor: Color(0xFF7C2D12),
    textMutedColor: Color(0xFF9A3412),
    iconPanelColor: Color(0xFFFFF1E8),
    iconBackgroundColor: Color(0xFFFFFFFF),
    quickPanelColor: Color(0xFFFFF5ED),
    glowTopColor: Color(0xFFFFD4B5),
    glowBottomColor: Color(0xFFFECACA),
    successBackgroundColor: Color(0xFFF0FDF4),
    successBorderColor: Color(0xFF86EFAC),
    paperColors: <Color>[
      Color(0xFFFFFFFF),
      Color(0xFFFFEDD5),
      Color(0xFFFFE4E6),
      Color(0xFFFDE68A),
    ],
  ),
  PublicCardTemplate(
    id: 'emerald',
    name: 'Emerald',
    description: 'Fresh green glassy feel with calm contrast.',
    previewGradient: <Color>[Color(0xFFEFFCF6), Color(0xFF97E6BE)],
    backgroundColor: Color(0xFFF3FCF7),
    stageGradient: <Color>[Color(0xFFFFFFFF), Color(0xFFDBFCE8)],
    surfaceColor: Color(0xFFFCFFFD),
    surfaceBorderColor: Color(0xFFB7E4C7),
    topBarColor: Color(0xFFFFFFFF),
    primaryColor: Color(0xFF0F766E),
    primaryForegroundColor: Color(0xFFFFFFFF),
    secondaryColor: Color(0xFFFFFFFF),
    secondaryForegroundColor: Color(0xFF0F766E),
    accentColor: Color(0xFF10B981),
    textPrimaryColor: Color(0xFF052E2B),
    textSecondaryColor: Color(0xFF14532D),
    textMutedColor: Color(0xFF4D7C0F),
    iconPanelColor: Color(0xFFEFFCF6),
    iconBackgroundColor: Color(0xFFFFFFFF),
    quickPanelColor: Color(0xFFF0FDF4),
    glowTopColor: Color(0xFFBBF7D0),
    glowBottomColor: Color(0xFFA7F3D0),
    successBackgroundColor: Color(0xFFECFDF5),
    successBorderColor: Color(0xFF6EE7B7),
    paperColors: <Color>[
      Color(0xFFFFFFFF),
      Color(0xFFD1FAE5),
      Color(0xFFDCFCE7),
      Color(0xFFECFCCB),
    ],
  ),
  PublicCardTemplate(
    id: 'rose',
    name: 'Rose',
    description: 'Soft blush theme with premium editorial contrast.',
    previewGradient: <Color>[Color(0xFFFFF5F7), Color(0xFFF7CAD7)],
    backgroundColor: Color(0xFFFFF7F8),
    stageGradient: <Color>[Color(0xFFFFFFFF), Color(0xFFFFE4E6)],
    surfaceColor: Color(0xFFFFFCFD),
    surfaceBorderColor: Color(0xFFF3D0D7),
    topBarColor: Color(0xFFFFFFFF),
    primaryColor: Color(0xFFBE185D),
    primaryForegroundColor: Color(0xFFFFFFFF),
    secondaryColor: Color(0xFFFFFFFF),
    secondaryForegroundColor: Color(0xFF9D174D),
    accentColor: Color(0xFFE11D48),
    textPrimaryColor: Color(0xFF4C0519),
    textSecondaryColor: Color(0xFF831843),
    textMutedColor: Color(0xFF9F1239),
    iconPanelColor: Color(0xFFFFF1F2),
    iconBackgroundColor: Color(0xFFFFFFFF),
    quickPanelColor: Color(0xFFFFF1F2),
    glowTopColor: Color(0xFFFBCFE8),
    glowBottomColor: Color(0xFFFDA4AF),
    successBackgroundColor: Color(0xFFFDF2F8),
    successBorderColor: Color(0xFFF9A8D4),
    paperColors: <Color>[
      Color(0xFFFFFFFF),
      Color(0xFFFFE4E6),
      Color(0xFFFCE7F3),
      Color(0xFFFFF1F2),
    ],
  ),
];

PublicCardTemplate resolvePublicCardTemplate(String? id) {
  final normalized = id?.trim().toLowerCase();
  for (final template in publicCardTemplates) {
    if (template.id == normalized) {
      return template;
    }
  }
  return publicCardTemplates.first;
}
