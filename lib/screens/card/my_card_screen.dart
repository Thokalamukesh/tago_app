import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/user_model.dart';
import '../../providers/card_provider.dart';
import '../../services/qr_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/card_share_text.dart';
import '../../utils/local_file_image.dart';
import '../../utils/phone_utils.dart';
import '../../widgets/ai_spark_loading.dart';
import '../../widgets/reference_qr_widget.dart';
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
    return Center(
      child: ReferenceQrWidget(
        data: payload,
        size: 224,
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
    final displayName =
        user.name.trim().isEmpty ? 'Your Name' : user.name.trim();
    final displayRole =
        user.role.trim().isEmpty ? 'Digital profile' : user.role.trim();
    final displayCompany =
        user.company.trim().isEmpty ? 'Your Brand' : user.company.trim();
    final compact = MediaQuery.sizeOf(context).width < 380;
    final cardPadding = compact
        ? const EdgeInsets.fromLTRB(19, 14, 15, 12)
        : const EdgeInsets.fromLTRB(24, 18, 20, 16);
    final sideWidth = compact ? 50.0 : 70.0;
    final avatarRadius = compact ? 22.0 : 30.0;
    final avatarFontSize = compact ? 18.0 : 23.0;
    final iconSize = compact ? 20.0 : 26.0;
    final contentGap = compact ? 10.0 : 16.0;
    final nameFontSize = compact ? 17.0 : 22.0;
    final roleFontSize = compact ? 11.5 : 13.0;
    final logoWidth = compact ? 46.0 : 64.0;
    final logoHeight = compact ? 15.0 : 20.0;
    final descriptionFontSize = compact ? 10.0 : 11.5;
    final contactIconSize = compact ? 11.0 : 13.0;
    final contactFontSize = compact ? 10.0 : 11.5;

    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateX(-0.035)
        ..rotateY(0.026),
      child: AspectRatio(
        aspectRatio: 1.62,
        child: Container(
          clipBehavior: Clip.antiAlias,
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
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.34),
                blurRadius: 32,
                offset: const Offset(0, 22),
              ),
              BoxShadow(
                color: AppTheme.primary.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(-8, -6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 9,
                child: ColoredBox(color: Colors.white.withOpacity(0.2)),
              ),
              Positioned(
                left: 9,
                top: 0,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: Colors.black.withOpacity(0.28)),
              ),
              Positioned(
                right: -42,
                bottom: -56,
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.08),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                height: 48,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withOpacity(0.2),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: cardPadding,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: sideWidth,
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: avatarRadius,
                            backgroundColor: Colors.white.withOpacity(0.18),
                            backgroundImage: avatarImage,
                            child: avatarImage == null
                                ? Text(
                                    displayName[0].toUpperCase(),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: avatarFontSize,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  )
                                : null,
                          ),
                          const Spacer(),
                          Icon(
                            Icons.contact_page_rounded,
                            color: Colors.white,
                            size: iconSize,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: contentGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: nameFontSize,
                                        fontWeight: FontWeight.w900,
                                        height: 1.05,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      displayRole,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: roleFontSize,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: compact ? 6 : 10),
                              SizedBox(
                                width: logoWidth,
                                height: logoHeight,
                                child: Image.asset(
                                  'assets/images/tago-logo-no-caption.png',
                                  fit: BoxFit.contain,
                                  alignment: Alignment.centerRight,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (user.description.trim().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: Text(
                                    user.description.trim(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: descriptionFontSize,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                              _BusinessCardInfoLine(
                                icon: Icons.apartment_rounded,
                                value: displayCompany,
                                iconSize: contactIconSize,
                                fontSize: contactFontSize,
                              ),
                              if (phoneEntries.isNotEmpty)
                                _BusinessCardInfoLine(
                                  icon: Icons.phone_rounded,
                                  value: phoneEntries.first,
                                  iconSize: contactIconSize,
                                  fontSize: contactFontSize,
                                ),
                              if (user.email.trim().isNotEmpty)
                                _BusinessCardInfoLine(
                                  icon: Icons.email_rounded,
                                  value: user.email.trim(),
                                  iconSize: contactIconSize,
                                  fontSize: contactFontSize,
                                ),
                              if (user.website.trim().isNotEmpty)
                                _BusinessCardInfoLine(
                                  icon: Icons.language_rounded,
                                  value: user.website.trim(),
                                  iconSize: contactIconSize,
                                  fontSize: contactFontSize,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BusinessCardInfoLine extends StatelessWidget {
  const _BusinessCardInfoLine({
    required this.icon,
    required this.value,
    required this.iconSize,
    required this.fontSize,
  });

  final IconData icon;
  final String value;
  final double iconSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Icon(icon, size: iconSize, color: Colors.white),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white70,
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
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
