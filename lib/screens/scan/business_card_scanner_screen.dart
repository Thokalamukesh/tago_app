import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/contact_model.dart';
import '../../models/ocr_contact_data.dart';
import '../../providers/contact_provider.dart';
import '../../services/device_contacts_service.dart';
import '../../services/ocr_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/app_validators.dart';
import '../../utils/local_file_image.dart';
import '../../widgets/ai_spark_loading.dart';

class BusinessCardScannerScreen extends StatefulWidget {
  const BusinessCardScannerScreen({
    super.key,
    this.initialData,
    this.initialImagePath,
    this.manualEntryOnly = false,
  });

  final OcrContactData? initialData;
  final String? initialImagePath;
  final bool manualEntryOnly;

  @override
  State<BusinessCardScannerScreen> createState() =>
      _BusinessCardScannerScreenState();
}

class _BusinessCardScannerScreenState extends State<BusinessCardScannerScreen> {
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
  final _firstNameController = TextEditingController();
  final _roleController = TextEditingController();
  final _companyController = TextEditingController();
  final _phoneController = TextEditingController();
  final _phoneAltController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _websiteController = TextEditingController();
  final _linkedinController = TextEditingController();
  final _instagramController = TextEditingController();
  final _facebookController = TextEditingController();

  final _phoneFocus = FocusNode();
  final _phoneAltFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _addressFocus = FocusNode();
  final _websiteFocus = FocusNode();
  final _linkedinFocus = FocusNode();

  final DeviceContactsService _deviceContactsService = DeviceContactsService();
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;
  String? _editingContactId;
  String? _scannedImagePath;
  Set<String> _selectedContentKeys = <String>{};

  @override
  void initState() {
    super.initState();
    for (final controller in <TextEditingController>[
      _phoneController,
      _phoneAltController,
      _emailController,
      _addressController,
      _websiteController,
      _linkedinController,
      _instagramController,
      _facebookController,
    ]) {
      controller.addListener(_onFieldChanged);
    }

    final initialData = widget.initialData;
    _scannedImagePath = widget.initialImagePath;
    if (initialData != null) {
      _fillExtracted(initialData);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('AI extracted details. Review and Save.')),
        );
      });
    }
  }

  void _onFieldChanged() {
    if (!mounted) {
      return;
    }
    _syncSelectedContentFromValues();
    setState(() {});
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _roleController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _phoneAltController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _websiteController.dispose();
    _linkedinController.dispose();
    _instagramController.dispose();
    _facebookController.dispose();
    _phoneFocus.dispose();
    _phoneAltFocus.dispose();
    _emailFocus.dispose();
    _addressFocus.dispose();
    _websiteFocus.dispose();
    _linkedinFocus.dispose();
    super.dispose();
  }

  Future<void> _scanCard({bool showCancelMessage = true}) async {
    setState(() => _isLoading = true);

    try {
      final image = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );
      if (image == null) {
        if (showCancelMessage && mounted) {
          await _showInvalidImagePopup(
            title: 'No Card Captured',
            message:
                'Please capture a clear business card image and try again.',
          );
        }
        return;
      }

      if (!mounted) {
        return;
      }

      setState(() => _scannedImagePath = image.path);

      final result =
          await context.read<OcrService>().scanBusinessCardFromFile(image.path);
      if (result == null || !result.hasDetectedData) {
        if (mounted) {
          await _showInvalidImagePopup(
            title: 'Invalid Card Image',
            message:
                'No valid contact details were detected. Please scan again.',
          );
        }
        return;
      }

      _fillExtracted(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI Enrich complete.')),
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('OCR failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _pickCardImageAndRescan() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (image == null) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = true;
      _scannedImagePath = image.path;
    });

    try {
      final result = await context.read<OcrService>().scanBusinessCardFromFile(
            image.path,
          );
      if (result == null || !result.hasDetectedData) {
        if (mounted) {
          await _showInvalidImagePopup(
            title: 'Invalid Image',
            message: 'No contact details were found in the selected image.',
          );
        }
        return;
      }

      _fillExtracted(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image changed and details updated.')),
        );
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('OCR failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _fillExtracted(OcrContactData data) {
    _setName(data.name ?? _composeName());
    _companyController.text = data.company ?? _companyController.text;
    _roleController.text = data.role ?? _roleController.text;
    if (data.phone != null && data.phone!.trim().isNotEmpty) {
      _phoneController.text = data.phone!;
    }
    final extractedAlt = data.phoneAlt?.trim() ?? '';
    if (extractedAlt.isNotEmpty &&
        _normalizePhoneValue(extractedAlt) !=
            _normalizePhoneValue(_phoneController.text)) {
      _phoneAltController.text = extractedAlt;
    } else if (data.phone != null) {
      _phoneAltController.clear();
    }
    _emailController.text = data.email ?? _emailController.text;
    _addressController.text = data.address ?? _addressController.text;
    _websiteController.text = data.website ?? _websiteController.text;
    _linkedinController.text = data.linkedin ?? _linkedinController.text;
    _instagramController.text = data.instagram ?? _instagramController.text;
    _facebookController.text = data.facebook ?? _facebookController.text;
    _syncSelectedContentFromValues();
    setState(() {});
  }

  void _setName(String fullName) {
    _firstNameController.text = fullName.trim();
  }

  String _composeName() {
    return _firstNameController.text.trim();
  }

  String _resolvedContactName() {
    final typedName = _composeName();
    if (typedName.isNotEmpty) {
      return typedName;
    }

    final email = _emailController.text.trim();
    if (email.isNotEmpty) {
      return email;
    }

    final phone = _phoneController.text.trim();
    if (phone.isNotEmpty) {
      return phone;
    }

    final company = _companyController.text.trim();
    if (company.isNotEmpty) {
      return company;
    }

    return 'New Contact';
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
    _instagramController.text = _normalizeUrlValue(_instagramController.text);
    _facebookController.text = _normalizeUrlValue(_facebookController.text);
  }

  String _normalizePhoneValue(String rawValue) {
    return rawValue.replaceAll(RegExp(r'[^\d+]'), '');
  }

  void _syncSelectedContentFromValues() {
    final selected = <String>{};
    if (_phoneController.text.trim().isNotEmpty) {
      selected.add('call');
    }
    if (_phoneAltController.text.trim().isNotEmpty) {
      selected.add('text');
    }
    if (_emailController.text.trim().isNotEmpty) {
      selected.add('email');
    }
    if (_composeName().isNotEmpty || _phoneController.text.trim().isNotEmpty) {
      selected.add('contact_card');
    }
    if (_addressController.text.trim().isNotEmpty) {
      selected.add('address');
    }
    if (_websiteController.text.trim().isNotEmpty ||
        _linkedinController.text.trim().isNotEmpty) {
      selected.add('custom_link');
    }
    _selectedContentKeys = selected;
  }

  Future<void> _showInvalidImagePopup({
    required String title,
    required String message,
  }) async {
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  ContactModel _buildContact({String? contactId}) {
    final now = DateTime.now();
    final existing = contactId == null
        ? null
        : context.read<ContactProvider>().getById(contactId);

    final addressNote = _addressController.text.trim();
    final existingNote = existing?.note.trim() ?? '';
    final mergedNote = addressNote.isEmpty
        ? existingNote
        : (existingNote.isEmpty ? 'Address: $addressNote' : existingNote);
    final cleanedScannedPath = _scannedImagePath?.trim();
    final primaryPhone = _phoneController.text.trim();
    final altPhone = _phoneAltController.text.trim();
    final resolvedAltPhone =
        _normalizePhoneValue(primaryPhone) == _normalizePhoneValue(altPhone)
            ? ''
            : altPhone;

    return ContactModel(
      id: contactId ?? 'contact_${now.microsecondsSinceEpoch}',
      name: _resolvedContactName(),
      company: _companyController.text.trim(),
      role: _roleController.text.trim(),
      phone: primaryPhone,
      phoneAlt: resolvedAltPhone,
      email: _emailController.text.trim(),
      website: _websiteController.text.trim(),
      linkedin: _linkedinController.text.trim(),
      instagram: _instagramController.text.trim(),
      facebook: _facebookController.text.trim(),
      profilePhotoPath: cleanedScannedPath?.isEmpty ?? true
          ? existing?.profilePhotoPath
          : cleanedScannedPath,
      note: mergedNote,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
  }

  ContactModel? _findExistingByIdentity() {
    final provider = context.read<ContactProvider>();
    final scannedEmail = _emailController.text.trim().toLowerCase();
    final scannedPhone =
        _phoneController.text.replaceAll(RegExp(r'[^0-9+]'), '');

    for (final contact in provider.contacts) {
      final existingEmail = contact.email.trim().toLowerCase();
      final existingPhone = contact.phone.replaceAll(RegExp(r'[^0-9+]'), '');
      if (scannedEmail.isNotEmpty && existingEmail == scannedEmail) {
        return contact;
      }
      if (scannedPhone.isNotEmpty && existingPhone == scannedPhone) {
        return contact;
      }
    }
    return null;
  }

  Future<void> _saveContact() async {
    _normalizeUrlControllersBeforeSave();
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fix highlighted fields first.')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final existing = _findExistingByIdentity();
    final targetId = _editingContactId ?? existing?.id;
    final contact = _buildContact(contactId: targetId);

    try {
      await context.read<ContactProvider>().upsertContact(contact);
      _editingContactId = contact.id;
      final status = await _deviceContactsService.saveContact(contact);

      if (!mounted) {
        return;
      }

      final message = switch (status) {
        DeviceContactSaveStatus.saved =>
          'Contact saved in app and phone contacts.',
        DeviceContactSaveStatus.permissionDenied =>
          'Saved in app. Allow Contacts permission for phone contacts.',
        DeviceContactSaveStatus.unsupported =>
          'Saved in app. Phone contacts not supported on this device.',
        DeviceContactSaveStatus.failed =>
          'Saved in app. Could not add to phone contacts.',
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      Navigator.of(context).pop(contact.id);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save contact: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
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

            Widget section(String title) => Text(
                  title,
                  style: const TextStyle(
                    fontSize: 30 / 1.65,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF2A2E3A),
                  ),
                );

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
                child: Container(
                  height: mediaQuery.size.height * 0.84,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F2F6),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(30)),
                  ),
                  child: Column(
                    children: <Widget>[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 52,
                              height: 52,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.arrow_back_rounded,
                                    size: 32),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Add Content',
                                style: TextStyle(
                                  fontSize: 30 / 1.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F1221),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              section('Contact Info'),
                              const SizedBox(height: 8),
                              _ContentCard(
                                items: grouped['Contact Info']!,
                                selectedKeys: draftSelection,
                                onTapItem: (item) {
                                  setModalState(() {
                                    if (draftSelection.contains(item.key)) {
                                      draftSelection.remove(item.key);
                                    } else {
                                      draftSelection.add(item.key);
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 18),
                              section('More'),
                              const SizedBox(height: 8),
                              _ContentCard(
                                items: grouped['More']!,
                                selectedKeys: draftSelection,
                                onTapItem: (item) {
                                  setModalState(() {
                                    if (draftSelection.contains(item.key)) {
                                      draftSelection.remove(item.key);
                                    } else {
                                      draftSelection.add(item.key);
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: () =>
                                      Navigator.of(context).pop(draftSelection),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF3D4DFF),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                  ),
                                  child: const Text(
                                    'Done',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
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

  void _focusFieldForContentKey(String key) {
    switch (key) {
      case 'call':
        _phoneFocus.requestFocus();
        return;
      case 'text':
        _phoneAltFocus.requestFocus();
        return;
      case 'email':
        _emailFocus.requestFocus();
        return;
      case 'address':
        _addressFocus.requestFocus();
        return;
      case 'custom_link':
      case 'linktree':
      case 'discord':
      case 'onlyfans':
      case 'opensea':
        _websiteFocus.requestFocus();
        return;
      case 'contact_card':
      case 'facetime':
      default:
        _linkedinFocus.requestFocus();
        return;
    }
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    String? Function(String?)? validator,
    FocusNode? focusNode,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      focusNode: focusNode,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 21 / 1.35, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: const Color(0xFFF1F2F6),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: Color(0xFFD6D8DF)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: Color(0xFF3D4DFF), width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: Color(0xFFC93E4A)),
        ),
      ),
    );
  }

  List<_ContentRowData> _activeContentRows() {
    final rows = <_ContentRowData>[];

    void add({
      required String key,
      required String title,
      required String subtitle,
      required IconData icon,
      required Color iconColor,
    }) {
      if (!_selectedContentKeys.contains(key) && subtitle.trim().isEmpty) {
        return;
      }
      rows.add(
        _ContentRowData(
          key: key,
          title: title,
          subtitle:
              subtitle.trim().isEmpty ? 'Tap Edit to add value' : subtitle,
          icon: icon,
          iconColor: iconColor,
        ),
      );
    }

    add(
      key: 'call',
      title: 'Call',
      subtitle: _phoneController.text.trim(),
      icon: Icons.call_rounded,
      iconColor: const Color(0xFF3D4DFF),
    );
    add(
      key: 'text',
      title: 'Call',
      subtitle: _phoneAltController.text.trim(),
      icon: Icons.call_rounded,
      iconColor: const Color(0xFF3D4DFF),
    );
    add(
      key: 'email',
      title: 'Email',
      subtitle: _emailController.text.trim(),
      icon: Icons.email_rounded,
      iconColor: const Color(0xFF3D4DFF),
    );
    add(
      key: 'address',
      title: 'Address',
      subtitle: _addressController.text.trim(),
      icon: Icons.location_on_rounded,
      iconColor: const Color(0xFF2F8BFF),
    );
    add(
      key: 'custom_link',
      title: 'Custom link',
      subtitle: _websiteController.text.trim(),
      icon: Icons.link_rounded,
      iconColor: const Color(0xFF3D4DFF),
    );

    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _activeContentRows();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F2F6),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: <Widget>[
                          if (widget.manualEntryOnly) ...<Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    onPressed: () =>
                                        Navigator.of(context).maybePop(),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      size: 33,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Create from scratch',
                                        style: TextStyle(
                                          fontSize: 21,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF121726),
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Fill in each contact field manually, no scan required.',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF6C7386),
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF7F8FC),
                                borderRadius: BorderRadius.circular(20),
                                border:
                                    Border.all(color: const Color(0xFFE2E6EF)),
                              ),
                              child: const Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.edit_note_rounded,
                                    color: Color(0xFF2E3EF7),
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Manual mode keeps the OCR tools hidden so you can focus on typing the contact details.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF6C7386),
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ] else ...<Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    onPressed: () =>
                                        Navigator.of(context).maybePop(),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      size: 33,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                OutlinedButton(
                                  onPressed:
                                      _isLoading ? null : () => _scanCard(),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                        color: Color(0xFFB44DFF)),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                  ),
                                  child: Text(
                                    _isLoading ? 'AI...' : 'AI Enrich',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF202333),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: <Widget>[
                                InkWell(
                                  onTap: _isLoading
                                      ? null
                                      : _pickCardImageAndRescan,
                                  borderRadius: BorderRadius.circular(18),
                                  child: Ink(
                                    width: 98,
                                    height: 98,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: const Color(0xFFD6D8DF),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.add_rounded,
                                      size: 38,
                                      color: Color(0xFF646977),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: InkWell(
                                    onTap: _isLoading
                                        ? null
                                        : _pickCardImageAndRescan,
                                    borderRadius: BorderRadius.circular(18),
                                    child: Container(
                                      height: 98,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: const Color(0xFFD6D8DF),
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Stack(
                                        children: <Widget>[
                                          Positioned.fill(
                                            child: _scannedImagePath == null
                                                ? Container(
                                                    color:
                                                        const Color(0xFFF0F2F8),
                                                    child: const Icon(
                                                      Icons.badge_outlined,
                                                      color: Color(0xFF5C6072),
                                                      size: 32,
                                                    ),
                                                  )
                                                : kIsWeb
                                                    ? Container(
                                                        color: const Color(
                                                            0xFFF0F2F8),
                                                        child: const Icon(
                                                          Icons.image_rounded,
                                                          color:
                                                              Color(0xFF5C6072),
                                                          size: 32,
                                                        ),
                                                      )
                                                    : buildLocalFileImage(
                                                        path: _scannedImagePath,
                                                        fit: BoxFit.cover,
                                                        fallback: Container(
                                                          color: const Color(
                                                              0xFFF0F2F8),
                                                          child: const Icon(
                                                            Icons
                                                                .image_not_supported_rounded,
                                                            color: Color(
                                                                0xFF5C6072),
                                                            size: 32,
                                                          ),
                                                        ),
                                                      ),
                                          ),
                                          Positioned(
                                            left: 8,
                                            top: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withOpacity(0.9),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: const Text(
                                                'Business Card',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF4A5060),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          _buildField(
                            label: 'Name',
                            controller: _firstNameController,
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Job Title',
                            controller: _roleController,
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Company',
                            controller: _companyController,
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Phone',
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            focusNode: _phoneFocus,
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Phone (Alt)',
                            controller: _phoneAltController,
                            keyboardType: TextInputType.phone,
                            focusNode: _phoneAltFocus,
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Email',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            focusNode: _emailFocus,
                            validator: (value) =>
                                AppValidators.optionalEmail(value),
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Address',
                            controller: _addressController,
                            focusNode: _addressFocus,
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'Website',
                            controller: _websiteController,
                            keyboardType: TextInputType.url,
                            focusNode: _websiteFocus,
                            validator: (value) =>
                                AppValidators.optionalUrl(value),
                          ),
                          const SizedBox(height: 10),
                          _buildField(
                            label: 'LinkedIn',
                            controller: _linkedinController,
                            keyboardType: TextInputType.url,
                            focusNode: _linkedinFocus,
                            validator: (value) =>
                                AppValidators.optionalUrl(value),
                          ),
                          const SizedBox(height: 14),
                          if (rows.isNotEmpty)
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: const Color(0xFFE4E6ED)),
                              ),
                              child: Column(
                                children:
                                    List<Widget>.generate(rows.length, (index) {
                                  final row = rows[index];
                                  return Column(
                                    children: <Widget>[
                                      _DetectedContentRow(
                                        data: row,
                                        onEdit: () =>
                                            _focusFieldForContentKey(row.key),
                                      ),
                                      if (index != rows.length - 1)
                                        const Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: Color(0xFFF0F2F7),
                                        ),
                                    ],
                                  );
                                }),
                              ),
                            ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: _openAddContentSheet,
                            borderRadius: BorderRadius.circular(999),
                            child: Ink(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border:
                                    Border.all(color: const Color(0xFFD1D4DC)),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(Icons.add, color: Color(0xFF4A4F5E)),
                                  SizedBox(width: 6),
                                  Text(
                                    'Add Content',
                                    style: TextStyle(
                                      fontSize: 20 / 1.35,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF2F3444),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Add contact info, links, and more to your contact.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Color(0xFF777D8D),
                            ),
                          ),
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
                          colors: <Color>[Color(0xFF2E3EF7), Color(0xFF3E45F6)],
                        ),
                      ),
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveContact,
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
                          _isLoading ? 'Saving...' : 'Done',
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
          if (_isLoading)
            Positioned.fill(
              child: ColoredBox(
                color: AppTheme.background(context).withOpacity(0.74),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.panel(context).withOpacity(0.98),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppTheme.outline(context)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const AiSparkLoading(
                      label: 'AI is processing your capture',
                      size: 30,
                      variant: AiSparkLoadingVariant.gemini,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetectedContentRow extends StatelessWidget {
  const _DetectedContentRow({
    required this.data,
    required this.onEdit,
  });

  final _ContentRowData data;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          const Icon(Icons.drag_indicator_rounded, color: Color(0xFFB6BBC8)),
          const SizedBox(width: 6),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: data.iconColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  data.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF2C3040),
                  ),
                ),
                Text(
                  data.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF777D8D),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onEdit,
            child: const Text(
              'Edit',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E2333),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.items,
    required this.selectedKeys,
    required this.onTapItem,
  });

  final List<_ContentItemDefinition> items;
  final Set<String> selectedKeys;
  final void Function(_ContentItemDefinition item) onTapItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5E8F0)),
      ),
      child: Column(
        children: <Widget>[
          for (var i = 0; i < items.length; i++) ...<Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: items[i].iconBackground,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(items[i].icon, color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      items[i].label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF202433),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: ElevatedButton(
                      onPressed: () => onTapItem(items[i]),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3D4DFF),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        selectedKeys.contains(items[i].key) ? 'Added' : 'Add',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (i != items.length - 1)
              const Divider(
                height: 1,
                thickness: 1,
                color: Color(0xFFF0F2F7),
              ),
          ],
        ],
      ),
    );
  }
}

class _ContentRowData {
  const _ContentRowData({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
  });

  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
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
