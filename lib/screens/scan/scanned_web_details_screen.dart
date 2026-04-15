import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/user_model.dart';
import '../../services/qr_service.dart';
import '../../utils/app_theme.dart';
import '../public/public_card_screen.dart';

class ScannedWebDetailsScreen extends StatefulWidget {
  const ScannedWebDetailsScreen({
    super.key,
    required this.rawValue,
  });

  final String rawValue;

  @override
  State<ScannedWebDetailsScreen> createState() =>
      _ScannedWebDetailsScreenState();
}

class _ScannedWebDetailsScreenState extends State<ScannedWebDetailsScreen> {
  final QrService _qrService = QrService();
  bool _isOpeningLink = false;

  late final String _trimmedValue = widget.rawValue.trim();
  late final Uri? _launchUri = _tryParseWebUri(_trimmedValue);
  late final String? _publicCardToken =
      _qrService.extractPublicCardTokenFromUrl(_trimmedValue);
  late final String? _publicCardId = switch (_publicCardToken) {
    final String token => _qrService.parseCardId(token),
    null => null,
  };
  late final String? _publicUserId = switch (_publicCardToken) {
    final String token => _qrService.parseUserId(token),
    null => null,
  };
  late final UserModel? _scannedUser = switch (_publicCardToken) {
    final String token => _qrService.parseUserFromToken(token),
    null => null,
  };

  Future<void> _copyLink() async {
    if (_trimmedValue.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: _trimmedValue));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Scanned link copied')),
    );
  }

  Future<void> _openLink() async {
    final uri = _launchUri;
    if (uri == null || _isOpeningLink) {
      return;
    }

    setState(() => _isOpeningLink = true);
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted || opened) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link')),
      );
    } finally {
      if (mounted) {
        setState(() => _isOpeningLink = false);
      }
    }
  }

  Future<void> _openCardPreview() async {
    final token = _publicCardToken;
    if (token == null) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicCardScreen(cardToken: token),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uri = _launchUri;
    final host = uri?.host.trim() ?? '';
    final path = uri?.path.trim() ?? '';
    final scannedUser = _scannedUser;
    final hasPublicCardLink = _publicCardToken != null &&
        (scannedUser != null ||
            (_publicCardId?.isNotEmpty == true) ||
            (_publicUserId?.isNotEmpty == true));

    return Scaffold(
      appBar: AppBar(title: const Text('Scanned Details')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          children: [
            _HeaderCard(
              title: hasPublicCardLink
                  ? 'Digital Card Scanned'
                  : scannedUser == null
                      ? 'Web Link Scanned'
                      : 'Digital Card Scanned',
              subtitle: hasPublicCardLink
                  ? 'This QR contains a digital card link. You can preview the card here or open it in the browser.'
                  : scannedUser == null
                      ? 'Review the scanned link before opening it in Chrome, Safari, or your default browser.'
                      : 'This QR contains a digital card link. You can preview the card here or open it in the browser.',
            ),
            const SizedBox(height: 16),
            if (scannedUser != null)
              _DetailsCard(
                title: 'Card Preview',
                children: [
                  _DetailRow(
                      label: 'Name', value: _fallbackValue(scannedUser.name)),
                  _DetailRow(
                    label: 'Role',
                    value: _fallbackValue(scannedUser.role),
                  ),
                  _DetailRow(
                    label: 'Company',
                    value: _fallbackValue(scannedUser.company),
                  ),
                  _DetailRow(
                    label: 'Email',
                    value: _fallbackValue(scannedUser.email),
                  ),
                  _DetailRow(
                    label: 'Phone',
                    value: _fallbackValue(scannedUser.phone),
                  ),
                  _DetailRow(
                    label: 'Website',
                    value: _fallbackValue(scannedUser.website),
                  ),
                ],
              )
            else if (hasPublicCardLink)
              const _DetailsCard(
                title: 'Card Preview',
                children: [
                  _DetailRow(
                    label: 'Status',
                    value: 'Preview available',
                  ),
                ],
              )
            else
              _DetailsCard(
                title: 'Link Info',
                children: [
                  _DetailRow(
                      label: 'Domain',
                      value: host.isEmpty ? 'Unavailable' : host),
                  _DetailRow(
                    label: 'Path',
                    value: path.isEmpty ? '/' : path,
                  ),
                  const _DetailRow(
                    label: 'Browser',
                    value: 'Chrome, Safari, or your device default browser',
                  ),
                ],
              ),
            const SizedBox(height: 16),
            _DetailsCard(
              title: 'Full Link',
              children: [
                SelectableText(
                  _trimmedValue,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (hasPublicCardLink) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _openCardPreview,
                  icon: const Icon(Icons.badge_outlined),
                  label: const Text('Preview Digital Card'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: uri == null || _isOpeningLink ? null : _openLink,
                icon: _isOpeningLink
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.open_in_browser_rounded),
                label: const Text('Open In Browser'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _copyLink,
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copy Link'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEAF5FF), Color(0xFFF7FBFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD7E7FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x120B1220),
            blurRadius: 20,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF111827),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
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

  final normalized =
      value.startsWith('www.') ? 'https://$value' : 'https://$value';
  final normalizedUri = Uri.tryParse(normalized);
  if (normalizedUri == null || normalizedUri.host.isEmpty) {
    return null;
  }
  return normalizedUri;
}

String _fallbackValue(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? 'Not provided' : trimmed;
}
