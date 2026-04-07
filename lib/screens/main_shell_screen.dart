import 'dart:ui';

import 'package:flutter/material.dart';

import '../utils/app_theme.dart';
import 'card/link_nfc_card_screen.dart';
import 'contacts/contacts_screen.dart';
import 'home/home_screen.dart';
import 'profile/profile_screen.dart';
import 'scan/scan_hub_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _index = 0;

  void _onTabSelected(int index) {
    setState(() => _index = index);
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const ProfileScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showAppBar = _index == 0;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: showAppBar ? _buildAppBar() : null,
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          HomeScreen(onQuickNavigate: _onTabSelected),
          ScanHubScreen(
            key: const PageStorageKey<String>('scan_tab'),
            isActive: _index == 1,
            onExitRequested: () => _onTabSelected(0),
            onSaveComplete: () => _onTabSelected(2),
          ),
          const ContactsScreen(),
        ],
      ),
      bottomNavigationBar: _index == 1
          ? null
          : _GlassBottomBar(
              selectedIndex: _index,
              onTap: _onTabSelected,
            ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      toolbarHeight: 76,
      leading: IconButton(
        onPressed: _openProfile,
        icon: const Icon(Icons.menu_rounded),
        tooltip: 'Profile',
      ),
      centerTitle: true,
      title: Image.asset(
        'assets/images/tago-logo-no-caption.png',
        height: 34,
        fit: BoxFit.contain,
      ),
      actions: _index == 0
          ? [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const LinkNfcCardScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.nfc_rounded, size: 18),
                    label: const Text('NFC'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide(
                        color: AppTheme.outline(context),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
            ]
          : null,
    );
  }
}

class _GlassBottomBar extends StatelessWidget {
  const _GlassBottomBar({
    required this.selectedIndex,
    required this.onTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 80,
            decoration: BoxDecoration(
              color: dark
                  ? Colors.white.withOpacity(0.06)
                  : Colors.white.withOpacity(0.92),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: dark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.black.withOpacity(0.05),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: const [
                _NavItemData(icon: Icons.home_rounded, label: 'Home'),
                _NavItemData(
                    icon: Icons.qr_code_scanner_rounded, label: 'Scan'),
                _NavItemData(icon: Icons.people_alt_rounded, label: 'Contacts'),
              ].asMap().entries.map((entry) {
                return _NavItem(
                  data: entry.value,
                  isSelected: selectedIndex == entry.key,
                  onTap: () => onTap(entry.key),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.data,
    required this.isSelected,
    required this.onTap,
  });

  final _NavItemData data;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textColor =
        isSelected ? AppTheme.primary : AppTheme.textSoft(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.primary.withOpacity(0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Icon(data.icon, color: textColor),
            ),
            const SizedBox(height: 2),
            Text(
              data.label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              style: TextStyle(
                fontSize: 10.5,
                height: 1,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
