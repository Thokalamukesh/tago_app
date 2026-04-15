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
import '../auth/auth_gate.dart';
import '../card/my_card_screen.dart';
import '../orders/nfc_orders_screen.dart';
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
    if (_didRequestOrders) return;
    _didRequestOrders = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NfcOrderProvider>().loadOrders();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsProvider>();
    final auth = context.watch<AuthProvider>();
    final cardProvider = context.watch<CardProvider>();
    final contactProvider = context.watch<ContactProvider>();
    final nfcOrderProvider = context.watch<NfcOrderProvider>();

    final user = auth.currentUser;
    final card = cardProvider.myCard;
    final latestOrder = nfcOrderProvider.latestOrder;
    final avatar = localFileImageProvider(card?.profilePhotoPath);

    // Actions
    final authActions = context.read<AuthProvider>();
    final cardActions = context.read<CardProvider>();
    final contactActions = context.read<ContactProvider>();
    final orderActions = context.read<NfcOrderProvider>();

    final displayName = card?.name.trim().isNotEmpty == true
        ? card!.name.trim()
        : user?.name.trim().isNotEmpty == true
            ? user!.name.trim()
            : 'Your Profile';
    final email = user?.authEmail.trim() ?? '';
    final company = card?.company.trim() ?? '';
    final role = card?.role.trim() ?? '';

    final subtitle = _buildProfileSubtitle(
      email: email,
      company: company,
      role: role,
    );

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Account',
            style: TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: false,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.primary.withOpacity(0.08),
              AppTheme.background(context),
            ],
            stops: const [0.0, 0.4],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 100, 16, 40),
          children: [
            _AccountHeroCard(
              displayName: displayName,
              subtitle: subtitle,
              avatar: avatar,
              totalCards: cardProvider.myCards.length,
              totalContacts: contactProvider.contacts.length,
              totalOrders: nfcOrderProvider.orders.length,
              latestOrder: latestOrder,
              onEditTap: card == null
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => EditProfileScreen(initialCard: card),
                        ),
                      ),
            ),
            const SizedBox(height: 32),
            const _SectionHeader(title: 'Quick Access'),
            const SizedBox(height: 12),
            _ModernMenuGrid(
              children: [
                _GridMenuItem(
                  icon: Icons.edit_note_rounded,
                  title: 'Edit',
                  color: Colors.blue,
                  onTap: card == null
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) =>
                                    EditProfileScreen(initialCard: card)),
                          ),
                ),
                _GridMenuItem(
                  icon: Icons.qr_code_2_rounded,
                  title: 'My Card',
                  color: Colors.purple,
                  onTap: card == null
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const MyCardScreen()),
                          ),
                ),
                _GridMenuItem(
                  icon: Icons.shopping_cart_checkout_rounded,
                  title: 'Order NFC',
                  color: Colors.orange,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const NfcOrdersScreen()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const _SectionHeader(title: 'Order Tracker'),
            const SizedBox(height: 12),
            _OrdersPreviewCard(
              latestOrder: latestOrder,
              isLoading: nfcOrderProvider.isLoading,
              errorMessage: nfcOrderProvider.errorMessage,
              onOpenOrders: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => const NfcOrdersScreen()),
              ),
            ),
            const SizedBox(height: 32),
            const _SectionHeader(title: 'Management'),
            const SizedBox(height: 12),
            _MenuCard(
              children: [
                _MenuTile(
                  icon: Icons.badge_outlined,
                  title: 'Profile Details',
                  subtitle: 'Manage your public business identity',
                  onTap: card == null
                      ? null
                      : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) =>
                                    EditProfileScreen(initialCard: card)),
                          ),
                ),
                _MenuTile(
                  icon: Icons.history_rounded,
                  title: 'Order History',
                  subtitle: 'Track your shipping and receipts',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const NfcOrdersScreen()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            const _SectionHeader(title: 'Settings'),
            const SizedBox(height: 12),
            _PreferencesCard(
              email: email,
              selectedTheme: settings.themeMode,
              onThemeChanged: settings.setThemeMode,
            ),
            const SizedBox(height: 40),
            _LogoutButton(
              onLogout: () async {
                final messenger = ScaffoldMessenger.of(context);
                final navigator = Navigator.of(context, rootNavigator: true);

                await authActions.logout();
                cardActions.clear();
                contactActions.clear();
                orderActions.clear();
                if (!mounted) {
                  return;
                }

                final logoutError = authActions.errorMessage;
                if (logoutError != null && logoutError.trim().isNotEmpty) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(logoutError)),
                  );
                  return;
                }

                navigator.pushAndRemoveUntil(
                  MaterialPageRoute<void>(
                    builder: (_) => const AuthGate(),
                  ),
                  (route) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Logic-preserving Helper for Subtitle
String _buildProfileSubtitle(
    {required String email, required String company, required String role}) {
  final items = <String>[
    if (role.isNotEmpty) role,
    if (company.isNotEmpty) company,
    if (email.isNotEmpty) email,
  ];
  return items.isEmpty
      ? 'Tap edit to complete your profile'
      : items.join(' • ');
}

// UI Components
class _AccountHeroCard extends StatelessWidget {
  const _AccountHeroCard({
    required this.displayName,
    required this.subtitle,
    required this.avatar,
    required this.totalCards,
    required this.totalContacts,
    required this.totalOrders,
    required this.latestOrder,
    required this.onEditTap,
  });

  final String displayName;
  final String subtitle;
  final ImageProvider? avatar;
  final int totalCards;
  final int totalContacts;
  final int totalOrders;
  final NfcOrder? latestOrder;
  final VoidCallback? onEditTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: AppTheme.primary.withOpacity(0.2), width: 2),
              ),
              child: CircleAvatar(
                radius: 50,
                backgroundColor: AppTheme.panel(context),
                backgroundImage: avatar,
                child: avatar == null
                    ? Text(displayName.isEmpty ? '?' : displayName[0],
                        style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primary))
                    : null,
              ),
            ),
            GestureDetector(
              onTap: onEditTap,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                    color: AppTheme.primary, shape: BoxShape.circle),
                child: const Icon(Icons.camera_alt_rounded,
                    size: 18, color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(displayName,
            style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: AppTheme.textStrong(context))),
        const SizedBox(height: 4),
        Text(subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: AppTheme.textSoft(context),
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _StatItem(label: 'Cards', value: totalCards.toString()),
            _StatItem(label: 'Contacts', value: totalContacts.toString()),
            _StatItem(label: 'Orders', value: totalOrders.toString()),
          ],
        ),
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label, value;
  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppTheme.textStrong(context))),
        Text(label,
            style: TextStyle(
                fontSize: 13,
                color: AppTheme.textSoft(context),
                fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(title,
        style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: AppTheme.textSoft(context).withOpacity(0.7)));
  }
}

class _ModernMenuGrid extends StatelessWidget {
  final List<Widget> children;
  const _ModernMenuGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: children
          .map((child) => Expanded(
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: child)))
          .toList(),
    );
  }
}

class _GridMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback? onTap;

  const _GridMenuItem(
      {required this.icon,
      required this.title,
      required this.color,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.panel(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Column(
          children: [
            Icon(icon, color: onTap == null ? Colors.grey : color, size: 28),
            const SizedBox(height: 8),
            Text(title,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textStrong(context))),
          ],
        ),
      ),
    );
  }
}

class _OrdersPreviewCard extends StatelessWidget {
  const _OrdersPreviewCard({
    required this.latestOrder,
    required this.isLoading,
    required this.errorMessage,
    required this.onOpenOrders,
  });

  final NfcOrder? latestOrder;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(latestOrder?.status);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    shape: BoxShape.circle),
                child: Icon(_statusIcon(latestOrder?.status),
                    color: statusColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        latestOrder == null
                            ? 'No Active Orders'
                            : 'Order #${latestOrder!.id.toUpperCase().substring(0, 6)}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textStrong(context))),
                    Text(
                        latestOrder?.status.label ??
                            'Get your custom NFC card today',
                        style: TextStyle(
                            fontSize: 13, color: AppTheme.textSoft(context))),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: AppTheme.textSoft(context)),
            ],
          ),
          if (latestOrder != null) ...[
            const SizedBox(height: 20),
            _ProgressBar(status: latestOrder!.status),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onOpenOrders,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: Text(latestOrder == null ? 'Order Now' : 'View Details'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final NfcOrderStatus status;
  const _ProgressBar({required this.status});

  @override
  Widget build(BuildContext context) {
    int progress = status.index;
    int total = NfcOrderStatus.values.length - 1;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LinearProgressIndicator(
        value: progress / total,
        minHeight: 6,
        backgroundColor: AppTheme.outline(context),
        valueColor: AlwaysStoppedAnimation<Color>(_statusColor(status)),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final List<Widget> children;
  const _MenuCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(children: children),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;

  const _MenuTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
            color: AppTheme.background(context),
            borderRadius: BorderRadius.circular(10)),
        child: Icon(icon,
            color: isEnabled ? AppTheme.primary : Colors.grey, size: 20),
      ),
      title: Text(title,
          style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isEnabled ? AppTheme.textStrong(context) : Colors.grey)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }
}

class _PreferencesCard extends StatelessWidget {
  final String email;
  final ThemeMode selectedTheme;
  final ValueChanged<ThemeMode> onThemeChanged;

  const _PreferencesCard(
      {required this.email,
      required this.selectedTheme,
      required this.onThemeChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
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
              const Icon(Icons.alternate_email_rounded,
                  size: 18, color: AppTheme.primary),
              const SizedBox(width: 8),
              Text(email.isEmpty ? 'Guest User' : email,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 20),
          const Text('App Theme',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                color: AppTheme.background(context),
                borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                _ThemeBtn(
                    mode: ThemeMode.light,
                    current: selectedTheme,
                    icon: Icons.wb_sunny_rounded,
                    label: 'Light',
                    onSelect: onThemeChanged),
                _ThemeBtn(
                    mode: ThemeMode.dark,
                    current: selectedTheme,
                    icon: Icons.nightlight_round,
                    label: 'Dark',
                    onSelect: onThemeChanged),
                _ThemeBtn(
                    mode: ThemeMode.system,
                    current: selectedTheme,
                    icon: Icons.settings_suggest_rounded,
                    label: 'Auto',
                    onSelect: onThemeChanged),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeBtn extends StatelessWidget {
  final ThemeMode mode, current;
  final IconData icon;
  final String label;
  final ValueChanged<ThemeMode> onSelect;

  const _ThemeBtn(
      {required this.mode,
      required this.current,
      required this.icon,
      required this.label,
      required this.onSelect});

  @override
  Widget build(BuildContext context) {
    bool isSelected = mode == current;
    return Expanded(
      child: GestureDetector(
        onTap: () => onSelect(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.panel(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05), blurRadius: 4)
                  ]
                : null,
          ),
          child: Column(
            children: [
              Icon(icon,
                  size: 18,
                  color: isSelected
                      ? AppTheme.primary
                      : AppTheme.textSoft(context)),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? AppTheme.textStrong(context)
                          : AppTheme.textSoft(context))),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  final Future<void> Function() onLogout;
  const _LogoutButton({required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onLogout,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.red.withOpacity(0.2)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded, color: Colors.red, size: 20),
            SizedBox(width: 8),
            Text('Sign Out',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}

// Global Status Helpers (Logic Preserved)
Color _statusColor(NfcOrderStatus? status) {
  return switch (status) {
    NfcOrderStatus.pending => Colors.amber,
    NfcOrderStatus.processing => Colors.blue,
    NfcOrderStatus.paid => Colors.indigo,
    NfcOrderStatus.shipped => Colors.deepPurple,
    NfcOrderStatus.completed => Colors.green,
    NfcOrderStatus.cancelled => Colors.red,
    null => AppTheme.primary,
  };
}

IconData _statusIcon(NfcOrderStatus? status) {
  return switch (status) {
    NfcOrderStatus.pending => Icons.timer_outlined,
    NfcOrderStatus.processing => Icons.bolt_rounded,
    NfcOrderStatus.paid => Icons.check_circle_outline,
    NfcOrderStatus.shipped => Icons.local_shipping_rounded,
    NfcOrderStatus.completed => Icons.verified_rounded,
    NfcOrderStatus.cancelled => Icons.error_outline,
    null => Icons.shopping_bag_outlined,
  };
}
