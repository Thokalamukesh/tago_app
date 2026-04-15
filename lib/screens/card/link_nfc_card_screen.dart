import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/card_provider.dart';
import '../../providers/contact_provider.dart';
import '../../services/nfc_service.dart';
import '../../services/qr_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/local_file_image.dart';
import '../../utils/public_card_templates.dart';
import '../../widgets/ai_spark_loading.dart';
import '../../widgets/app_text_field.dart';
import '../contacts/contact_detail_screen.dart';

enum _NfcFlowMode {
  write,
  receive,
}

enum _NfcWriteSource {
  savedCard,
  customCard,
}

class LinkNfcCardScreen extends StatefulWidget {
  const LinkNfcCardScreen({super.key});

  @override
  State<LinkNfcCardScreen> createState() => _LinkNfcCardScreenState();
}

class _LinkNfcCardScreenState extends State<LinkNfcCardScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _roleController = TextEditingController();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _phoneAltController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _websiteController = TextEditingController();
  final TextEditingController _linkedinController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  bool _isScanning = false;
  _NfcFlowMode _flowMode = _NfcFlowMode.write;
  _NfcWriteSource _writeSource = _NfcWriteSource.savedCard;
  String _statusText =
      'Write your card to an NFC tag or receive a shared card with one tap.';

  @override
  void initState() {
    super.initState();
    for (final controller in <TextEditingController>[
      _nameController,
      _roleController,
      _companyController,
      _phoneController,
      _phoneAltController,
      _emailController,
      _websiteController,
      _linkedinController,
      _descriptionController,
    ]) {
      controller.addListener(_refreshCustomPreview);
    }
  }

  void _refreshCustomPreview() {
    if (!mounted || _writeSource != _NfcWriteSource.customCard) {
      return;
    }
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final card = context.read<CardProvider>().myCard;
    if (card == null) {
      _writeSource = _NfcWriteSource.customCard;
      return;
    }
    if (_nameController.text.trim().isNotEmpty ||
        _emailController.text.trim().isNotEmpty) {
      return;
    }
    _seedCustomFields(card);
  }

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _nameController,
      _roleController,
      _companyController,
      _phoneController,
      _phoneAltController,
      _emailController,
      _websiteController,
      _linkedinController,
      _descriptionController,
    ]) {
      controller.removeListener(_refreshCustomPreview);
    }
    _nameController.dispose();
    _roleController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _phoneAltController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    _linkedinController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _seedCustomFields(UserModel card) {
    _nameController.text = card.name.trim();
    _roleController.text = card.role.trim();
    _companyController.text = card.company.trim();
    _phoneController.text = card.phone.trim();
    _phoneAltController.text = card.phoneAlt.trim();
    _emailController.text = card.email.trim();
    _websiteController.text = card.website.trim();
    _linkedinController.text = card.linkedin.trim();
    _descriptionController.text = card.description.trim();
  }

  UserModel? _resolvedWriteCard(UserModel? savedCard) {
    if (_writeSource == _NfcWriteSource.savedCard) {
      return savedCard;
    }

    final authUser = context.read<AuthProvider>().currentUser;
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final phoneAlt = _phoneAltController.text.trim();
    final website = _websiteController.text.trim();
    final linkedin = _linkedinController.text.trim();
    final company = _companyController.text.trim();
    final role = _roleController.text.trim();
    final description = _descriptionController.text.trim();

    final hasEnoughData = name.isNotEmpty ||
        phone.isNotEmpty ||
        phoneAlt.isNotEmpty ||
        email.isNotEmpty ||
        website.isNotEmpty ||
        linkedin.isNotEmpty;
    if (!hasEnoughData) {
      return null;
    }

    final now = DateTime.now().microsecondsSinceEpoch;
    return UserModel(
      id: authUser?.id ?? 'nfc_custom_$now',
      authEmail: authUser?.authEmail ?? email,
      name: name.isEmpty ? 'My NFC Card' : name,
      company: company,
      role: role,
      phone: phone,
      phoneAlt: phoneAlt,
      email: email,
      website: website,
      linkedin: linkedin,
      description: description,
      selectedTemplate:
          savedCard?.selectedTemplate ?? defaultPublicCardTemplateId,
      profilePhotoPath: savedCard?.profilePhotoPath,
      appLinks: savedCard?.appLinks ?? const <String, String>{},
      leadCaptureEnabled: false,
    );
  }

  Future<void> _startNfcScan() async {
    final savedCard = context.read<CardProvider>().myCard;
    final cardToWrite = _resolvedWriteCard(savedCard);
    if (cardToWrite == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _writeSource == _NfcWriteSource.savedCard
                ? 'Create your digital card first.'
                : 'Add at least a name, mobile, email, website, or LinkedIn to set up this blank NFC card.',
          ),
        ),
      );
      return;
    }

    final payload =
        context.read<QrService>().createPayloadFromUser(cardToWrite);
    setState(() {
      _isScanning = true;
      _statusText = 'Listening for an NFC tag...';
    });

    try {
      await context.read<NfcService>().sharePayloadToTag(
            payload: payload,
            onStatus: (message) {
              if (mounted) {
                setState(() => _statusText = message);
              }
            },
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digital card written to the NFC tag.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<void> _receiveNfcCard() async {
    setState(() {
      _isScanning = true;
      _flowMode = _NfcFlowMode.receive;
      _statusText = 'Hold the other NFC card or tag near your phone.';
    });

    try {
      final payload = await context.read<NfcService>().readPayloadFromTag();
      if (!mounted) {
        return;
      }

      final contact =
          await context.read<ContactProvider>().addFromQrPayload(payload);
      if (!mounted) {
        return;
      }

      if (contact == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('This NFC tag does not contain a card.')),
        );
        return;
      }

      setState(() {
        _statusText = 'Card received from ${contact.name}.';
      });

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ContactDetailScreen(contactId: contact.id),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardProvider = context.watch<CardProvider>();
    final card = cardProvider.myCard;
    final showOfflineSetupHint =
        _isRecoverableSyncIssue(cardProvider.errorMessage);
    final previewCard = _writeSource == _NfcWriteSource.customCard
        ? _resolvedWriteCard(card)
        : card;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(title: const Text('NFC Cards')),
      body: Stack(
        children: [
          Positioned(
            top: -120,
            left: -120,
            child: _buildGlow(300, AppTheme.glowPrimary(context)),
          ),
          Positioned(
            bottom: -160,
            right: -130,
            child: _buildGlow(280, AppTheme.glowSecondary(context)),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tap to share or receive',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textStrong(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Write your digital card to an NFC tag, set up a blank NFC card, or tap another NFC card to import the contact instantly.',
                    style: TextStyle(
                      color: AppTheme.textSoft(context),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (showOfflineSetupHint) ...[
                    _OfflineSetupHint(
                      usingCustomMode:
                          _writeSource == _NfcWriteSource.customCard,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _StatusCard(
                    isScanning: _isScanning,
                    mode: _flowMode,
                    statusText: _statusText,
                  ),
                  const SizedBox(height: 18),
                  _WriteSourceSelector(
                    selected: _writeSource,
                    hasSavedCard: card != null,
                    onChanged: (source) {
                      setState(() => _writeSource = source);
                      if (source == _NfcWriteSource.customCard &&
                          card != null) {
                        _seedCustomFields(card);
                      }
                    },
                  ),
                  const SizedBox(height: 18),
                  if (_writeSource == _NfcWriteSource.customCard) ...[
                    _CustomNfcForm(
                      nameController: _nameController,
                      roleController: _roleController,
                      companyController: _companyController,
                      phoneController: _phoneController,
                      phoneAltController: _phoneAltController,
                      emailController: _emailController,
                      websiteController: _websiteController,
                      linkedinController: _linkedinController,
                      descriptionController: _descriptionController,
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (previewCard != null) _MiniCardPreview(user: previewCard),
                  if (previewCard != null) const SizedBox(height: 18),
                  _StepsCard(
                    isScanning: _isScanning,
                    mode: _flowMode,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isScanning
                              ? null
                              : () {
                                  setState(() {
                                    _flowMode = _NfcFlowMode.write;
                                  });
                                  _startNfcScan();
                                },
                          icon: const Icon(Icons.nfc_rounded),
                          label: Text(
                            _isScanning && _flowMode == _NfcFlowMode.write
                                ? 'Writing...'
                                : 'Write Card',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isScanning ? null : _receiveNfcCard,
                          icon: const Icon(Icons.contactless_rounded),
                          label: Text(
                            _isScanning && _flowMode == _NfcFlowMode.receive
                                ? 'Receiving...'
                                : 'Receive Card',
                          ),
                        ),
                      ),
                    ],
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

bool _isRecoverableSyncIssue(String? message) {
  if (message == null || message.trim().isEmpty) {
    return false;
  }
  final text = message.toLowerCase();
  return text.contains('unable to resolve host') ||
      text.contains('unknownhostexception') ||
      text.contains('network') ||
      text.contains('offline') ||
      text.contains('unavailable');
}

class _OfflineSetupHint extends StatelessWidget {
  const _OfflineSetupHint({
    required this.usingCustomMode,
  });

  final bool usingCustomMode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primary.withOpacity(0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.wifi_off_rounded,
              color: AppTheme.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cloud sync is offline',
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  usingCustomMode
                      ? 'You can still set up this NFC card inside the app using the custom details below.'
                      : 'You can still set up this NFC card inside the app. Switch to Custom Card if your saved card is not loading.',
                  style: TextStyle(
                    color: AppTheme.textSoft(context),
                    height: 1.4,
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

class _WriteSourceSelector extends StatelessWidget {
  const _WriteSourceSelector({
    required this.selected,
    required this.hasSavedCard,
    required this.onChanged,
  });

  final _NfcWriteSource selected;
  final bool hasSavedCard;
  final ValueChanged<_NfcWriteSource> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _WriteSourceChip(
              label: 'Saved Card',
              isSelected: selected == _NfcWriteSource.savedCard,
              isEnabled: hasSavedCard,
              onTap: () => onChanged(_NfcWriteSource.savedCard),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _WriteSourceChip(
              label: 'Custom Card',
              isSelected: selected == _NfcWriteSource.customCard,
              isEnabled: true,
              onTap: () => onChanged(_NfcWriteSource.customCard),
            ),
          ),
        ],
      ),
    );
  }
}

class _WriteSourceChip extends StatelessWidget {
  const _WriteSourceChip({
    required this.label,
    required this.isSelected,
    required this.isEnabled,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isEnabled ? onTap : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primary.withOpacity(0.12)
              : AppTheme.elevatedSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppTheme.primary.withOpacity(0.28)
                : AppTheme.outline(context),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isEnabled
                ? isSelected
                    ? AppTheme.primary
                    : AppTheme.textStrong(context)
                : AppTheme.textSoft(context),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _CustomNfcForm extends StatelessWidget {
  const _CustomNfcForm({
    required this.nameController,
    required this.roleController,
    required this.companyController,
    required this.phoneController,
    required this.phoneAltController,
    required this.emailController,
    required this.websiteController,
    required this.linkedinController,
    required this.descriptionController,
  });

  final TextEditingController nameController;
  final TextEditingController roleController;
  final TextEditingController companyController;
  final TextEditingController phoneController;
  final TextEditingController phoneAltController;
  final TextEditingController emailController;
  final TextEditingController websiteController;
  final TextEditingController linkedinController;
  final TextEditingController descriptionController;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Custom blank card setup',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textStrong(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Type the name, mobile number, website, email, and any other details you want to write into this NFC card.',
            style: TextStyle(
              color: AppTheme.textSoft(context),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Name',
            controller: nameController,
            hint: 'John Doe',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Role',
            controller: roleController,
            hint: 'Founder',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Company',
            controller: companyController,
            hint: 'Tago Labs',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Mobile Number',
            controller: phoneController,
            keyboardType: TextInputType.phone,
            hint: '+91...',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Alternate Mobile',
            controller: phoneAltController,
            keyboardType: TextInputType.phone,
            hint: 'Optional',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Email',
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            hint: 'name@example.com',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Website',
            controller: websiteController,
            keyboardType: TextInputType.url,
            hint: 'https://your-site.com',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'LinkedIn',
            controller: linkedinController,
            keyboardType: TextInputType.url,
            hint: 'https://linkedin.com/in/yourname',
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Description',
            controller: descriptionController,
            maxLines: 3,
            hint: 'Short intro for the shared card',
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.isScanning,
    required this.mode,
    required this.statusText,
  });

  final bool isScanning;
  final _NfcFlowMode mode;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.primary.withOpacity(0.1),
              border: Border.all(
                color: AppTheme.primary.withOpacity(0.2),
                width: 2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (isScanning)
                  const SizedBox(
                    width: 108,
                    height: 108,
                    child: Center(
                      child: AiSparkLoading(
                        color: AppTheme.primary,
                        size: 30,
                      ),
                    ),
                  ),
                const Icon(
                  Icons.nfc_rounded,
                  size: 60,
                  color: AppTheme.primary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isScanning
                ? mode == _NfcFlowMode.write
                    ? 'Ready to write'
                    : 'Ready to receive'
                : 'NFC setup',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.textStrong(context),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            statusText,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCardPreview extends StatelessWidget {
  const _MiniCardPreview({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final avatarImage = localFileImageProvider(user.profilePhotoPath);

    return Container(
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
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white.withOpacity(0.18),
            backgroundImage: avatarImage,
            child: avatarImage == null
                ? Text(
                    user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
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
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [user.role, user.company]
                      .where((item) => item.trim().isNotEmpty)
                      .join(' • '),
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({
    required this.isScanning,
    required this.mode,
  });

  final bool isScanning;
  final _NfcFlowMode mode;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How it works',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.textStrong(context),
            ),
          ),
          const SizedBox(height: 14),
          _StepRow(
            index: '1',
            text: mode == _NfcFlowMode.write
                ? 'Tap Write Card to begin. Blank NFC cards are supported too.'
                : 'Tap Receive Card to listen for another digital card.',
            isActive: true,
          ),
          const SizedBox(height: 12),
          _StepRow(
            index: '2',
            text: mode == _NfcFlowMode.write
                ? 'Hold the NFC tag near the top of your phone for a second.'
                : 'Hold the other NFC card or tag near your phone for a second.',
            isActive: isScanning,
          ),
          const SizedBox(height: 12),
          _StepRow(
            index: '3',
            text: mode == _NfcFlowMode.write
                ? 'When the success message appears, the tag is ready to share.'
                : 'When the card is detected, we import it straight into your contacts.',
            isActive: !isScanning,
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.text,
    required this.isActive,
  });

  final String index;
  final String text;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive
                ? AppTheme.primary.withOpacity(0.14)
                : AppTheme.elevatedSurface(context),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            index,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: isActive ? AppTheme.primary : AppTheme.textSoft(context),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: AppTheme.textSoft(context),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
