import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/card_provider.dart';
import '../../utils/app_theme.dart';
import '../../utils/app_validators.dart';
import '../../utils/local_file_image.dart';
import '../../utils/phone_utils.dart';
import '../../utils/public_card_templates.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.initialCard,
    this.requireCompleteSetup = false,
  });

  final UserModel initialCard;
  final bool requireCompleteSetup;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const List<_ContentItemDefinition> _contentItems =
      <_ContentItemDefinition>[
    _ContentItemDefinition(
      key: 'text',
      label: 'Text',
      section: 'Contact Info',
      icon: Icons.chat_bubble_rounded,
      iconBackground: Color(0xFF2CD569),
    ),
    _ContentItemDefinition(
      key: 'email',
      label: 'Email',
      section: 'Contact Info',
      icon: Icons.email_rounded,
      iconBackground: Color(0xFF3D4DFF),
    ),
    _ContentItemDefinition(
      key: 'contact_card',
      label: 'Contact Card',
      section: 'Contact Info',
      icon: Icons.badge_rounded,
      iconBackground: Color(0xFF3D4DFF),
    ),
    _ContentItemDefinition(
      key: 'call',
      label: 'Call',
      section: 'Contact Info',
      icon: Icons.call_rounded,
      iconBackground: Color(0xFF3D4DFF),
    ),
    _ContentItemDefinition(
      key: 'facetime',
      label: 'FaceTime',
      section: 'Contact Info',
      icon: Icons.videocam_rounded,
      iconBackground: Color(0xFF4AD35F),
    ),
    _ContentItemDefinition(
      key: 'address',
      label: 'Address',
      section: 'Contact Info',
      icon: Icons.location_on_rounded,
      iconBackground: Color(0xFF5A8CF5),
    ),
    _ContentItemDefinition(
      key: 'custom_link',
      label: 'Custom link',
      section: 'More',
      icon: Icons.link_rounded,
      iconBackground: Color(0xFF3D4DFF),
    ),
    _ContentItemDefinition(
      key: 'linktree',
      label: 'Linktree',
      section: 'More',
      icon: Icons.park_rounded,
      iconBackground: Color(0xFF2CCB87),
    ),
    _ContentItemDefinition(
      key: 'discord',
      label: 'Discord',
      section: 'More',
      icon: Icons.sports_esports_rounded,
      iconBackground: Color(0xFF5865F2),
    ),
    _ContentItemDefinition(
      key: 'onlyfans',
      label: 'OnlyFans',
      section: 'More',
      icon: Icons.lock_outline_rounded,
      iconBackground: Color(0xFF00AEEF),
    ),
    _ContentItemDefinition(
      key: 'opensea',
      label: 'OpenSea',
      section: 'More',
      icon: Icons.sailing_rounded,
      iconBackground: Color(0xFF2081E2),
    ),
  ];

  final _formKey = GlobalKey<FormState>();
  final _pageNameController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _titleController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneAltController = TextEditingController();
  final _emailController = TextEditingController();
  final _websiteController = TextEditingController();
  final _linkedinController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String? _photoPath;
  String _selectedTemplateId = defaultPublicCardTemplateId;
  Set<String> _selectedContentKeys = <String>{};
  bool _leadCaptureEnabled = false;
  bool _isSaving = false;

  bool get _isExistingCard => context
      .read<CardProvider>()
      .myCards
      .any((card) => card.id == widget.initialCard.id);

  bool get _canDeleteCard {
    final ownerId = context.read<CardProvider>().ownerUserId;
    return _isExistingCard &&
        ownerId != null &&
        widget.initialCard.id != ownerId;
  }

  @override
  void initState() {
    super.initState();
    final card = widget.initialCard;

    _pageNameController.text =
        card.company.trim().isEmpty ? 'Work' : card.company.trim();
    _firstNameController.text = card.name.trim();
    _titleController.text = card.role;
    final phoneEntries = resolvePhoneEntries(
      primary: card.phone,
      secondary: card.phoneAlt,
    );
    _phoneController.text = phoneEntries.isEmpty ? '' : phoneEntries.first;
    _phoneAltController.text =
        phoneEntries.length > 1 ? phoneEntries[1] : card.phoneAlt;
    _emailController.text = card.email;
    _websiteController.text = card.website;
    _linkedinController.text = card.linkedin;
    _descriptionController.text = card.description;
    _photoPath = card.profilePhotoPath;
    _selectedTemplateId = card.selectedTemplate;
    _leadCaptureEnabled = card.leadCaptureEnabled;
    _selectedContentKeys = _deriveDefaultSelection(card);
  }

  @override
  void dispose() {
    _pageNameController.dispose();
    _firstNameController.dispose();
    _titleController.dispose();
    _phoneController.dispose();
    _phoneAltController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    _linkedinController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _composeName() {
    return _firstNameController.text.trim();
  }

  String _normalizeUrlValue(String rawValue) {
    final value = rawValue.trim();
    if (value.isEmpty) {
      return '';
    }
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return 'https://$value';
  }

  void _normalizeUrlControllersBeforeSave() {
    _websiteController.text = _normalizeUrlValue(_websiteController.text);
    _linkedinController.text = _normalizeUrlValue(_linkedinController.text);
  }

  Set<String> _deriveDefaultSelection(UserModel card) {
    if (card.appLinks.isNotEmpty) {
      return card.appLinks.keys.toSet();
    }

    final selection = <String>{};
    if (card.description.trim().isNotEmpty) {
      selection.add('text');
    }
    if (card.email.trim().isNotEmpty) {
      selection.add('email');
    }
    if (card.phone.trim().isNotEmpty) {
      selection.add('call');
    }
    if (card.phoneAlt.trim().isNotEmpty) {
      selection.add('text');
    }
    if (card.name.trim().isNotEmpty || card.phone.trim().isNotEmpty) {
      selection.add('contact_card');
    }
    if (card.website.trim().isNotEmpty || card.linkedin.trim().isNotEmpty) {
      selection.add('custom_link');
    }
    return selection;
  }

  Future<void> _pickProfileImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (file == null) {
      return;
    }
    setState(() => _photoPath = file.path);
  }

  Future<void> _openAddContentSheet() async {
    final initialSelection = Set<String>.from(_selectedContentKeys);
    final updated = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final draftSelection = Set<String>.from(initialSelection);
        return StatefulBuilder(
          builder: (context, setModalState) {
            final mediaQuery = MediaQuery.of(context);
            final grouped = <String, List<_ContentItemDefinition>>{
              for (final section in <String>{'Contact Info', 'More'})
                section: _contentItems
                    .where((item) => item.section == section)
                    .toList(),
            };

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
                child: Container(
                  height: mediaQuery.size.height * 0.88,
                  decoration: BoxDecoration(
                    color: AppTheme.background(context),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(30)),
                  ),
                  child: Column(
                    children: <Widget>[
                      const SizedBox(height: 10),
                      Container(
                        width: 56,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppTheme.outline(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: AppTheme.panel(context),
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 32,
                                  color: AppTheme.textStrong(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Add Content',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textStrong(context),
                                ),
                              ),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.of(context).pop(draftSelection),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                              ),
                              child: const Text(
                                'Done',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              _buildContentSection(
                                title: 'Contact Info',
                                items: grouped['Contact Info']!,
                                selectedKeys: draftSelection,
                                onTapItem: (item) async {
                                  final wasSelected =
                                      draftSelection.contains(item.key);
                                  setModalState(() {
                                    if (wasSelected) {
                                      draftSelection.remove(item.key);
                                    } else {
                                      draftSelection.add(item.key);
                                    }
                                  });
                                  if (!wasSelected) {
                                    await _openPlatformAppFor(item);
                                  }
                                },
                              ),
                              const SizedBox(height: 18),
                              _buildContentSection(
                                title: 'More',
                                items: grouped['More']!,
                                selectedKeys: draftSelection,
                                onTapItem: (item) async {
                                  final wasSelected =
                                      draftSelection.contains(item.key);
                                  setModalState(() {
                                    if (wasSelected) {
                                      draftSelection.remove(item.key);
                                    } else {
                                      draftSelection.add(item.key);
                                    }
                                  });
                                  if (!wasSelected) {
                                    await _openPlatformAppFor(item);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (!mounted || updated == null) {
      return;
    }
    setState(() => _selectedContentKeys = updated);
  }

  Future<void> _openPlatformAppFor(_ContentItemDefinition item) async {
    if (item.key == 'contact_card') {
      _showMessage('Contact Card block added.');
      return;
    }

    final candidates = _candidateUris(item.key);
    for (final uri in candidates) {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }
    _showMessage('${item.label} app is not available on this device.');
  }

  List<Uri> _candidateUris(String key) {
    switch (key) {
      case 'text':
        return <Uri>[Uri.parse('sms:')];
      case 'email':
        return <Uri>[Uri.parse('mailto:')];
      case 'call':
        return <Uri>[Uri.parse('tel:')];
      case 'facetime':
        return <Uri>[Uri.parse('facetime://')];
      case 'address':
        return <Uri>[
          Uri.parse('geo:0,0?q=business'),
          Uri.parse('https://maps.google.com/?q=business'),
        ];
      case 'custom_link':
        return <Uri>[Uri.parse('https://example.com')];
      case 'linktree':
        return <Uri>[Uri.parse('https://linktr.ee')];
      case 'discord':
        return <Uri>[
          Uri.parse('discord://'),
          Uri.parse('https://discord.com'),
        ];
      case 'onlyfans':
        return <Uri>[Uri.parse('https://onlyfans.com')];
      case 'opensea':
        return <Uri>[Uri.parse('https://opensea.io')];
      default:
        return const <Uri>[];
    }
  }

  Widget _buildContentSection({
    required String title,
    required List<_ContentItemDefinition> items,
    required Set<String> selectedKeys,
    required Future<void> Function(_ContentItemDefinition item) onTapItem,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontSize: 30 / 1.65,
            fontWeight: FontWeight.w500,
            color: AppTheme.textStrong(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.panel(context),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.outline(context)),
          ),
          child: Column(
            children: <Widget>[
              for (var i = 0; i < items.length; i++) ...<Widget>[
                _buildContentItemRow(
                  item: items[i],
                  selected: selectedKeys.contains(items[i].key),
                  onTap: () => onTapItem(items[i]),
                ),
                if (i != items.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: AppTheme.outline(context),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContentItemRow({
    required _ContentItemDefinition item,
    required bool selected,
    required Future<void> Function() onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: item.iconBackground,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(item.icon, color: Colors.white, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item.label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textStrong(context),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: () async => onTap(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: Text(
                selected ? 'Added' : 'Add',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_isSaving) {
      return;
    }

    final shouldPromptNfcUpsell = !_isExistingCard;

    _normalizeUrlControllersBeforeSave();
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (widget.requireCompleteSetup &&
        _phoneController.text.trim().isEmpty &&
        _emailController.text.trim().isEmpty &&
        _websiteController.text.trim().isEmpty &&
        _linkedinController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one contact detail to continue.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = widget.initialCard.copyWith(
        name: _composeName(),
        company: _pageNameController.text.trim(),
        role: _titleController.text.trim(),
        phone: _phoneController.text.trim(),
        phoneAlt: _phoneAltController.text.trim(),
        email: _emailController.text.trim(),
        website: _websiteController.text.trim(),
        linkedin: _linkedinController.text.trim(),
        description: _descriptionController.text.trim(),
        selectedTemplate: _selectedTemplateId,
        profilePhotoPath: _photoPath,
        leadCaptureEnabled: _leadCaptureEnabled,
        appLinks: <String, String>{
          for (final key in _selectedContentKeys) key: 'enabled',
        },
      );

      final cardProvider = context.read<CardProvider>();
      final authProvider = context.read<AuthProvider>();

      await cardProvider.updateMyCard(updated);
      final cardError = cardProvider.errorMessage;
      if (cardError != null && cardError.trim().isNotEmpty) {
        throw Exception(cardError);
      }

      final authUser = authProvider.currentUser;
      if (authUser != null && authUser.id == updated.id) {
        await authProvider.updateCurrentUser(updated);
        final authError = authProvider.errorMessage;
        if (authError != null && authError.trim().isNotEmpty) {
          throw Exception(authError);
        }
      }

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated')),
      );
      if (!widget.requireCompleteSetup) {
        Navigator.of(context).pop(shouldPromptNfcUpsell);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      final message = error.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update profile: $message')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _deleteCard() async {
    if (_isSaving) {
      return;
    }

    final shouldDelete = await showDialog<bool>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text('Delete card?'),
              content: Text(
                widget.initialCard.name.trim().isEmpty
                    ? 'This digital card will be removed.'
                    : 'Delete ${widget.initialCard.name.trim()} from your digital cards?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Delete'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!shouldDelete || !mounted) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final cardProvider = context.read<CardProvider>();
      await cardProvider.deleteCard(widget.initialCard.id);
      final cardError = cardProvider.errorMessage;
      if (cardError != null && cardError.trim().isNotEmpty) {
        throw Exception(cardError);
      }

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digital card deleted')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) {
        return;
      }
      final message = error.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete card: $message')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.requireCompleteSetup,
      child: Scaffold(
        backgroundColor: AppTheme.background(context),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            SizedBox(
                              width: 54,
                              height: 54,
                              child: widget.requireCompleteSetup
                                  ? const SizedBox.shrink()
                                  : Container(
                                      decoration: BoxDecoration(
                                        color: AppTheme.panel(context),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: AppTheme.outline(context),
                                        ),
                                      ),
                                      child: IconButton(
                                        onPressed: () =>
                                            Navigator.of(context).maybePop(),
                                        icon: Icon(
                                          Icons.arrow_back_rounded,
                                          size: 34,
                                          color: AppTheme.textStrong(context),
                                        ),
                                      ),
                                    ),
                            ),
                            Expanded(
                              child: Text(
                                widget.requireCompleteSetup
                                    ? 'Setup Business Card'
                                    : 'Edit Page',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textStrong(context),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 54,
                              height: 54,
                              child: _canDeleteCard &&
                                      !widget.requireCompleteSetup
                                  ? IconButton(
                                      onPressed: _isSaving ? null : _deleteCard,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Color(0xFFDC2626),
                                        size: 28,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                        if (widget.requireCompleteSetup) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Complete your card to continue.',
                            style: TextStyle(
                              color: AppTheme.textSoft(context),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        _buildField(
                          label: 'Page Name',
                          controller: _pageNameController,
                          required: widget.requireCompleteSetup,
                          validator: widget.requireCompleteSetup
                              ? (value) => AppValidators.requiredField(
                                    value,
                                    fieldName: 'Page Name',
                                  )
                              : null,
                        ),
                        const SizedBox(height: 16),
                        _buildHeroCard(),
                        const SizedBox(height: 18),
                        _buildField(
                          label: 'Name',
                          controller: _firstNameController,
                          required: true,
                          validator: (value) => AppValidators.requiredField(
                            value,
                            fieldName: 'Name',
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'Title',
                          controller: _titleController,
                          required: widget.requireCompleteSetup,
                          validator: widget.requireCompleteSetup
                              ? (value) => AppValidators.requiredField(
                                    value,
                                    fieldName: 'Title',
                                  )
                              : null,
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'Phone',
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'Phone (Alt)',
                          controller: _phoneAltController,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'Email',
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) =>
                              AppValidators.optionalEmail(value),
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'Website',
                          controller: _websiteController,
                          keyboardType: TextInputType.url,
                          validator: (value) =>
                              AppValidators.optionalUrl(value),
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'LinkedIn',
                          controller: _linkedinController,
                          keyboardType: TextInputType.url,
                          validator: (value) =>
                              AppValidators.optionalUrl(value),
                        ),
                        const SizedBox(height: 12),
                        _buildField(
                          label: 'Description',
                          controller: _descriptionController,
                          maxLines: 4,
                        ),
                        const SizedBox(height: 16),
                        _buildTemplateSelector(),
                        const SizedBox(height: 24),
                        // Lead Capture Toggle
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.panel(context),
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: AppTheme.outline(context)),
                          ),
                          child: SwitchListTile(
                            value: _leadCaptureEnabled,
                            onChanged: (value) =>
                                setState(() => _leadCaptureEnabled = value),
                            title: const Text('Lead Capture Mode',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 16)),
                            subtitle: const Text(
                                'Show a form to capture visitor info',
                                style: TextStyle(fontSize: 12)),
                            activeColor: AppTheme.primary,
                          ),
                        ),
                        const SizedBox(height: 24),
                        _buildAddContentLauncher(),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        colors: <Color>[AppTheme.primary, AppTheme.secondary],
                      ),
                    ),
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        disabledBackgroundColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        _isSaving
                            ? 'Saving...'
                            : widget.requireCompleteSetup
                                ? 'Save and Continue'
                                : 'Done',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return SizedBox(
      height: 260,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: double.infinity,
            height: 210,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  AppTheme.panel(context),
                  AppTheme.elevatedSurface(context),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.outline(context)),
            ),
            child: Stack(
              children: <Widget>[
                Positioned(
                  left: 22,
                  top: 14,
                  child: Text(
                    'TAGO',
                    style: TextStyle(
                      fontSize: 86,
                      height: 0.92,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary.withOpacity(0.08),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  top: 14,
                  child: FilledButton.icon(
                    onPressed: _pickProfileImage,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.image_rounded, size: 18),
                    label: const Text(
                      'Edit Images',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            top: 152,
            child: GestureDetector(
              onTap: _pickProfileImage,
              child: Container(
                width: 116,
                height: 116,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: AppTheme.background(context),
                    width: 3,
                  ),
                  image: _avatarProvider(_photoPath) != null
                      ? DecorationImage(
                          image: _avatarProvider(_photoPath)!,
                          fit: BoxFit.cover,
                        )
                      : null,
                  color: AppTheme.elevatedSurface(context),
                ),
                child: _avatarProvider(_photoPath) == null
                    ? Icon(
                        Icons.camera_alt_outlined,
                        color: AppTheme.textSoft(context),
                        size: 30,
                      )
                    : null,
              ),
            ),
          ),
          Positioned(
            left: 148,
            right: 16,
            top: 222,
            child: Text(
              _photoPath == null || _photoPath!.trim().isEmpty
                  ? 'Add a clear photo for your card'
                  : 'Photo selected',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.textSoft(context),
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
    bool required = false,
  }) {
    final labelColor = AppTheme.textStrong(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: labelColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (required) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFC93E4A).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Required',
                  style: TextStyle(
                    color: Color(0xFFC93E4A),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: TextStyle(
            fontSize: 20 / 1.35,
            fontWeight: FontWeight.w600,
            color: AppTheme.textStrong(context),
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppTheme.elevatedSurface(context),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(color: AppTheme.outline(context)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(color: AppTheme.primary, width: 1.4),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(color: Color(0xFFC93E4A)),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide:
                  const BorderSide(color: Color(0xFFC93E4A), width: 1.4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTemplateSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Card Template',
          style: TextStyle(
            color: AppTheme.textStrong(context),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Pick a theme for your public web card. The same style will show when someone opens your card link.',
          style: TextStyle(
            color: AppTheme.textSoft(context),
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 214,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: publicCardTemplates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final template = publicCardTemplates[index];
              final isSelected = template.id == _selectedTemplateId;

              return _TemplatePreviewCard(
                template: template,
                isSelected: isSelected,
                onTap: () => setState(() => _selectedTemplateId = template.id),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAddContentLauncher() {
    final selectedCount = _selectedContentKeys.length;
    final previewItems = _contentItems
        .where((item) => _selectedContentKeys.contains(item.key))
        .take(4)
        .toList();

    return InkWell(
      onTap: _openAddContentSheet,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.panel(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.add_circle_outline_rounded,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Add Content',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textStrong(context),
                    ),
                  ),
                ),
                Text(
                  '$selectedCount selected',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSoft(context),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSoft(context),
                ),
              ],
            ),
            if (previewItems.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final item in previewItems)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppTheme.primary.withOpacity(0.18),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            item.icon,
                            size: 14,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            item.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  ImageProvider<Object>? _avatarProvider(String? path) {
    if (path == null || path.trim().isEmpty) {
      return null;
    }
    if (path.startsWith('http')) {
      return NetworkImage(path);
    }
    return localFileImageProvider(path);
  }
}

class _ContentItemDefinition {
  const _ContentItemDefinition({
    required this.key,
    required this.label,
    required this.section,
    required this.icon,
    required this.iconBackground,
  });

  final String key;
  final String label;
  final String section;
  final IconData icon;
  final Color iconBackground;
}

class _TemplatePreviewCard extends StatelessWidget {
  const _TemplatePreviewCard({
    required this.template,
    required this.isSelected,
    required this.onTap,
  });

  final PublicCardTemplate template;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 220,
        height: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.panel(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? AppTheme.primary : AppTheme.outline(context),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withOpacity(0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxHeight < 200 || textScale > 1.05;
            final previewTop = isCompact ? 10.0 : 12.0;
            final previewAvatarTop = isCompact ? 24.0 : 30.0;
            final previewBottom = isCompact ? 10.0 : 12.0;
            final previewBarHeight = isCompact ? 8.0 : 10.0;
            final previewChipHeight = isCompact ? 16.0 : 18.0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: template.previewGradient,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: previewTop,
                          left: 12,
                          right: 52,
                          child: Container(
                            height: previewBarHeight,
                            decoration: BoxDecoration(
                              color:
                                  template.textPrimaryColor.withOpacity(0.78),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        Positioned(
                          top: previewAvatarTop,
                          left: 12,
                          child: Container(
                            width: isCompact ? 30 : 34,
                            height: isCompact ? 30 : 34,
                            decoration: BoxDecoration(
                              color: template.primaryColor.withOpacity(0.92),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Positioned(
                          top: previewAvatarTop + 2,
                          left: 56,
                          right: 14,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: isCompact ? 7 : 8,
                                decoration: BoxDecoration(
                                  color: template.textPrimaryColor
                                      .withOpacity(0.92),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              SizedBox(height: isCompact ? 6 : 8),
                              Container(
                                height: isCompact ? 7 : 8,
                                width: 96,
                                decoration: BoxDecoration(
                                  color: template.textPrimaryColor
                                      .withOpacity(0.68),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          bottom: previewBottom,
                          left: 12,
                          right: 12,
                          child: Row(
                            children: List<Widget>.generate(
                              3,
                              (index) => Expanded(
                                child: Container(
                                  height: previewChipHeight,
                                  margin: EdgeInsets.only(
                                      right: index == 2 ? 0 : 8),
                                  decoration: BoxDecoration(
                                    color:
                                        template.textPrimaryColor.withOpacity(
                                      index == 0 ? 0.94 : 0.78,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: isCompact ? 8 : 10),
                Text(
                  template.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  template.description,
                  maxLines: isCompact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textSoft(context),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
                SizedBox(height: isCompact ? 8 : 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primary.withOpacity(0.12)
                        : AppTheme.outline(context).withOpacity(0.24),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isSelected ? 'Selected' : 'Tap to use',
                    style: TextStyle(
                      color: isSelected
                          ? AppTheme.primary
                          : AppTheme.textSoft(context),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
