import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/user_model.dart';
import '../../providers/card_provider.dart';
import '../../providers/contact_provider.dart';
import '../../services/qr_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/card_share_text.dart';
import '../../utils/local_file_image.dart';
import '../../utils/phone_utils.dart';
import '../../widgets/contact_tile.dart';
import '../../widgets/nfc_upsell_dialog.dart';
import '../../widgets/reference_qr_widget.dart';
import '../contacts/contact_detail_screen.dart';
import '../profile/edit_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onQuickNavigate});

  final void Function(int index) onQuickNavigate;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late PageController _pageController;
  int _pageIndex = 0;
  bool _didInitController = false;
  bool _didScheduleInitialNfcPopup = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitController) {
      _didInitController = true;
      final initial = context.read<CardProvider>().activeCardIndex;
      _pageIndex = initial;
      _pageController =
          PageController(viewportFraction: 0.9, initialPage: initial);
    }

    if (_didScheduleInitialNfcPopup) {
      return;
    }
    _didScheduleInitialNfcPopup = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) {
        return;
      }
      await showNfcPopupIfNeeded(context);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openEdit(UserModel user) async {
    final shouldShowNfcPopup = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => EditProfileScreen(initialCard: user),
          ),
        ) ??
        false;
    if (!mounted || !shouldShowNfcPopup) {
      return;
    }
    await showNfcPopupIfNeeded(context);
  }

  Future<void> _shareCard(UserModel user, String payload) async {
    await Share.share(buildCardShareText(user: user, payload: payload));
  }

  Future<void> _addNewCard() async {
    final cardProvider = context.read<CardProvider>();
    final newCard = await cardProvider.createNewCardVariant();
    final target = cardProvider.myCards.length - 1;
    setState(() => _pageIndex = target);
    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    if (!mounted) {
      return;
    }
    await _openEdit(newCard);
  }

  @override
  Widget build(BuildContext context) {
    final cardProvider = context.watch<CardProvider>();
    final contactProvider = context.watch<ContactProvider>();
    final qrService = context.read<QrService>();
    final cards = cardProvider.myCards;
    final recent = contactProvider.recentContacts;

    final hasCards = cards.isNotEmpty;
    final safePageIndex = hasCards ? _pageIndex.clamp(0, cards.length - 1) : 0;
    final isAddPage = hasCards && _pageIndex == cards.length;
    final selectedCard = (!hasCards || isAddPage) ? null : cards[safePageIndex];
    final activeCard = selectedCard ?? (hasCards ? cards[safePageIndex] : null);
    final isQrUnlocked = activeCard != null && _isCardReady(activeCard);
    final payload = selectedCard == null
        ? null
        : qrService.createPayloadFromUser(selectedCard);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: Stack(
        children: [
          Positioned(
            top: -130,
            left: -90,
            child: _buildGlow(330, AppTheme.glowPrimary(context)),
          ),
          Positioned(
            top: 120,
            right: -120,
            child: _buildGlow(300, AppTheme.glowSecondary(context)),
          ),
          RefreshIndicator(
            onRefresh: () => contactProvider.loadContacts(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hasCards)
                          Align(
                            alignment: Alignment.center,
                            child: _HomeQrPanel(
                              payload: payload,
                              isLocked: !isQrUnlocked || payload == null,
                              onUnlockTap: () async {
                                if (selectedCard != null) {
                                  await _openEdit(selectedCard);
                                  return;
                                }
                                await _addNewCard();
                              },
                            ),
                          ),
                        if (hasCards) const SizedBox(height: 18),
                        SizedBox(
                          height: 208,
                          child: PageView.builder(
                            controller: _pageController,
                            itemCount: hasCards ? cards.length + 1 : 1,
                            onPageChanged: (index) {
                              setState(() => _pageIndex = index);
                              if (index < cards.length) {
                                context
                                    .read<CardProvider>()
                                    .switchActiveCard(index);
                              }
                            },
                            itemBuilder: (context, index) {
                              if (!hasCards || index == cards.length) {
                                return _AddCardSlide(onAdd: _addNewCard);
                              }
                              return _BusinessCardPreview(user: cards[index]);
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        _CardSwipeHint(
                          pageCount: hasCards ? cards.length + 1 : 1,
                          pageIndex: _pageIndex,
                        ),
                        const SizedBox(height: 14),
                        if (selectedCard != null &&
                            payload != null &&
                            isQrUnlocked)
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      _shareCard(selectedCard, payload),
                                  icon: const Icon(Icons.ios_share_rounded),
                                  label: const Text('Share Card'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _openEdit(selectedCard),
                                  icon: const Icon(Icons.edit_rounded),
                                  label: const Text('Edit Profile'),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 24),
                        Text(
                          'Network smarter',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textStrong(context),
                          ),
                        ),
                        const SizedBox(height: 22),
                        _buildMetricGrid(
                          connections: contactProvider.contacts.length,
                          leads: contactProvider.highLeadCount,
                          shares:
                              selectedCard?.analytics['shares'] as int? ?? 0,
                          reminders: contactProvider.upcomingReminders.length,
                        ),
                        const SizedBox(height: 24),
                        _buildSectionHeader(
                          title: 'Recent Connections',
                          actionLabel: 'See All',
                          onTap: () => widget.onQuickNavigate(2),
                        ),
                      ],
                    ),
                  ),
                ),
                if (recent.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _buildEmptyPanel(
                        'No connections saved yet. Start from the Scan tab to build your pipeline.',
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final contact = recent[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ContactTile(
                              contact: contact,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ContactDetailScreen(
                                      contactId: contact.id),
                                ),
                              ),
                            ),
                          );
                        },
                        childCount: recent.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricGrid({
    required int connections,
    required int leads,
    required int shares,
    required int reminders,
  }) {
    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.85,
      children: [
        _StatPanel(
          label: 'Connections',
          value: '$connections',
          accent: AppTheme.primary,
        ),
        _StatPanel(
          label: 'High Leads',
          value: '$leads',
          accent: AppTheme.secondary,
        ),
        _StatPanel(
          label: 'Shares',
          value: '$shares',
          accent: AppTheme.accent,
        ),
        _StatPanel(
          label: 'Reminders',
          value: '$reminders',
          accent: const Color(0xFF10B981),
        ),
      ],
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppTheme.textStrong(context),
          ),
        ),
        TextButton(onPressed: onTap, child: Text(actionLabel)),
      ],
    );
  }

  Widget _buildEmptyPanel(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Text(
        text,
        style: TextStyle(color: AppTheme.textSoft(context), height: 1.5),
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

  bool _isCardReady(UserModel card) {
    final hasName = card.name.trim().isNotEmpty;
    final hasRole = card.role.trim().isNotEmpty;
    final hasCompany = card.company.trim().isNotEmpty;
    final hasContactPoint = card.phone.trim().isNotEmpty ||
        card.phoneAlt.trim().isNotEmpty ||
        card.email.trim().isNotEmpty ||
        card.website.trim().isNotEmpty ||
        card.linkedin.trim().isNotEmpty;
    return hasName && hasRole && hasCompany && hasContactPoint;
  }
}

class _CardSwipeHint extends StatelessWidget {
  const _CardSwipeHint({
    required this.pageCount,
    required this.pageIndex,
  });

  final int pageCount;
  final int pageIndex;

  @override
  Widget build(BuildContext context) {
    if (pageCount <= 1) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.swipe_rounded,
              color: AppTheme.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Swipe cards',
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(pageCount, (index) {
              final selected = index == pageIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: EdgeInsets.only(right: index == pageCount - 1 ? 0 : 6),
                width: selected ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.primary
                      : AppTheme.primary.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _HomeQrPanel extends StatelessWidget {
  const _HomeQrPanel({
    required this.payload,
    required this.isLocked,
    required this.onUnlockTap,
  });

  final String? payload;
  final bool isLocked;
  final VoidCallback onUnlockTap;

  @override
  Widget build(BuildContext context) {
    final previewPayload = payload ?? 'locked_qr_preview';

    return ReferenceQrWidget(
      data: previewPayload,
      size: 196,
      locked: isLocked,
    );
  }
}

class _BusinessCardPreview extends StatelessWidget {
  const _BusinessCardPreview({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final avatarImage = localFileImageProvider(user.profilePhotoPath);
    final hasFacebook = user.appLinks.keys.any(
      (key) => key.toLowerCase().contains('facebook'),
    );
    final phoneLines = resolvePhoneEntries(
      primary: user.phone,
      secondary: user.phoneAlt,
    );
    final hasPhone = phoneLines.isNotEmpty;
    final hasEmail = user.email.trim().isNotEmpty;
    final displayName =
        user.name.trim().isEmpty ? 'Your Name' : user.name.trim();
    final displayRole =
        user.role.trim().isEmpty ? 'Digital profile' : user.role.trim();
    final displayCompany =
        user.company.trim().isEmpty ? 'Your Brand' : user.company.trim();
    final compact = MediaQuery.sizeOf(context).width < 380;
    final cardPadding = compact
        ? const EdgeInsets.fromLTRB(18, 13, 14, 12)
        : const EdgeInsets.fromLTRB(22, 16, 18, 14);
    final sideWidth = compact ? 48.0 : 62.0;
    final avatarRadius = compact ? 22.0 : 28.0;
    final avatarFontSize = compact ? 18.0 : 22.0;
    final iconSize = compact ? 20.0 : 24.0;
    final contentGap = compact ? 10.0 : 14.0;
    final nameFontSize = compact ? 17.0 : 20.0;
    final roleFontSize = compact ? 11.5 : 13.0;
    final logoWidth = compact ? 44.0 : 58.0;
    final logoHeight = compact ? 15.0 : 18.0;
    final contactIconSize = compact ? 11.0 : 13.0;
    final contactFontSize = compact ? 10.0 : 11.5;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateX(-0.035)
          ..rotateY(0.028),
        child: AspectRatio(
          aspectRatio: 1.62,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[
                  Color(0xFF10162F),
                  Color(0xFF1F2756),
                  Color(0xFF4E60D8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.34),
                  blurRadius: 28,
                  offset: const Offset(0, 20),
                ),
                BoxShadow(
                  color: AppTheme.primary.withOpacity(0.22),
                  blurRadius: 18,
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
                  width: 8,
                  child: ColoredBox(color: Colors.white.withOpacity(0.2)),
                ),
                Positioned(
                  left: 8,
                  top: 0,
                  bottom: 0,
                  width: 1,
                  child: ColoredBox(color: Colors.black.withOpacity(0.28)),
                ),
                Positioned(
                  right: -34,
                  bottom: -48,
                  child: Container(
                    width: 126,
                    height: 126,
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
                  height: 42,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withOpacity(0.18),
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
                          crossAxisAlignment: CrossAxisAlignment.center,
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: nameFontSize,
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
                                SizedBox(width: compact ? 6 : 8),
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
                                _CardContactLine(
                                  icon: Icons.apartment_rounded,
                                  value: displayCompany,
                                  iconSize: contactIconSize,
                                  fontSize: contactFontSize,
                                ),
                                if (hasEmail)
                                  _CardContactLine(
                                    icon: Icons.email_rounded,
                                    value: user.email.trim(),
                                    iconSize: contactIconSize,
                                    fontSize: contactFontSize,
                                  ),
                                if (hasPhone)
                                  _CardContactLine(
                                    icon: Icons.phone_rounded,
                                    value: phoneLines.first,
                                    iconSize: contactIconSize,
                                    fontSize: contactFontSize,
                                  ),
                                if (hasFacebook)
                                  _CardContactLine(
                                    icon: Icons.facebook,
                                    value: 'Facebook',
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
      ),
    );
  }
}

class _CardContactLine extends StatelessWidget {
  const _CardContactLine({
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
          const SizedBox(width: 6),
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

class _AddCardSlide extends StatelessWidget {
  const _AddCardSlide({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onAdd,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.panel(context),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_rounded,
                size: 36,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Create Another Card',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20,
                color: AppTheme.textStrong(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Add another profile style for your team or brand.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSoft(context),
                height: 1.4,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPanel extends StatelessWidget {
  const _StatPanel({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 18,
              height: 1,
              fontWeight: FontWeight.w800,
              color: AppTheme.textStrong(context),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              fontSize: 11,
              height: 1.15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
