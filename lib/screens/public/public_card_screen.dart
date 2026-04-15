import 'dart:math' as math;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/contact_model.dart';
import '../../models/user_model.dart';
import '../../repositories/card_repository.dart';
import '../../services/device_contacts_service.dart';
import '../../services/qr_service.dart';
import '../../utils/contact_vcard_download.dart';
import '../../utils/phone_utils.dart';
import '../../utils/public_card_templates.dart';
import '../../widgets/ai_spark_loading.dart';
import '../../widgets/reference_qr_widget.dart';

class PublicCardScreen extends StatefulWidget {
  const PublicCardScreen({super.key, required this.cardToken});

  final String cardToken;

  @override
  State<PublicCardScreen> createState() => _PublicCardScreenState();
}

class _PublicCardScreenState extends State<PublicCardScreen>
    with SingleTickerProviderStateMixin {
  final DeviceContactsService _deviceContactsService = DeviceContactsService();
  final QrService _qrService = QrService();
  final TextEditingController _leadNameController = TextEditingController();
  final TextEditingController _leadEmailController = TextEditingController();
  final TextEditingController _leadPhoneController = TextEditingController();
  late final ICardRepository _cardRepository = Firebase.apps.isNotEmpty
      ? FirebaseCardRepository()
      : InMemoryCardRepository();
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
        colorIndex: index % 4,
      );
    },
  );

  late final Future<UserModel?> _userFuture = _resolveUser();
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

  Future<UserModel?> _resolveUser() async {
    final embeddedUser = _qrService.parseUserFromToken(widget.cardToken);
    final cardId = _qrService.parseCardId(widget.cardToken);
    if (cardId != null && cardId.isNotEmpty) {
      try {
        final card = await _cardRepository.getCardById(cardId);
        if (card != null) {
          return card;
        }
      } on FirebaseException {
        if (embeddedUser != null) {
          return embeddedUser;
        }
      } catch (_) {
        if (embeddedUser != null) {
          return embeddedUser;
        }
      }
    }

    final userId = _qrService.parseUserId(widget.cardToken);
    if (userId == null || userId.isEmpty) {
      return embeddedUser;
    }

    try {
      final card = await _cardRepository.getCardByUserId(userId);
      return card ?? embeddedUser;
    } on FirebaseException {
      return embeddedUser;
    } catch (_) {
      return embeddedUser;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      future: _userFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Color(0xFFF7F8FC),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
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
        final shareUrl = _qrService.createPayloadFromUser(user);
        final template = kIsWeb
            ? resolvePublicCardTemplate(user.selectedTemplate)
            : resolvePublicCardTemplate(defaultPublicCardTemplateId);

        return Scaffold(
          backgroundColor: template.backgroundColor,
          body: Stack(
            children: [
              Positioned(
                top: -120,
                left: -120,
                child: _buildGlow(240, template.glowTopColor),
              ),
              Positioned(
                bottom: -100,
                right: -90,
                child: _buildGlow(220, template.glowBottomColor),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _paperController,
                    builder: (context, child) => CustomPaint(
                      painter: _PaperRainPainter(
                        progress: _paperController.value,
                        papers: _paperDrops,
                        palette: template.paperColors,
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
                                _buildTemplateLayout(
                                  user: user,
                                  actions: actions,
                                  shareUrl: shareUrl,
                                  template: template,
                                ),
                                if (user.leadCaptureEnabled) ...[
                                  const SizedBox(height: 18),
                                  _leadSubmitted
                                      ? _buildLeadSuccess(template)
                                      : _buildLeadCaptureForm(template),
                                ],
                                const SizedBox(height: 18),
                                _buildBranding(template),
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
      },
    );
  }

  Widget _buildTemplateLayout({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    switch (template.id) {
      case 'midnight':
        return _buildMidnightLayout(
          user: user,
          actions: actions,
          shareUrl: shareUrl,
          template: template,
        );
      case 'sunset':
        return _buildSunsetLayout(
          user: user,
          actions: actions,
          shareUrl: shareUrl,
          template: template,
        );
      case 'emerald':
        return _buildEmeraldLayout(
          user: user,
          actions: actions,
          shareUrl: shareUrl,
          template: template,
        );
      case 'rose':
        return _buildRoseLayout(
          user: user,
          actions: actions,
          shareUrl: shareUrl,
          template: template,
        );
      case 'classic':
      default:
        return _buildClassicLayout(
          user: user,
          actions: actions,
          shareUrl: shareUrl,
          template: template,
        );
    }
  }

  Widget _buildClassicLayout({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final directCount = _directActions(actions).length;
    final secondaryCount = _secondaryActions(actions).length;

    return Column(
      children: [
        _buildTopBar(template),
        const SizedBox(height: 20),
        _buildClassicHeroBanner(
          user: user,
          directCount: directCount,
          secondaryCount: secondaryCount,
          shareUrl: shareUrl,
          template: template,
        ),
        const SizedBox(height: 18),
        _buildClassicDetailsStage(
          user: user,
          actions: actions,
          shareUrl: shareUrl,
          template: template,
        ),
      ],
    );
  }

  Widget _buildMidnightLayout({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final secondaryActions = _secondaryActions(actions);
    return Column(
      children: [
        _buildTopBar(template),
        const SizedBox(height: 22),
        _buildEditorialHero(
          template: template,
          eyebrow: 'MIDNIGHT',
          title:
              user.name.trim().isEmpty ? 'Share your world' : user.name.trim(),
          subtitle: _roleLine(user),
          body: user.description.trim(),
          trailing: _buildQrCallout(
            user: user,
            shareUrl: shareUrl,
            template: template,
            title: 'QR Code',
          ),
          accentAlignment: Alignment.topRight,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 860;
            final details = _buildInfoStack(user, template);
            final actionsPanel = _buildActionHub(
              actions: secondaryActions,
              template: template,
              title: 'Profiles',
              tileWidth: 92,
            );
            final introPanel = _buildIdentityPanel(
              user: user,
              shareUrl: shareUrl,
              template: template,
              centered: false,
              avatarSize: 92,
            );

            if (!isWide) {
              return Column(
                children: [
                  introPanel,
                  if (secondaryActions.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    actionsPanel,
                  ],
                  const SizedBox(height: 18),
                  details,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      introPanel,
                      if (secondaryActions.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        actionsPanel,
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  flex: 4,
                  child: details,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSunsetLayout({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final directActions = _directActions(actions);
    final secondaryActions = _secondaryActions(actions);
    final featuredActions =
        directActions.isNotEmpty ? directActions : secondaryActions;

    return Column(
      children: [
        _buildTopBar(template),
        const SizedBox(height: 20),
        _buildEditorialHero(
          template: template,
          eyebrow: 'SUNSET',
          title: user.company.trim().isEmpty
              ? 'First impressions'
              : user.company.trim(),
          subtitle: user.name.trim().isEmpty
              ? 'Digital business card'
              : user.name.trim(),
          body: _roleLine(user),
          trailing: _buildHeroPortraitCard(user: user, template: template),
          accentAlignment: Alignment.bottomLeft,
        ),
        const SizedBox(height: 18),
        _buildSectionCard(
          template: template,
          title: 'Connect',
          child: _buildPrimaryActions(user, shareUrl, template),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 860;
            final left = Column(
              children: [
                _buildActionHub(
                  actions: featuredActions,
                  template: template,
                  title: directActions.isNotEmpty ? 'Connect now' : 'Links',
                  tileWidth: 88,
                ),
                if (secondaryActions.isNotEmpty &&
                    featuredActions.length != secondaryActions.length) ...[
                  const SizedBox(height: 18),
                  _buildLinkWall(secondaryActions, template, title: 'Profiles'),
                ],
              ],
            );
            final right = Column(
              children: [
                _buildQrCallout(
                  user: user,
                  shareUrl: shareUrl,
                  template: template,
                  title: 'Share Card',
                ),
                const SizedBox(height: 18),
                _buildCompactInfoGrid(user, template),
              ],
            );

            if (!isWide) {
              return Column(
                  children: [left, const SizedBox(height: 18), right]);
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: left),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: right),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildEmeraldLayout({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final secondaryActions = _secondaryActions(actions);
    return Column(
      children: [
        _buildTopBar(template),
        const SizedBox(height: 20),
        _buildEditorialHero(
          template: template,
          eyebrow: 'EMERALD',
          title:
              user.name.trim().isEmpty ? 'Digital profile' : user.name.trim(),
          subtitle: _companyRoleLine(user),
          body: user.description.trim(),
          trailing: _buildHeroPortraitCard(user: user, template: template),
          accentAlignment: Alignment.topLeft,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 860;
            final left = Column(
              children: [
                _buildIdentityPanel(
                  user: user,
                  shareUrl: shareUrl,
                  template: template,
                  centered: false,
                  avatarSize: 96,
                  title: 'Profile',
                ),
                const SizedBox(height: 18),
                _buildInfoStack(user, template),
              ],
            );
            final right = Column(
              children: [
                if (secondaryActions.isNotEmpty) ...[
                  _buildActionHub(
                    actions: secondaryActions,
                    template: template,
                    title: 'Profiles',
                    tileWidth: 84,
                  ),
                  const SizedBox(height: 18),
                ],
                _buildQrCallout(
                  user: user,
                  shareUrl: shareUrl,
                  template: template,
                  title: 'QR Code',
                ),
              ],
            );

            if (!isWide) {
              return Column(
                children: [
                  left,
                  const SizedBox(height: 18),
                  right,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: left),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: right),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildRoseLayout({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final featuredActions = actions;

    return Column(
      children: [
        _buildTopBar(template),
        const SizedBox(height: 20),
        Stack(
          clipBehavior: Clip.none,
          children: [
            _buildEditorialHero(
              template: template,
              eyebrow: 'ROSE',
              title: user.name.trim().isEmpty
                  ? 'Elegant introductions'
                  : user.name.trim(),
              subtitle: _companyRoleLine(user),
              body: user.description.trim(),
              trailing: const SizedBox.shrink(),
              accentAlignment: Alignment.topCenter,
            ),
            Positioned(
              right: 20,
              bottom: -34,
              child: _buildFloatingPortrait(user, template),
            ),
          ],
        ),
        const SizedBox(height: 52),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 880;
            final intro = _buildSectionCard(
              template: template,
              title: 'Profile',
              child: _buildIdentityPanel(
                user: user,
                shareUrl: shareUrl,
                template: template,
                centered: false,
                avatarSize: 84,
                showAvatar: false,
                title: '',
              ),
            );
            final qr = _buildQrCallout(
              user: user,
              shareUrl: shareUrl,
              template: template,
              title: 'QR Code',
            );

            if (!isWide) {
              return Column(
                children: [
                  intro,
                  const SizedBox(height: 18),
                  qr,
                  if (featuredActions.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    _buildActionHub(
                      actions: featuredActions,
                      template: template,
                      title: 'Connect',
                      tileWidth: 84,
                    ),
                  ],
                  const SizedBox(height: 18),
                  _buildCompactInfoGrid(user, template),
                ],
              );
            }

            return Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: intro),
                    const SizedBox(width: 18),
                    Expanded(flex: 4, child: qr),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (featuredActions.isNotEmpty)
                      Expanded(
                        flex: 5,
                        child: _buildActionHub(
                          actions: featuredActions,
                          template: template,
                          title: 'Connect',
                          tileWidth: 84,
                        ),
                      )
                    else
                      const Spacer(flex: 5),
                    if (featuredActions.isNotEmpty) const SizedBox(width: 18),
                    Expanded(
                      flex: 5,
                      child: _buildCompactInfoGrid(user, template),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildEditorialHero({
    required PublicCardTemplate template,
    required String eyebrow,
    required String title,
    required String subtitle,
    required String body,
    required Widget trailing,
    required Alignment accentAlignment,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: template.stageGradient,
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.1),
            blurRadius: 28,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Align(
            alignment: accentAlignment,
            child: Container(
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: template.accentColor.withOpacity(0.12),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 760;
              final textBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow,
                    style: TextStyle(
                      color: template.accentColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: TextStyle(
                      color: template.textPrimaryColor,
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                      height: 0.98,
                      letterSpacing: -1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: template.textSecondaryColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (body.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      body,
                      style: TextStyle(
                        color: template.textMutedColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              );

              if (!isWide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    textBlock,
                    if (trailing is! SizedBox) ...[
                      const SizedBox(height: 22),
                      trailing,
                    ],
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: textBlock),
                  if (trailing is! SizedBox) ...[
                    const SizedBox(width: 20),
                    Expanded(flex: 4, child: trailing),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroPortraitCard({
    required UserModel user,
    required PublicCardTemplate template,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: template.surfaceColor.withOpacity(0.84),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: template.surfaceBorderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _GeneratedAvatar(
            seedText: '${user.name}|${user.company}|${user.role}|portrait',
            size: 92,
            accentColor: template.accentColor,
          ),
          const SizedBox(height: 14),
          Text(
            user.name.trim().isEmpty ? 'Your Name' : user.name.trim(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _roleLine(user),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textMutedColor,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingPortrait(
    UserModel user,
    PublicCardTemplate template,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: template.surfaceColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: _GeneratedAvatar(
        seedText: '${user.name}|${user.company}|${user.role}|floating',
        size: 86,
        accentColor: template.accentColor,
      ),
    );
  }

  Widget _buildSectionCard({
    required PublicCardTemplate template,
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: template.surfaceColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (subtitle != null && subtitle.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(
                color: template.textMutedColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }

  Widget _buildIdentityPanel({
    required UserModel user,
    required String shareUrl,
    required PublicCardTemplate template,
    required bool centered,
    double avatarSize = 104,
    bool showAvatar = true,
    String? title,
  }) {
    return _buildSectionCard(
      template: template,
      title: title ?? (centered ? 'Profile' : 'About'),
      child: Column(
        crossAxisAlignment:
            centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          if (showAvatar) ...[
            Align(
              alignment: centered ? Alignment.center : Alignment.centerLeft,
              child: _GeneratedAvatar(
                seedText: '${user.name}|${user.company}|${user.role}|identity',
                size: avatarSize,
                accentColor: template.accentColor,
              ),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            user.name.trim().isEmpty ? 'Digital Profile' : user.name.trim(),
            textAlign: centered ? TextAlign.center : TextAlign.left,
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _companyRoleLine(user),
            textAlign: centered ? TextAlign.center : TextAlign.left,
            style: TextStyle(
              color: template.accentColor,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (user.description.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              user.description.trim(),
              textAlign: centered ? TextAlign.center : TextAlign.left,
              style: TextStyle(
                color: template.textSecondaryColor,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 18),
          centered
              ? Center(child: _buildPrimaryActions(user, shareUrl, template))
              : _buildPrimaryActions(user, shareUrl, template),
        ],
      ),
    );
  }

  Widget _buildInfoStack(UserModel user, PublicCardTemplate template) {
    final items = _buildConnectEntries(user);

    return _buildSectionCard(
      template: template,
      title: 'Connect',
      subtitle: 'Direct contact options without duplicate clutter.',
      child: Column(
        children: [
          if (items.isEmpty)
            _buildSectionEmptyState(
              template: template,
              icon: Icons.contact_support_outlined,
              title: 'No direct channels shared yet',
              message: 'This card does not include phone, email, website, or LinkedIn details.',
            )
          else
            ...items.expand<Widget>((item) {
              final widgets = <Widget>[
                _ConnectEntryCard(
                  item: item,
                  template: template,
                  onPrimaryTap: item.primaryUri == null
                      ? null
                      : () => _launchUri(
                            item.primaryUri!,
                            errorMessage: 'Could not open ${item.label}.',
                          ),
                  onSecondaryTap: item.secondaryUri == null
                      ? null
                      : () => _launchUri(
                            item.secondaryUri!,
                            errorMessage: 'Could not open ${item.secondaryLabel ?? item.label}.',
                          ),
                ),
              ];
              if (item != items.last) {
                widgets.add(const SizedBox(height: 12));
              }
              return widgets;
            }),
        ],
      ),
    );
  }

  Widget _buildCompactInfoGrid(UserModel user, PublicCardTemplate template) {
    final allActions = _buildActions(user);
    final directCount = _directActions(allActions).length;
    final secondaryCount = _secondaryActions(allActions).length;
    final items = <_MiniInfoItem>[
      _MiniInfoItem(
        icon: Icons.person_outline_rounded,
        label: 'Role',
        value: user.role.trim().isEmpty ? 'Not shared' : user.role.trim(),
      ),
      _MiniInfoItem(
        icon: Icons.business_center_outlined,
        label: 'Company',
        value: user.company.trim().isEmpty ? 'Not shared' : user.company.trim(),
      ),
      _MiniInfoItem(
        icon: Icons.perm_contact_calendar_outlined,
        label: 'Direct channels',
        value: directCount == 0 ? 'Not shared' : '$directCount available',
      ),
      _MiniInfoItem(
        icon: Icons.travel_explore_rounded,
        label: 'Social links',
        value: secondaryCount == 0 ? 'Not shared' : '$secondaryCount linked',
      ),
      _MiniInfoItem(
        icon: Icons.qr_code_2_rounded,
        label: 'Sharing',
        value: 'QR and public link ready',
      ),
      _MiniInfoItem(
        icon: Icons.swap_horiz_rounded,
        label: 'Lead capture',
        value: user.leadCaptureEnabled ? 'Enabled' : 'Off',
      ),
    ];

    return _buildSectionCard(
      template: template,
      title: 'Overview',
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: items
            .map(
              (item) => _MiniInfoCard(
                item: item,
                template: template,
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _buildQrCallout({
    required UserModel user,
    required String shareUrl,
    required PublicCardTemplate template,
    required String title,
  }) {
    return _buildSectionCard(
      template: template,
      title: title,
      child: Center(
        child: _QrPreview(
          user: user,
          qrData: shareUrl,
          template: template,
        ),
      ),
    );
  }

  Widget _buildActionHub({
    required List<_ShareAction> actions,
    required PublicCardTemplate template,
    required String title,
    required double tileWidth,
  }) {
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }

    return _buildSectionCard(
      template: template,
      title: title,
      child: Wrap(
        spacing: 14,
        runSpacing: 14,
        children: actions
            .map(
              (action) => SizedBox(
                width: tileWidth,
                child: _ReferenceActionTile(
                  action: action,
                  template: template,
                  onTap: () async {
                    final uri = action.uri;
                    if (uri == null) {
                      _showMessage('${action.label} is not configured yet.');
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
    );
  }

  Widget _buildClassicHeroBanner({
    required UserModel user,
    required int directCount,
    required int secondaryCount,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final introLine = user.description.trim().isEmpty
        ? 'Everything you need to connect, save, and follow up in one place.'
        : user.description.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: template.stageGradient,
        ),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.1),
            blurRadius: 28,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -12,
            child: Container(
              width: 138,
              height: 138,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: template.accentColor.withOpacity(0.12),
              ),
            ),
          ),
          Positioned(
            left: -28,
            bottom: -34,
            child: Container(
              width: 122,
              height: 122,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: template.primaryColor.withOpacity(0.08),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 760;
              final textColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: template.surfaceColor.withOpacity(0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: template.surfaceBorderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 16,
                          color: template.accentColor,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Public card',
                          style: TextStyle(
                            color: template.textPrimaryColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    user.name.trim().isEmpty
                        ? 'Digital profile'
                        : user.name.trim(),
                    style: TextStyle(
                      color: template.textPrimaryColor,
                      fontSize: 40,
                      fontWeight: FontWeight.w900,
                      height: 0.95,
                      letterSpacing: -1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _companyRoleLine(user),
                    style: TextStyle(
                      color: template.accentColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Text(
                      introLine,
                      style: TextStyle(
                        color: template.textSecondaryColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        height: 1.55,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _buildClassicStatChip(
                        template: template,
                        icon: Icons.business_center_rounded,
                        label: 'Company',
                        value: user.company.trim().isEmpty
                            ? 'Independent'
                            : user.company.trim(),
                      ),
                      _buildClassicStatChip(
                        template: template,
                        icon: Icons.perm_contact_calendar_rounded,
                        label: 'Direct',
                        value: directCount == 0
                            ? 'Private'
                            : '$directCount ${directCount == 1 ? 'method' : 'methods'}',
                      ),
                      _buildClassicStatChip(
                        template: template,
                        icon: Icons.travel_explore_rounded,
                        label: 'Profiles',
                        value: secondaryCount == 0
                            ? 'Clean card'
                            : '$secondaryCount linked',
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _buildPrimaryActions(user, shareUrl, template),
                ],
              );

              final spotlight = _buildClassicSpotlightCard(
                user: user,
                template: template,
              );

              if (!isWide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    textColumn,
                    const SizedBox(height: 18),
                    spotlight,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(flex: 6, child: textColumn),
                  const SizedBox(width: 20),
                  Expanded(flex: 4, child: spotlight),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildClassicSpotlightCard({
    required UserModel user,
    required PublicCardTemplate template,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: template.surfaceColor.withOpacity(0.9),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _GeneratedAvatar(
            seedText: '${user.name}|${user.company}|${user.role}|classic',
            size: 104,
            accentColor: template.accentColor,
          ),
          const SizedBox(height: 16),
          Text(
            user.name.trim().isEmpty ? 'Digital profile' : user.name.trim(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _roleLine(user),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textMutedColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: template.quickPanelColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: template.surfaceBorderColor),
            ),
            child: Column(
              children: [
                Text(
                  'Ready to connect',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: template.textPrimaryColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Use the contact card below for direct channels and the QR section for instant sharing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: template.textMutedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassicStatChip({
    required PublicCardTemplate template,
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 132, maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: template.surfaceColor.withOpacity(0.9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: template.surfaceBorderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: template.iconPanelColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: template.primaryColor, size: 18),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: template.textMutedColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: template.textPrimaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(PublicCardTemplate template) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: template.topBarColor.withOpacity(0.96),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: template.surfaceColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Image.asset('assets/images/tago-logo-no-caption-square.png'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Digital business card',
                  style: TextStyle(
                    color: template.textPrimaryColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Clean, fast, and ready to share',
                  style: TextStyle(
                    color: template.textMutedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: template.iconPanelColor,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: template.surfaceBorderColor),
            ),
            child: Text(
              'Public card',
              style: TextStyle(
                color: template.accentColor,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassicDetailsStage({
    required UserModel user,
    required List<_ShareAction> actions,
    required String shareUrl,
    required PublicCardTemplate template,
  }) {
    final secondaryActions = _secondaryActions(actions);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 860;
        final overview = _buildCompactInfoGrid(user, template);
        final qr = _buildQrCallout(
          user: user,
          shareUrl: shareUrl,
          template: template,
          title: 'Scan to connect',
        );
        final contact = _buildInfoStack(user, template);

        if (!isWide) {
          return Column(
            children: [
              overview,
              const SizedBox(height: 18),
              qr,
              const SizedBox(height: 18),
              contact,
              if (secondaryActions.isNotEmpty) ...[
                const SizedBox(height: 18),
                _buildActionHub(
                  actions: secondaryActions,
                  template: template,
                  title: 'Profiles',
                  tileWidth: 88,
                ),
              ],
            ],
          );
        }

        return Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 6, child: overview),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: qr),
              ],
            ),
            const SizedBox(height: 18),
            if (secondaryActions.isNotEmpty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: contact),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 5,
                    child: _buildActionHub(
                      actions: secondaryActions,
                      template: template,
                      title: 'Profiles',
                      tileWidth: 88,
                    ),
                  ),
                ],
              )
            else
              contact,
          ],
        );
      },
    );
  }

  Widget _buildPrimaryActions(
    UserModel user,
    String shareUrl,
    PublicCardTemplate template,
  ) {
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
          backgroundColor: template.primaryColor,
          foregroundColor: template.primaryForegroundColor,
          onPressed: _isSavingToPhone ? null : () => _saveToPhone(user),
        ),
        _PrimaryActionButton(
          label: 'Share Link',
          icon: const Icon(Icons.ios_share_rounded, size: 18),
          backgroundColor: template.secondaryColor,
          foregroundColor: template.secondaryForegroundColor,
          onPressed: () => Share.share(
            'Check out ${user.name}\'s digital card: $shareUrl',
          ),
        ),
      ],
    );
  }

  Widget _buildLeadCaptureForm(PublicCardTemplate template) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: template.surfaceColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: template.surfaceBorderColor),
        boxShadow: [
          BoxShadow(
            color: template.textPrimaryColor.withOpacity(0.12),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Share your info back',
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 18),
          _buildLeadField(
            controller: _leadNameController,
            hint: 'Your Name',
            icon: Icons.person_outline_rounded,
            template: template,
          ),
          const SizedBox(height: 12),
          _buildLeadField(
            controller: _leadEmailController,
            hint: 'Email Address',
            icon: Icons.alternate_email_rounded,
            template: template,
          ),
          const SizedBox(height: 12),
          _buildLeadField(
            controller: _leadPhoneController,
            hint: 'Phone Number',
            icon: Icons.phone_iphone_rounded,
            template: template,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => setState(() => _leadSubmitted = true),
              style: FilledButton.styleFrom(
                backgroundColor: template.primaryColor,
                foregroundColor: template.primaryForegroundColor,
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
    required PublicCardTemplate template,
  }) {
    return TextField(
      controller: controller,
      style: TextStyle(
        color: template.textPrimaryColor,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: template.textMutedColor.withOpacity(0.8)),
        prefixIcon: Icon(icon, size: 20, color: template.textMutedColor),
        filled: true,
        fillColor: template.quickPanelColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: template.surfaceBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: template.primaryColor, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildLeadSuccess(PublicCardTemplate template) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: template.successBackgroundColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: template.successBorderColor),
      ),
      child: Column(
        children: [
          Icon(
            Icons.check_circle_rounded,
            color: template.primaryColor,
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            'Info Sent!',
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'They will be notified of your visit.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textSecondaryColor,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkWall(
    List<_ShareAction> actions,
    PublicCardTemplate template, {
    String title = 'More links',
  }) {
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }

    return _buildSectionCard(
      template: template,
      title: title,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: actions
            .map(
              (action) => _LinkChip(
                action: action,
                template: template,
                onTap: () async {
                  final uri = action.uri;
                  if (uri == null) {
                    _showMessage('${action.label} is not configured yet.');
                    return;
                  }
                  await _launchUri(
                    uri,
                    errorMessage: 'Could not open ${action.label}.',
                  );
                },
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _buildBranding(PublicCardTemplate template) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: template.surfaceColor.withOpacity(0.88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: template.surfaceBorderColor),
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/images/tago-logo-no-caption.png',
            height: 34,
          ),
          const SizedBox(height: 10),
          Text(
            'Powered by AI networking and instant card sharing',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textMutedColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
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

  Widget _buildSectionEmptyState({
    required PublicCardTemplate template,
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: template.quickPanelColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: template.surfaceBorderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: template.iconBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: template.primaryColor, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textPrimaryColor,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: template.textMutedColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  List<_ConnectEntry> _buildConnectEntries(UserModel user) {
    final phoneEntries = resolvePhoneEntries(
      primary: user.phone,
      secondary: user.phoneAlt,
    );
    final items = <_ConnectEntry>[];

    if (user.email.trim().isNotEmpty) {
      final email = user.email.trim();
      items.add(
        _ConnectEntry(
          label: 'Email',
          value: email,
          icon: Icons.alternate_email_rounded,
          color: const Color(0xFFEA4335),
          primaryLabel: 'Email',
          primaryUri: Uri.parse('mailto:$email'),
        ),
      );
    }

    for (var index = 0; index < phoneEntries.length; index++) {
      final phone = phoneEntries[index].trim();
      if (phone.isEmpty) {
        continue;
      }
      items.add(
        _ConnectEntry(
          label: index == 0 ? 'Phone' : 'Alternate phone',
          value: phone,
          icon: Icons.phone_rounded,
          color: index == 0 ? const Color(0xFF1F9D55) : const Color(0xFF0EA5A4),
          primaryLabel: 'Call',
          primaryUri: Uri.parse('tel:$phone'),
          secondaryLabel: 'WhatsApp',
          secondaryUri: Uri.parse('https://wa.me/${_digitsOnly(phone)}'),
        ),
      );
    }

    if (user.website.trim().isNotEmpty) {
      final website = user.website.trim();
      items.add(
        _ConnectEntry(
          label: 'Website',
          value: _displayUriValue(website),
          icon: Icons.public_rounded,
          color: const Color(0xFF2563EB),
          primaryLabel: 'Visit',
          primaryUri: _tryParseWebUri(website),
        ),
      );
    }

    if (user.linkedin.trim().isNotEmpty) {
      final linkedin = user.linkedin.trim();
      items.add(
        _ConnectEntry(
          label: 'LinkedIn',
          value: _displayUriValue(linkedin),
          icon: Icons.work_outline_rounded,
          color: const Color(0xFF0077B5),
          primaryLabel: 'Open',
          primaryUri: _tryParseWebUri(linkedin),
        ),
      );
    }

    return items;
  }

  List<_ShareAction> _directActions(List<_ShareAction> actions) {
    return actions.where(_isDirectAction).toList(growable: false);
  }

  List<_ShareAction> _secondaryActions(List<_ShareAction> actions) {
    return actions.where((action) => !_isDirectAction(action)).toList(
          growable: false,
        );
  }

  bool _isDirectAction(_ShareAction action) {
    final label = action.label.toLowerCase().trim();
    return label == 'email' ||
        label.startsWith('call') ||
        label.startsWith('whatsapp') ||
        label == 'website' ||
        label == 'linkedin';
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

class _ConnectEntry {
  const _ConnectEntry({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.primaryLabel,
    required this.primaryUri,
    this.secondaryLabel,
    this.secondaryUri,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String primaryLabel;
  final Uri? primaryUri;
  final String? secondaryLabel;
  final Uri? secondaryUri;
}

class _ConnectEntryCard extends StatelessWidget {
  const _ConnectEntryCard({
    required this.item,
    required this.template,
    this.onPrimaryTap,
    this.onSecondaryTap,
  });

  final _ConnectEntry item;
  final PublicCardTemplate template;
  final VoidCallback? onPrimaryTap;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: template.iconPanelColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: template.surfaceBorderColor),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: item.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(item.icon, color: item.color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      style: TextStyle(
                        color: template.textMutedColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: template.textPrimaryColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ConnectActionButton(
                  label: item.primaryLabel,
                  color: item.color,
                  foregroundColor: template.textPrimaryColor,
                  backgroundColor: template.surfaceColor,
                  onTap: onPrimaryTap,
                ),
              ),
              if (item.secondaryLabel != null && item.secondaryUri != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _ConnectActionButton(
                    label: item.secondaryLabel!,
                    color: item.color,
                    foregroundColor: template.primaryForegroundColor,
                    backgroundColor: item.color,
                    onTap: onSecondaryTap,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ConnectActionButton extends StatelessWidget {
  const _ConnectActionButton({
    required this.label,
    required this.color,
    required this.foregroundColor,
    required this.backgroundColor,
    this.onTap,
  });

  final String label;
  final Color color;
  final Color foregroundColor;
  final Color backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: onTap == null ? color.withOpacity(0.14) : color.withOpacity(0.26),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: onTap == null ? color.withOpacity(0.5) : foregroundColor,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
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
    required this.colorIndex,
  });

  final double horizontalFactor;
  final double size;
  final double drift;
  final double rotationOffset;
  final double speedFactor;
  final double delayFactor;
  final int colorIndex;
}

class _PaperRainPainter extends CustomPainter {
  const _PaperRainPainter({
    required this.progress,
    required this.papers,
    required this.palette,
  });

  final double progress;
  final List<_PaperDrop> papers;
  final List<Color> palette;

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
      final color = palette[paper.colorIndex % palette.length];
      final paint = Paint()..color = color.withOpacity(opacity);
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
    return oldDelegate.progress != progress ||
        oldDelegate.papers != papers ||
        oldDelegate.palette != palette;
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

class _ReferenceActionTile extends StatelessWidget {
  const _ReferenceActionTile({
    required this.action,
    required this.template,
    required this.onTap,
  });

  final _ShareAction action;
  final PublicCardTemplate template;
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
                  template.surfaceColor,
                  action.color.withOpacity(0.16),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: action.color.withOpacity(0.22),
              ),
              boxShadow: [
                BoxShadow(
                  color: template.textPrimaryColor.withOpacity(0.1),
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
            style: TextStyle(
              color: template.textSecondaryColor,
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
    required this.template,
  });

  final UserModel user;
  final String qrData;
  final PublicCardTemplate template;

  @override
  Widget build(BuildContext context) {
    final displayName =
        user.name.trim().isEmpty ? 'Share Card' : user.name.trim();

    return SizedBox(
      width: 220,
      height: 270,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 10,
            top: 20,
            child: Container(
              width: 168,
              height: 168,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: template.accentColor.withOpacity(0.12),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 30,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: template.primaryColor.withOpacity(0.08),
              ),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ReferenceQrWidget(
                data: qrData,
                size: 176,
              ),
              const SizedBox(height: 16),
              Text(
                displayName,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: template.textPrimaryColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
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

class _LinkChip extends StatelessWidget {
  const _LinkChip({
    required this.action,
    required this.template,
    required this.onTap,
  });

  final _ShareAction action;
  final PublicCardTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: template.quickPanelColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: action.color.withOpacity(0.18)),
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

class _MiniInfoItem {
  const _MiniInfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;
}

class _MiniInfoCard extends StatelessWidget {
  const _MiniInfoCard({
    required this.item,
    required this.template,
  });

  final _MiniInfoItem item;
  final PublicCardTemplate template;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: template.quickPanelColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: template.surfaceBorderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: template.iconBackgroundColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                item.icon,
                color: template.primaryColor,
                size: 18,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              item.label,
              style: TextStyle(
                color: template.textMutedColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: template.textPrimaryColor,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                height: 1.35,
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

String _displayUriValue(String rawValue) {
  final uri = _tryParseWebUri(rawValue);
  if (uri == null) {
    return rawValue.trim();
  }

  final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
  final path = uri.pathSegments.where((segment) => segment.isNotEmpty).join('/');
  if (path.isEmpty) {
    return host;
  }
  return '$host/$path';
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
