import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/nfc_order.dart';
import '../../providers/app_settings_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/card_provider.dart';
import '../../providers/contact_provider.dart';
import '../../providers/nfc_order_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/local_file_image.dart';
import '../../widgets/nfc_upsell_dialog.dart';
import '../admin/nfc_orders_admin_screen.dart';
import '../card/my_card_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _didRequestOrders = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didRequestOrders) {
      return;
    }
    _didRequestOrders = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<NfcOrderProvider>().loadOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final cardProvider = context.watch<CardProvider>();
    final nfcOrderProvider = context.watch<NfcOrderProvider>();
    final card = cardProvider.myCard;
    final user = auth.currentUser;
    final authActions = context.read<AuthProvider>();
    final cardActions = context.read<CardProvider>();
    final contactActions = context.read<ContactProvider>();
    final orderActions = context.read<NfcOrderProvider>();

    final displayName = card?.name ?? user?.name ?? 'Your Profile';
    final email = user?.authEmail.trim() ?? '';
    final company = card?.company.trim() ?? '';
    final role = card?.role.trim() ?? '';
    final avatar = localFileImageProvider(card?.profilePhotoPath);
    final latestOrder = nfcOrderProvider.latestOrder;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        title: const Text('Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _HeaderCard(
            displayName: displayName,
            email: email,
            company: company,
            role: role,
            avatar: avatar,
            onEditTap: card == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => EditProfileScreen(initialCard: card),
                      ),
                    ),
            onOpenCardTap: card == null
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const MyCardScreen(),
                      ),
                    ),
          ),
          const SizedBox(height: 18),
          const _SectionLabel(
            title: 'Your orders',
          ),
          const SizedBox(height: 12),
          _NfcOrderBanner(
            latestOrder: latestOrder,
            onOrderTap: () => startNfcOrderFlow(
              context,
              source: 'profile_screen',
            ),
          ),
          const SizedBox(height: 12),
          if (nfcOrderProvider.orders.isEmpty)
            _InfoCard(
              icon: Icons.inventory_2_rounded,
              title: nfcOrderProvider.isLoading
                  ? 'Loading your orders'
                  : 'No NFC orders yet',
              subtitle: nfcOrderProvider.isLoading
                  ? 'Checking your latest updates.'
                  : 'Your first order will appear here.',
            )
          else
            Column(
              children: nfcOrderProvider.orders
                  .take(3)
                  .map(
                    (order) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _OrderTile(order: order),
                    ),
                  )
                  .toList(growable: false),
            ),
          if (nfcOrderProvider.errorMessage != null &&
              nfcOrderProvider.errorMessage!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              nfcOrderProvider.errorMessage!,
              style: const TextStyle(
                color: Color(0xFFDC2626),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 20),
          const _SectionLabel(
            title: 'Account',
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 400;
              final itemWidth = isCompact
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 10) / 2;

              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: itemWidth,
                    child: _ShortcutTile(
                      icon: Icons.edit_rounded,
                      title: 'Edit profile',
                      subtitle: 'Update your card details and links',
                      onTap: card == null
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      EditProfileScreen(initialCard: card),
                                ),
                              ),
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _ShortcutTile(
                      icon: Icons.qr_code_2_rounded,
                      title: 'My digital card',
                      subtitle: 'Preview your public card and QR',
                      onTap: card == null
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const MyCardScreen(),
                                ),
                              ),
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _ShortcutTile(
                      icon: Icons.admin_panel_settings_rounded,
                      title: 'NFC orders admin',
                      subtitle: 'Review live NFC orders from Firestore',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const NfcOrdersAdminScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          _AccountPanel(
            email: email,
            selectedTheme: settings.themeMode,
            onThemeChanged: settings.setThemeMode,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await authActions.logout();
                cardActions.clear();
                contactActions.clear();
                orderActions.clear();
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Logout'),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.displayName,
    required this.email,
    required this.company,
    required this.role,
    required this.avatar,
    required this.onEditTap,
    required this.onOpenCardTap,
  });

  final String displayName;
  final String email;
  final String company;
  final String role;
  final ImageProvider<Object>? avatar;
  final VoidCallback? onEditTap;
  final VoidCallback? onOpenCardTap;

  @override
  Widget build(BuildContext context) {
    final chips = <String>[
      if (role.isNotEmpty) role,
      if (company.isNotEmpty) company,
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: AppTheme.primary.withOpacity(0.12),
                backgroundImage: avatar,
                child: avatar == null
                    ? Text(
                        displayName.isEmpty
                            ? '?'
                            : displayName[0].toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 24,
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
                      'Hello, $displayName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.textStrong(context),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email.isEmpty
                          ? 'Add your email to complete your account.'
                          : email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.textSoft(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: chips
                  .map(
                    (item) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        item,
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onEditTap,
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenCardTap,
                  icon: const Icon(Icons.badge_rounded),
                  label: const Text('My Card'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: AppTheme.textStrong(context),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _NfcOrderBanner extends StatelessWidget {
  const _NfcOrderBanner({
    required this.latestOrder,
    required this.onOrderTap,
  });

  final NfcOrder? latestOrder;
  final VoidCallback onOrderTap;

  @override
  Widget build(BuildContext context) {
    final latestStatus = latestOrder?.status.label ?? 'Ready to order';
    final accent = switch (latestOrder?.status) {
      NfcOrderStatus.pending => const Color(0xFFF59E0B),
      NfcOrderStatus.processing => const Color(0xFF3B82F6),
      NfcOrderStatus.paid => const Color(0xFF2563EB),
      NfcOrderStatus.shipped => const Color(0xFF7C3AED),
      NfcOrderStatus.completed => const Color(0xFF10B981),
      NfcOrderStatus.cancelled => const Color(0xFFDC2626),
      null => AppTheme.primary,
    };
    final helperText = latestOrder == null
        ? 'Fast sharing with one tap.'
        : 'Order ID: ${latestOrder!.id}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.isDark(context)
              ? const [Color(0xFF1C2146), Color(0xFF2B336B)]
              : const [Color(0xFFF8F4FF), Color(0xFFE9F0FF)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white
                      .withOpacity(AppTheme.isDark(context) ? 0.08 : 0.7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.contactless_rounded,
                  color: AppTheme.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NFC Card',
                      style: TextStyle(
                        color: AppTheme.textStrong(context),
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        latestStatus,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            helperText,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onOrderTap,
              icon: const Icon(Icons.shopping_bag_rounded),
              label: Text(latestOrder == null ? 'Order Card' : 'Open Order'),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppTheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppTheme.textSoft(context),
                    fontWeight: FontWeight.w600,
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

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final NfcOrder order;

  @override
  Widget build(BuildContext context) {
    final accent = switch (order.status) {
      NfcOrderStatus.pending => const Color(0xFFF59E0B),
      NfcOrderStatus.processing => const Color(0xFF3B82F6),
      NfcOrderStatus.paid => const Color(0xFF2563EB),
      NfcOrderStatus.shipped => const Color(0xFF7C3AED),
      NfcOrderStatus.completed => const Color(0xFF10B981),
      NfcOrderStatus.cancelled => const Color(0xFFDC2626),
    };
    final createdAt = order.createdAt;
    final createdLabel =
        '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year}';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.customerName.isEmpty
                      ? 'NFC card order'
                      : order.customerName,
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  order.status.label,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            order.cardName.isEmpty ? 'My Card' : order.cardName,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.pin_drop_rounded,
                  color: AppTheme.textSoft(context), size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  order.deliveryAddress.isEmpty
                      ? 'Address details saved'
                      : order.deliveryAddress,
                  style: TextStyle(
                    color: AppTheme.textSoft(context),
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Order ID: ${order.id}',
            style: TextStyle(
              color: AppTheme.textSoft(context),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Placed on $createdLabel',
            style: TextStyle(
              color: AppTheme.textSoft(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.panel(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: disabled
                    ? AppTheme.outline(context)
                    : AppTheme.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                icon,
                color: disabled ? AppTheme.textSoft(context) : AppTheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: disabled
                          ? AppTheme.textSoft(context)
                          : AppTheme.textStrong(context),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppTheme.textSoft(context),
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textSoft(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountPanel extends StatelessWidget {
  const _AccountPanel({
    required this.email,
    required this.selectedTheme,
    required this.onThemeChanged,
  });

  final String email;
  final ThemeMode selectedTheme;
  final ValueChanged<ThemeMode> onThemeChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AccountRow(
            label: 'Signed in as',
            value: email.isEmpty ? 'No email available' : email,
          ),
          const SizedBox(height: 16),
          Text(
            'Theme',
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          SegmentedButton<ThemeMode>(
            multiSelectionEnabled: false,
            showSelectedIcon: false,
            segments: const [
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_rounded),
                label: Text('Light'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                icon: Icon(Icons.phone_android_rounded),
                label: Text('System'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_rounded),
                label: Text('Dark'),
              ),
            ],
            selected: <ThemeMode>{selectedTheme},
            onSelectionChanged: (selection) {
              onThemeChanged(selection.first);
            },
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
