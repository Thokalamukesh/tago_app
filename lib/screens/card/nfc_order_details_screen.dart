import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/nfc_order.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/nfc_order_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/app_text_field.dart';

class NfcOrderDetailsScreen extends StatefulWidget {
  const NfcOrderDetailsScreen({
    super.key,
    required this.card,
    required this.source,
  });

  final UserModel card;
  final String source;

  @override
  State<NfcOrderDetailsScreen> createState() => _NfcOrderDetailsScreenState();
}

class _NfcOrderDetailsScreenState extends State<NfcOrderDetailsScreen> {
  static const List<String> _stateSuggestions = <String>[
    'Andhra Pradesh',
    'Delhi',
    'Gujarat',
    'Karnataka',
    'Kerala',
    'Maharashtra',
    'Tamil Nadu',
    'Telangana',
    'Uttar Pradesh',
    'West Bengal',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _companyController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _addressLine2Controller = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isSubmitting = false;

  String get _deliveryPreview => <String>[
        _addressLine1Controller.text.trim(),
        _addressLine2Controller.text.trim(),
        _cityController.text.trim(),
        _stateController.text.trim(),
        _postalCodeController.text.trim(),
      ].where((part) => part.isNotEmpty).join(', ');

  @override
  void initState() {
    super.initState();
    final authUser = context.read<AuthProvider>().currentUser;
    _nameController.text = widget.card.name.trim();
    _phoneController.text = widget.card.phone.trim();
    _emailController.text = widget.card.email.trim().isNotEmpty
        ? widget.card.email.trim()
        : authUser?.authEmail.trim() ?? '';
    _companyController.text = widget.card.company.trim();

    for (final controller in <TextEditingController>[
      _nameController,
      _phoneController,
      _emailController,
      _companyController,
      _addressLine1Controller,
      _addressLine2Controller,
      _cityController,
      _stateController,
      _postalCodeController,
    ]) {
      controller.addListener(_refreshPreview);
    }
  }

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _nameController,
      _phoneController,
      _emailController,
      _companyController,
      _addressLine1Controller,
      _addressLine2Controller,
      _cityController,
      _stateController,
      _postalCodeController,
    ]) {
      controller.removeListener(_refreshPreview);
    }
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _companyController.dispose();
    _addressLine1Controller.dispose();
    _addressLine2Controller.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _postalCodeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _refreshPreview() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _submitOrder() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final draft = NfcOrderDraft(
        customerName: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        company: _companyController.text.trim(),
        addressLine1: _addressLine1Controller.text.trim(),
        addressLine2: _addressLine2Controller.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        postalCode: _postalCodeController.text.trim(),
        notes: _notesController.text.trim(),
      );

      final order = await context
          .read<NfcOrderProvider>()
          .createOrder(
            card: widget.card,
            source: widget.source,
            draft: draft,
          )
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw Exception(
              'Unable to connect to Firestore. Please check your internet and try again.',
            ),
          );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your NFC order details have been submitted.'),
        ),
      );
      Navigator.of(context).pop(order);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        title: const Text('NFC Card'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: AutofillGroup(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _OrderHeader(card: widget.card),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Contact details',
                    subtitle: 'For updates and delivery.',
                    child: Column(
                      children: [
                        AppTextField(
                          label: 'Full name',
                          hint: 'Enter your full name',
                          controller: _nameController,
                          prefixIcon: Icons.person_rounded,
                          autofillHints: const [AutofillHints.name],
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter your full name.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'Phone number',
                          hint: 'Enter your mobile number',
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          prefixIcon: Icons.call_rounded,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            final digits =
                                value?.replaceAll(RegExp(r'\D'), '') ?? '';
                            if (digits.length < 10) {
                              return 'Enter a valid phone number.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'Email',
                          hint: 'Enter your email address',
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          prefixIcon: Icons.email_rounded,
                          autofillHints: const [AutofillHints.email],
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            final input = value?.trim() ?? '';
                            if (input.isEmpty || !input.contains('@')) {
                              return 'Enter a valid email address.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'Company',
                          hint: 'Enter company or brand name',
                          controller: _companyController,
                          prefixIcon: Icons.apartment_rounded,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Shipping address',
                    subtitle: 'Where we should send the card.',
                    child: Column(
                      children: [
                        AppTextField(
                          label: 'Address line 1',
                          hint: 'House number, street, area',
                          controller: _addressLine1Controller,
                          prefixIcon: Icons.home_rounded,
                          autofillHints: const [
                            AutofillHints.fullStreetAddress
                          ],
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter your delivery address.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'Address line 2',
                          hint: 'Apartment, suite, landmark',
                          controller: _addressLine2Controller,
                          prefixIcon: Icons.location_city_rounded,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                label: 'City',
                                hint: 'City',
                                controller: _cityController,
                                prefixIcon: Icons.location_on_rounded,
                                autofillHints: const [
                                  AutofillHints.addressCity
                                ],
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter city.';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AppTextField(
                                label: 'State',
                                hint: 'State',
                                controller: _stateController,
                                prefixIcon: Icons.map_rounded,
                                autofillHints: const [
                                  AutofillHints.addressState
                                ],
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter state.';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _stateSuggestions
                                .map(
                                  (state) => ActionChip(
                                    label: Text(state),
                                    onPressed: () {
                                      _stateController.text = state;
                                    },
                                  ),
                                )
                                .toList(growable: false),
                          ),
                        ),
                        const SizedBox(height: 14),
                        AppTextField(
                          label: 'PIN code',
                          hint: 'Enter postal code',
                          controller: _postalCodeController,
                          keyboardType: TextInputType.number,
                          prefixIcon: Icons.pin_drop_rounded,
                          autofillHints: const [AutofillHints.postalCode],
                          textInputAction: TextInputAction.next,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          validator: (value) {
                            final digits =
                                value?.replaceAll(RegExp(r'\D'), '') ?? '';
                            if (digits.length < 5) {
                              return 'Enter a valid PIN code.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        _AddressPreviewCard(
                          name: _nameController.text.trim(),
                          phone: _phoneController.text.trim(),
                          deliveryAddress: _deliveryPreview,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Note',
                    subtitle: 'Optional',
                    child: AppTextField(
                      label: 'Notes',
                      hint: 'Any special request',
                      controller: _notesController,
                      maxLines: 4,
                      prefixIcon: Icons.sticky_note_2_rounded,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isSubmitting ? null : _submitOrder,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.shopping_bag_rounded),
                      label: Text(
                        _isSubmitting ? 'Submitting...' : 'Place Order',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddressPreviewCard extends StatelessWidget {
  const _AddressPreviewCard({
    required this.name,
    required this.phone,
    required this.deliveryAddress,
  });

  final String name;
  final String phone;
  final String deliveryAddress;

  @override
  Widget build(BuildContext context) {
    final hasAddress = deliveryAddress.trim().isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.elevatedSurface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Preview',
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name.isEmpty ? 'Your name will appear here' : name,
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontWeight: FontWeight.w700,
            ),
          ),
          if (phone.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              phone,
              style: TextStyle(color: AppTheme.textSoft(context)),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            hasAddress
                ? deliveryAddress
                : 'Your shipping address will appear here.',
            style: TextStyle(
              color: hasAddress
                  ? AppTheme.textStrong(context)
                  : AppTheme.textSoft(context),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({required this.card});

  final UserModel card;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF1B2147), Color(0xFF252B5A)]
              : const [Color(0xFFFFFFFF), Color(0xFFF1F5FF)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.contactless_rounded,
              color: AppTheme.primary,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Order your NFC card',
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${card.name.trim().isEmpty ? 'Your profile' : card.name.trim()}${card.company.trim().isEmpty ? '' : ' • ${card.company.trim()}'}',
            style: TextStyle(
              color: AppTheme.textSoft(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.title,
    this.subtitle,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(
                color: AppTheme.textSoft(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
