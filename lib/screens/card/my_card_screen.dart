import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/user_model.dart';
import '../../providers/card_provider.dart';
import '../../services/qr_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/card_share_text.dart';
import '../../utils/local_file_image.dart';
import '../../utils/phone_utils.dart';
import '../../widgets/ai_spark_loading.dart';
import 'link_nfc_card_screen.dart';

class MyCardScreen extends StatelessWidget {
  const MyCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cardProvider = context.watch<CardProvider>();
    final user = cardProvider.myCard;
    final qrService = context.read<QrService>();

    if (user == null) {
      return Scaffold(
        backgroundColor: AppTheme.background(context),
        body: const Center(
          child: AiSparkLoading(label: 'Loading your card'),
        ),
      );
    }

    final payload = qrService.createPayloadFromUser(user);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(title: const Text('My Digital Card')),
      body: Stack(
        children: [
          Positioned(
            top: -120,
            right: -110,
            child: _buildGlow(320, AppTheme.glowPrimary(context)),
          ),
          Positioned(
            bottom: -150,
            left: -120,
            child: _buildGlow(280, AppTheme.glowSecondary(context)),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Share your profile instantly',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textStrong(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Keep the QR ready on top, then use the digital card below when you want a polished preview.',
                    style: TextStyle(
                      color: AppTheme.textSoft(context),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _QrPanel(payload: payload),
                  const SizedBox(height: 18),
                  _DigitalCardPreview(user: user),
                  const SizedBox(height: 18),
                  _ActionButtons(user: user, payload: payload),
                  const SizedBox(height: 26),
                  Center(
                    child: Text(
                      'AI Networking Pro',
                      style: TextStyle(
                        color: AppTheme.textSoft(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlow(double size, Color color) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: size,
              spreadRadius: size * 0.35,
            ),
          ],
        ),
      ),
    );
  }
}

class _QrPanel extends StatelessWidget {
  const _QrPanel({required this.payload});

  final String payload;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        children: [
          Text(
            'Scan to open card',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textStrong(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Best for quick sharing during meetings and introductions.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: QrImageView(
              data: payload,
              size: 220,
              padding: EdgeInsets.zero,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.circle,
                color: Colors.black,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Colors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DigitalCardPreview extends StatelessWidget {
  const _DigitalCardPreview({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final avatarImage = localFileImageProvider(user.profilePhotoPath);
    final phoneEntries = resolvePhoneEntries(
      primary: user.phone,
      secondary: user.phoneAlt,
    );
    final leftItems = <String>[
      ...phoneEntries,
      if (user.email.trim().isNotEmpty) user.email.trim(),
    ];
    final rightItems = <String>[
      if (user.website.trim().isNotEmpty) user.website.trim(),
      if (user.company.trim().isNotEmpty) user.company.trim(),
    ];

    return AspectRatio(
      aspectRatio: 1.56,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: <Color>[
              Color(0xFF0B1324),
              Color(0xFF0F766E),
              Color(0xFF2563EB),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 28,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white.withOpacity(0.18),
                        backgroundImage: avatarImage,
                        child: avatarImage == null
                            ? Text(
                                user.name.isEmpty
                                    ? '?'
                                    : user.name[0].toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [user.role, user.company]
                                  .where((item) => item.trim().isNotEmpty)
                                  .join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (user.description.trim().isNotEmpty)
                    Text(
                      user.description.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  if (leftItems.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: leftItems
                              .map((item) => _CardInfoPill(label: item))
                              .toList(),
                        ),
                      ),
                    ),
                  ] else
                    const Spacer(),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'DIGITAL CARD',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (rightItems.isNotEmpty)
                    Flexible(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: rightItems
                              .map(
                                (item) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child:
                                      _CardInfoPill(label: item, compact: true),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    'AI Networking Pro',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.86),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardInfoPill extends StatelessWidget {
  const _CardInfoPill({
    required this.label,
    this.compact = false,
  });

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 7 : 9,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Text(
        label,
        maxLines: compact ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        textAlign: compact ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          color: Colors.white,
          fontSize: compact ? 11.5 : 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons({
    required this.user,
    required this.payload,
  });

  final UserModel user;
  final String payload;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () =>
                Share.share(buildCardShareText(user: user, payload: payload)),
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text('Share My Card'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: payload));
              if (!context.mounted) {
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Card link copied to clipboard.')),
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy Profile Link'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LinkNfcCardScreen(),
                ),
              );
            },
            icon: const Icon(Icons.nfc_rounded),
            label: const Text('Set Up NFC Card'),
          ),
        ),
      ],
    );
  }
}
