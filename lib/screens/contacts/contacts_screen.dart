import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/contact_model.dart';
import '../../providers/contact_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';
import '../../widgets/contact_tile.dart';
import '../scan/scan_hub_screen.dart';
import 'contact_detail_screen.dart';

class ContactsScreen extends StatefulWidget {
  const ContactsScreen({super.key});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _shareContactsCsv(List<ContactModel> contacts) async {
    if (contacts.isEmpty) {
      return;
    }

    final rows = <List<String>>[
      <String>[
        'Name',
        'Company',
        'Role',
        'Phone',
        'Email',
        'Website',
        'LinkedIn',
        'Tags',
        'Priority',
        'Reminder',
        'Notes',
      ],
      for (final contact in contacts)
        <String>[
          contact.name,
          contact.company,
          contact.role,
          contact.phone,
          contact.email,
          contact.website,
          contact.linkedin,
          contact.tags.join('; '),
          contact.leadScore.label,
          contact.reminderAt?.toIso8601String() ?? '',
          contact.note,
        ],
    ];

    final csv = rows.map((row) => row.map(_escapeCsvCell).join(',')).join('\n');
    await Share.share(csv, subject: 'Contacts export');
  }

  String _escapeCsvCell(String value) {
    final normalized = value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final escaped = normalized.replaceAll('"', '""');
    if (escaped.contains(',') ||
        escaped.contains('"') ||
        escaped.contains('\n')) {
      return '"$escaped"';
    }
    return escaped;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ContactProvider>();
    final contacts = provider.filteredContacts;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: Stack(
        children: [
          Positioned(
            top: -100,
            left: -100,
            child: _buildGlow(280, AppTheme.glowSecondary(context)),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Contacts',
                          style: TextStyle(
                            color: AppTheme.textStrong(context),
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Export CSV',
                        onPressed: provider.contacts.isEmpty
                            ? null
                            : () => _shareContactsCsv(provider.contacts),
                        icon: const Icon(Icons.ios_share_rounded),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: TextField(
                    controller: _searchController,
                    onChanged: provider.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Search contacts',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                provider.setSearchQuery('');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: provider.isLoading
                      ? const Center(
                          child: AiSparkLoading(label: 'Loading contacts'),
                        )
                      : contacts.isEmpty
                          ? _buildEmptyState()
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 120),
                              itemCount: contacts.length,
                              itemBuilder: (context, index) {
                                final contact = contacts[index];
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
                            ),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () async {
          final navigator = Navigator.of(context);
          final contactId = await navigator.push<String>(
            MaterialPageRoute<String>(builder: (_) => const ScanHubScreen()),
          );
          if (!mounted || contactId == null || contactId.trim().isEmpty) {
            return;
          }
          await navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => ContactDetailScreen(contactId: contactId),
            ),
          );
        },
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.person_add_alt_rounded),
        label: const Text('Add Contact'),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.panel(context),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Text(
          'No contacts match the current filters. Try clearing tags or scanning a new card.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.textSoft(context), height: 1.5),
        ),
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
                color: color, blurRadius: size, spreadRadius: size * 0.35),
          ],
        ),
      ),
    );
  }
}
