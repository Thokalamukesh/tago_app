import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/contact_model.dart';
import '../../models/user_model.dart';
import '../../services/device_contacts_service.dart';
import '../../services/qr_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/contact_vcard_download.dart';
import '../../utils/phone_utils.dart';
import '../../widgets/ai_spark_loading.dart';

class PublicCardScreen extends StatefulWidget {
  const PublicCardScreen({super.key, required this.cardToken});

  final String cardToken;

  @override
  State<PublicCardScreen> createState() => _PublicCardScreenState();
}

class _PublicCardScreenState extends State<PublicCardScreen>
    with SingleTickerProviderStateMixin {
  final DeviceContactsService _deviceContactsService = DeviceContactsService();
  final TextEditingController _leadNameController = TextEditingController();
  final TextEditingController _leadEmailController = TextEditingController();
  final TextEditingController _leadPhoneController = TextEditingController();
  late final AnimationController _paperController;
  late final List<_PaperDrop> _paperDrops = List<_PaperDrop>.generate(
    14,
    (index) {
      final seed = index * 17 + 11;
      return _PaperDrop(
        horizontalFactor: ((seed * 37) % 100) / 100,
        size: 18 + (seed % 18).toDouble(),
        drift: ((seed % 9) - 4) / 90,
        rotationOffset: (seed % 11) * 0.18,
        speedFactor: 0.7 + ((seed % 7) / 10),
        delayFactor: (index % 6) / 6,
        color: <Color>[
          const Color(0xFFFFFFFF),
          const Color(0xFFFDF7E9),
          const Color(0xFFEAF4FF),
          const Color(0xFFF8ECFF),
        ][index % 4],
      );
    },
  );

  bool _isSavingToPhone = false;
  bool _leadSubmitted = false;

  @override
  void initState() {
    super.initState();
    _paperController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
  }

  @override
  void dispose() {
    _paperController.dispose();
    _leadNameController.dispose();
    _leadEmailController.dispose();
    _leadPhoneController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: const Color(0xFF101726),
      ),
    );
  }

  Future<void> _launchUri(Uri uri, {required String errorMessage}) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) {
      _showMessage(errorMessage);
    }
  }

  Future<void> _saveToPhone(UserModel user) async {
    setState(() => _isSavingToPhone = true);
    try {
      final contact = ContactModel.fromUserCard(user);
      if (kIsWeb) {
        final downloaded = await downloadContactVCard(contact);
        _showMessage(
          downloaded
              ? 'Contact file downloaded.'
              : 'Failed to download contact.',
        );
        return;
      }
      final status = await _deviceContactsService.saveContact(contact);
      switch (status) {
        case DeviceContactSaveStatus.saved:
          _showMessage('Contact saved!');
          break;
        case DeviceContactSaveStatus.permissionDenied:
          _showMessage('Contacts permission was denied.');
          break;
        case DeviceContactSaveStatus.unsupported:
          _showMessage(
            'Saving to device contacts is not supported in this browser.',
          );
          break;
        case DeviceContactSaveStatus.failed:
          _showMessage('Failed to save contact.');
          break;
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingToPhone = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final qrService = QrService();
    final user = qrService.parseUserFromToken(widget.cardToken);

    if (user == null) {
      return const Scaffold(
        backgroundColor: Color(0xFFF7F8FC),
        body: Center(
          child: Text(
            'Invalid Card',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }

    final actions = _buildActions(user);
    final shareUrl = qrService.createPayloadFromUser(user);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Stack(
        children: [
          Positioned(
            top: -120,
            left: -120,
            child: _buildGlow(240, const Color(0xFFF4F6FF)),
          ),
          Positioned(
            bottom: -100,
            right: -90,
            child: _buildGlow(220, const Color(0xFFF1F4FF)),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _paperController,
                builder: (context, child) => CustomPaint(
                  painter: _PaperRainPainter(
                    progress: _paperController.value,
                    papers: _paperDrops,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: ScrollConfiguration(
              behavior: const _PublicCardScrollBehavior(),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Scrollbar(
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 38,
                        ),
                        child: Column(
                          children: [
                            _buildTopBar(),
                            const SizedBox(height: 24),
                            _buildHeroText(),
                            const SizedBox(height: 26),
                            _buildReferencePhoneStage(
                              user: user,
                              actions: actions,
                              shareUrl: shareUrl,
                            ),
                            const SizedBox(height: 18),
                            _buildLinkWall(actions),
                            const SizedBox(height: 18),
                            _buildBranding(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0x100B1220),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Image.asset('assets/images/tago-logo-no-caption-square.png'),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Digital business card',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroText() {
    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text: 'SHARE WITH ',
                style: TextStyle(
                  color: Color(0xFF111827),
                  fontWeight: FontWeight.w900,
                ),
              ),
              TextSpan(
                text: 'CONFIDENCE',
                style: TextStyle(
                  color: AppTheme.accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 36,
            height: 1.02,
            letterSpacing: -1.2,
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildReferencePhoneStage({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
  }) {
    final locationLine = _locationLine(user);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B1220),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final profileSection = Column(
            crossAxisAlignment:
                isWide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              _GeneratedAvatar(
                seedText: '${user.name}|${user.company}|${user.role}|web',
                size: 104,
                accentColor: const Color(0xFF7BB9ED),
              ),
              const SizedBox(height: 18),
              Text(
                user.name.trim().isEmpty ? 'Digital Profile' : user.name.trim(),
                textAlign: isWide ? TextAlign.left : TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _companyRoleLine(user),
                textAlign: isWide ? TextAlign.left : TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF4F8FD8),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (locationLine.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  locationLine,
                  textAlign: isWide ? TextAlign.left : TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                user.description.trim().isEmpty
                    ? 'Welcome to my digital business card.'
                    : user.description.trim(),
                textAlign: isWide ? TextAlign.left : TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF374151),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              _buildPrimaryActions(user, shareUrl),
            ],
          );

          final qrAndActionsSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoPanel(
                icon: Icons.alternate_email_rounded,
                label: 'Email',
                value: user.email.trim().isEmpty
                    ? 'Not shared'
                    : user.email.trim(),
              ),
              const SizedBox(height: 12),
              _InfoPanel(
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: user.phone.trim().isEmpty
                    ? 'Not shared'
                    : user.phone.trim(),
              ),
              const SizedBox(height: 12),
              _InfoPanel(
                icon: Icons.public_rounded,
                label: 'Website',
                value: locationLine.isEmpty ? 'Not shared' : locationLine,
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quick access',
                      style: TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Use the buttons below to save, share, or open the contact in the right place.',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                alignment: WrapAlignment.start,
                children: actions
                    .map(
                      (action) => SizedBox(
                        width: 88,
                        child: _ReferenceActionTile(
                          action: action,
                          onTap: () async {
                            final uri = action.uri;
                            if (uri == null) {
                              _showMessage(
                                '${action.label} is not configured yet.',
                              );
                              return;
                            }
                            await _launchUri(
                              uri,
                              errorMessage: 'Could not open ${action.label}.',
                            );
                          },
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ],
          );

          if (!isWide) {
            return Column(
              children: [
                profileSection,
                const SizedBox(height: 24),
                qrAndActionsSection,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: profileSection),
              const SizedBox(width: 28),
              SizedBox(
                width: 300,
                child: qrAndActionsSection,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPrimaryActions(UserModel user, String shareUrl) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: [
        _PrimaryActionButton(
          label: _isSavingToPhone ? 'Saving...' : 'Save Contact',
          icon: _isSavingToPhone
              ? const AiSparkLoading(
                  compact: true,
                  color: Colors.white,
                  size: 16,
                )
              : const Icon(Icons.person_add_alt_1_rounded, size: 18),
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          onPressed: _isSavingToPhone ? null : () => _saveToPhone(user),
        ),
        _PrimaryActionButton(
          label: 'Share Link',
          icon: const Icon(Icons.ios_share_rounded, size: 18),
          backgroundColor: Colors.white,
          foregroundColor: AppTheme.primary,
          onPressed: () => Share.share(
            'Check out ${user.name}\'s digital card: $shareUrl',
          ),
        ),
      ],
    );
  }

  Widget _buildShowcaseGrid({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
  }) {
    final previewActions = actions.take(8).toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 980;
        final isMedium = constraints.maxWidth > 640;
        final itemWidth = isWide
            ? (constraints.maxWidth - 32) / 3
            : isMedium
                ? (constraints.maxWidth - 16) / 2
                : constraints.maxWidth;

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            SizedBox(
              width: itemWidth,
              child: _ShowcaseCard(
                title: 'SHARING WITH',
                accentTitle: 'IPHONE',
                accentIcon: FontAwesomeIcons.apple,
                child: _PhonePreview(
                  user: user,
                  actions: previewActions,
                  accentColor: const Color(0xFF5CAAE6),
                  saveButtonColor: const Color(0xFF57A3E8),
                ),
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _ShowcaseCard(
                title: 'SHARING WITH',
                accentTitle: 'ANDROID',
                accentIcon: FontAwesomeIcons.android,
                child: _PhonePreview(
                  user: user,
                  actions: previewActions.reversed.toList(growable: false),
                  accentColor: const Color(0xFFF4C843),
                  saveButtonColor: const Color(0xFF6AA9D8),
                ),
              ),
            ),
            SizedBox(
              width: itemWidth,
              child: _ShowcaseCard(
                title: 'SHARING WITH',
                accentTitle: 'QR CODE',
                accentIcon: Icons.qr_code_2_rounded,
                child: _QrPreview(
                  user: user,
                  qrData: shareUrl,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLeadCaptureForm() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B1220),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Share your info back',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Leave your details and continue the conversation.',
            style: TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          _buildLeadField(
            controller: _leadNameController,
            hint: 'Your Name',
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 12),
          _buildLeadField(
            controller: _leadEmailController,
            hint: 'Email Address',
            icon: Icons.alternate_email_rounded,
          ),
          const SizedBox(height: 12),
          _buildLeadField(
            controller: _leadPhoneController,
            hint: 'Phone Number',
            icon: Icons.phone_iphone_rounded,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => setState(() => _leadSubmitted = true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF111827),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Text('Send My Info'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeadField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      style: const TextStyle(
        color: Color(0xFF111827),
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
        prefixIcon: Icon(icon, size: 20, color: const Color(0xFF64748B)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFF0F766E), width: 1.4),
        ),
      ),
    );
  }

  Widget _buildLeadSuccess() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: const Column(
        children: [
          Icon(Icons.check_circle_rounded, color: Color(0xFF15803D), size: 42),
          SizedBox(height: 12),
          Text(
            'Info Sent!',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'They will be notified of your visit.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF4B5563),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkWall(List<_ShareAction> actions) {
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
    );
  }

  Widget _buildBranding() {
    return Column(
      children: [
        Image.asset(
          'assets/images/tago-logo-no-caption.png',
          height: 34,
        ),
        const SizedBox(height: 10),
        const Text(
          'Powered by AI networking and instant card sharing',
          style: TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildGlow(double size, Color color) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(0.2),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.26),
              blurRadius: size,
              spreadRadius: size * 0.22,
            ),
          ],
        ),
      ),
    );
  }

  List<_ShareAction> _buildActions(UserModel user) {
    final actions = <_ShareAction>[];
    final phoneEntries = resolvePhoneEntries(
      primary: user.phone,
      secondary: user.phoneAlt,
    );

    if (user.email.trim().isNotEmpty) {
      actions.add(
        _ShareAction(
          label: 'Email',
          uri: Uri.parse('mailto:${user.email.trim()}'),
          color: const Color(0xFFEA4335),
          iconData: FontAwesomeIcons.solidEnvelope,
        ),
      );
    }

    for (var index = 0; index < phoneEntries.length; index++) {
      final phone = phoneEntries[index].trim();
      if (phone.isEmpty) {
        continue;
      }
      actions.add(
        _ShareAction(
          label: index == 0 ? 'Call' : 'Call 2',
          uri: Uri.parse('tel:$phone'),
          color: index == 0 ? const Color(0xFF1F9D55) : const Color(0xFF0EA5A4),
          iconData: FontAwesomeIcons.phone,
        ),
      );
      actions.add(
        _ShareAction(
          label: index == 0 ? 'WhatsApp' : 'WhatsApp 2',
          uri: Uri.parse('https://wa.me/${_digitsOnly(phone)}'),
          color: const Color(0xFF25D366),
          iconData: FontAwesomeIcons.whatsapp,
        ),
      );
    }

    if (user.website.trim().isNotEmpty) {
      actions.add(
        _ShareAction(
          label: 'Website',
          uri: _tryParseWebUri(user.website.trim()),
          color: const Color(0xFF2563EB),
          iconData: FontAwesomeIcons.globe,
        ),
      );
    }

    if (user.linkedin.trim().isNotEmpty) {
      actions.add(
        _ShareAction(
          label: 'LinkedIn',
          uri: _tryParseWebUri(user.linkedin.trim()),
          color: const Color(0xFF0077B5),
          iconData: FontAwesomeIcons.linkedinIn,
        ),
      );
    }

    final decorativeLinks = <String, _ShareAction>{
      'instagram': const _ShareAction(
        label: 'Instagram',
        color: Color(0xFFE1306C),
        iconData: FontAwesomeIcons.instagram,
      ),
      'facebook': const _ShareAction(
        label: 'Facebook',
        color: Color(0xFF1877F2),
        iconData: FontAwesomeIcons.facebookF,
      ),
      'youtube': const _ShareAction(
        label: 'YouTube',
        color: Color(0xFFFF0000),
        iconData: FontAwesomeIcons.youtube,
      ),
      'tiktok': const _ShareAction(
        label: 'TikTok',
        color: Color(0xFF111111),
        iconData: FontAwesomeIcons.tiktok,
      ),
      'discord': const _ShareAction(
        label: 'Discord',
        color: Color(0xFF5865F2),
        iconData: FontAwesomeIcons.discord,
      ),
      'linktree': const _ShareAction(
        label: 'Linktree',
        color: Color(0xFF22C55E),
        iconData: FontAwesomeIcons.link,
      ),
      'custom_link': const _ShareAction(
        label: 'Link',
        color: Color(0xFF0F766E),
        iconData: FontAwesomeIcons.link,
      ),
    };

    for (final entry in user.appLinks.entries) {
      final key = entry.key.toLowerCase().trim();
      if (key.isEmpty) {
        continue;
      }

      final matchedTemplate = decorativeLinks[key];
      if (matchedTemplate == null) {
        continue;
      }

      final rawValue = entry.value.trim();
      final uri = _tryResolveAppLinkUri(key, rawValue);
      actions.add(matchedTemplate.copyWith(uri: uri));
    }

    final seen = <String>{};
    final unique = <_ShareAction>[];
    for (final action in actions) {
      final key =
          '${action.label.toLowerCase()}|${action.uri?.toString() ?? 'none'}';
      if (seen.add(key)) {
        unique.add(action);
      }
    }
    return unique;
  }

  Uri? _tryResolveAppLinkUri(String key, String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed == 'enabled') {
      return null;
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Uri.tryParse(trimmed);
    }
    if (key == 'instagram') {
      return Uri.tryParse('https://instagram.com/$trimmed');
    }
    if (key == 'facebook') {
      return Uri.tryParse('https://facebook.com/$trimmed');
    }
    if (key == 'youtube') {
      return Uri.tryParse('https://youtube.com/$trimmed');
    }
    return _tryParseWebUri(trimmed);
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    this.onPressed,
  });

  final String label;
  final Widget icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppTheme.primary, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaperDrop {
  const _PaperDrop({
    required this.horizontalFactor,
    required this.size,
    required this.drift,
    required this.rotationOffset,
    required this.speedFactor,
    required this.delayFactor,
    required this.color,
  });

  final double horizontalFactor;
  final double size;
  final double drift;
  final double rotationOffset;
  final double speedFactor;
  final double delayFactor;
  final Color color;
}

class _PaperRainPainter extends CustomPainter {
  const _PaperRainPainter({
    required this.progress,
    required this.papers,
  });

  final double progress;
  final List<_PaperDrop> papers;

  @override
  void paint(Canvas canvas, Size size) {
    final shadowPaint = Paint()..color = const Color(0x14000000);
    for (final paper in papers) {
      final shifted = (progress * paper.speedFactor + paper.delayFactor) % 1.0;
      final x = (size.width * paper.horizontalFactor) +
          math.sin(shifted * math.pi * 2) * size.width * paper.drift;
      final y = (size.height + 220) * shifted - 160;
      final rotation = paper.rotationOffset + shifted * math.pi * 2;
      final opacity = (0.28 + (1 - shifted) * 0.28).clamp(0.0, 1.0);
      final paint = Paint()..color = paper.color.withOpacity(opacity);
      final rect = Rect.fromCenter(
        center: Offset(x, y),
        width: paper.size * 1.2,
        height: paper.size * 1.55,
      );

      canvas.save();
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.rotate(rotation);
      final drawRect = Rect.fromCenter(
        center: Offset.zero,
        width: rect.width,
        height: rect.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          drawRect.shift(const Offset(2, 3)),
          const Radius.circular(5),
        ),
        shadowPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(drawRect, const Radius.circular(4)),
        paint,
      );
      canvas.drawLine(
        Offset(-rect.width * 0.22, -rect.height * 0.08),
        Offset(rect.width * 0.22, -rect.height * 0.08),
        Paint()
          ..color = Colors.black.withOpacity(0.06)
          ..strokeWidth = 1,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PaperRainPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.papers != papers;
  }
}

class _PublicCardScrollBehavior extends MaterialScrollBehavior {
  const _PublicCardScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

class _ShowcaseCard extends StatelessWidget {
  const _ShowcaseCard({
    required this.title,
    required this.accentTitle,
    required this.accentIcon,
    required this.child,
  });

  final String title;
  final String accentTitle;
  final dynamic accentIcon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B1220),
            blurRadius: 30,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 310,
            child: child,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                accentTitle,
                style: TextStyle(
                  color: AppTheme.accent,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                accentIcon as IconData,
                color: AppTheme.accent,
                size: 22,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhonePreview extends StatelessWidget {
  const _PhonePreview({
    required this.user,
    required this.actions,
    required this.accentColor,
    required this.saveButtonColor,
  });

  final UserModel user;
  final List<_ShareAction> actions;
  final Color accentColor;
  final Color saveButtonColor;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 6,
          child: Container(
            width: 178,
            height: 112,
            decoration: BoxDecoration(
              color: const Color(0xFF111111),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Image.asset(
                'assets/images/tago-logo-no-caption.png',
                width: 56,
                color: Colors.white,
              ),
            ),
          ),
        ),
        Positioned(
          top: 40,
          child: Container(
            width: 208,
            height: 250,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF111111),
              borderRadius: BorderRadius.circular(34),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x220B1220),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Container(
                    width: 78,
                    height: 18,
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _GeneratedAvatar(
                    seedText: '${user.name}|${user.company}|${user.role}',
                    size: 78,
                    accentColor: accentColor,
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      user.name.trim().isEmpty ? 'Your Name' : user.name.trim(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _roleLine(user),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: saveButtonColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Save Contact',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: actions
                          .map((action) => _MiniActionIcon(action: action))
                          .toList(growable: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReferenceActionTile extends StatelessWidget {
  const _ReferenceActionTile({
    required this.action,
    required this.onTap,
  });

  final _ShareAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  action.color.withOpacity(0.16),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: action.color.withOpacity(0.18),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x120B1220),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                action.iconData,
                color: action.color,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            action.label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF4B5563),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _QrPreview extends StatelessWidget {
  const _QrPreview({
    required this.user,
    required this.qrData,
  });

  final UserModel user;
  final String qrData;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 6,
          child: Container(
            width: 178,
            height: 112,
            decoration: BoxDecoration(
              color: const Color(0xFF111111),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Image.asset(
                'assets/images/tago-logo-no-caption.png',
                width: 56,
                color: Colors.white,
              ),
            ),
          ),
        ),
        Positioned(
          top: 40,
          child: Container(
            width: 208,
            height: 250,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF111111),
              borderRadius: BorderRadius.circular(34),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x220B1220),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  Container(
                    width: 78,
                    height: 18,
                    margin: const EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user.name.trim().isEmpty ? 'Share Card' : user.name.trim(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: QrImageView(
                      data: qrData,
                      size: 122,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF111111),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF111111),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Share',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GeneratedAvatar extends StatelessWidget {
  const _GeneratedAvatar({
    required this.seedText,
    required this.size,
    required this.accentColor,
  });

  final String seedText;
  final double size;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final seed = seedText.hashCode.abs();
    final palette = <Color>[
      accentColor,
      const Color(0xFF7C3AED),
      const Color(0xFF2563EB),
      const Color(0xFFF97316),
      const Color(0xFF14B8A6),
      const Color(0xFFE11D48),
    ];
    final primary = palette[seed % palette.length];
    final secondary = palette[(seed + 2) % palette.length];
    final tertiary = palette[(seed + 4) % palette.length];
    final random = math.Random(seed);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            primary.withOpacity(0.92),
            secondary.withOpacity(0.88),
          ],
        ),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.22),
            blurRadius: 18,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipOval(
        child: Stack(
          children: [
            Positioned(
              top: -8,
              left: -6,
              child: Container(
                width: size * 0.58,
                height: size * 0.58,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              bottom: -14,
              right: -8,
              child: Container(
                width: size * 0.7,
                height: size * 0.42,
                decoration: BoxDecoration(
                  color: tertiary.withOpacity(0.42),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Positioned(
              top: size * 0.18,
              left: size * 0.22,
              child: Container(
                width: size * 0.42,
                height: size * 0.42,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.86),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              top: size * (0.14 + random.nextDouble() * 0.14),
              right: size * 0.18,
              child: Transform.rotate(
                angle: -0.32,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white.withOpacity(0.88),
                  size: size * 0.18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniActionIcon extends StatelessWidget {
  const _MiniActionIcon({required this.action});

  final _ShareAction action;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: action.color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: action.color.withOpacity(0.18)),
            ),
            child: Center(
              child: Icon(
                action.iconData,
                color: action.color,
                size: 16,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            action.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontSize: 7.8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({
    required this.action,
    required this.onTap,
  });

  final _ShareAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: action.color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: action.color.withOpacity(0.16)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(action.iconData, size: 16, color: action.color),
            const SizedBox(width: 10),
            Text(
              action.label,
              style: TextStyle(
                color: action.color,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareAction {
  const _ShareAction({
    required this.label,
    required this.color,
    required this.iconData,
    this.uri,
  });

  final String label;
  final Color color;
  final IconData iconData;
  final Uri? uri;

  _ShareAction copyWith({
    String? label,
    Color? color,
    IconData? iconData,
    Uri? uri,
  }) {
    return _ShareAction(
      label: label ?? this.label,
      color: color ?? this.color,
      iconData: iconData ?? this.iconData,
      uri: uri ?? this.uri,
    );
  }
}

String _digitsOnly(String value) {
  return value.replaceAll(RegExp(r'[^0-9]'), '');
}

String _companyRoleLine(UserModel user) {
  final role = user.role.trim();
  final company = user.company.trim();
  if (role.isNotEmpty && company.isNotEmpty) {
    return '$role @ $company';
  }
  if (role.isNotEmpty) {
    return role;
  }
  if (company.isNotEmpty) {
    return company;
  }
  return 'Digital business profile';
}

String _locationLine(UserModel user) {
  final website = user.website.trim();
  if (website.isEmpty) {
    return '';
  }
  final uri = _tryParseWebUri(website);
  final host = uri?.host.trim() ?? '';
  if (host.isEmpty) {
    return '';
  }
  return host.replaceFirst(RegExp(r'^www\.'), '');
}

Uri? _tryParseWebUri(String rawValue) {
  final value = rawValue.trim();
  if (value.isEmpty) {
    return null;
  }

  final parsed = Uri.tryParse(value);
  if (parsed != null &&
      (parsed.scheme == 'http' || parsed.scheme == 'https') &&
      parsed.host.isNotEmpty) {
    return parsed;
  }

  final normalizedUri = Uri.tryParse('https://$value');
  if (normalizedUri == null || normalizedUri.host.isEmpty) {
    return null;
  }
  return normalizedUri;
}

String _roleLine(UserModel user) {
  final parts = <String>[
    user.role.trim(),
    user.company.trim(),
  ].where((part) => part.isNotEmpty).toList(growable: false);

  if (parts.isEmpty) {
    return 'Digital profile and smart sharing';
  }
  return parts.join(' • ');
}
