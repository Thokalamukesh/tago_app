import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/contact_model.dart';
import '../../models/lead_score.dart';
import '../../models/ocr_contact_data.dart';
import '../../providers/contact_provider.dart';
import '../../utils/app_theme.dart';

class EventLeadReviewScreen extends StatefulWidget {
  const EventLeadReviewScreen({
    super.key,
    this.initialData,
    this.initialImagePath,
    this.eventName = 'Bengaluru Tech Summit',
  });

  final OcrContactData? initialData;
  final String? initialImagePath;
  final String eventName;

  @override
  State<EventLeadReviewScreen> createState() => _EventLeadReviewScreenState();
}

class _EventLeadReviewScreenState extends State<EventLeadReviewScreen> {
  static const List<String> _quickTags = <String>[
    'Investor',
    'Startup',
    'Enterprise',
    'Customer',
    'Partner',
    'Founder',
    'Speaker',
    'Government',
    'Vendor',
    'Student',
    'Media',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _companyController = TextEditingController();
  final _roleController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _linkedinController = TextEditingController();
  final _websiteController = TextEditingController();
  final _notesController = TextEditingController();

  final Set<String> _selectedTags = <String>{
    'Bengaluru Tech Summit',
    'Event Badge',
  };

  LeadScore _leadScore = LeadScore.medium;
  _FollowUpPreset _followUpPreset = _FollowUpPreset.tomorrow;
  DateTime? _customFollowUpAt;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    _nameController.text = data?.name?.trim() ?? '';
    _companyController.text = data?.company?.trim() ?? '';
    _roleController.text = data?.role?.trim() ?? '';
    _phoneController.text = data?.phone?.trim() ?? '';
    _emailController.text = data?.email?.trim() ?? '';
    _linkedinController.text = data?.linkedin?.trim() ?? '';
    _websiteController.text = data?.website?.trim() ?? '';
    final address = data?.address?.trim();
    if (address != null && address.isNotEmpty) {
      _notesController.text = 'Address: $address';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    _roleController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _linkedinController.dispose();
    _websiteController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomFollowUp() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      initialDate: _customFollowUpAt ?? now.add(const Duration(days: 1)),
    );
    if (pickedDate == null || !mounted) {
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _customFollowUpAt ?? now.copyWith(hour: 10, minute: 0),
      ),
    );
    if (pickedTime == null) {
      return;
    }

    setState(() {
      _followUpPreset = _FollowUpPreset.custom;
      _customFollowUpAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _saveLead() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final provider = context.read<ContactProvider>();
      final existing = _findExistingContact(provider);
      final now = DateTime.now();
      final reminderAt = _resolveReminderAt(now);
      final tags = _normalizedTags();
      final note = _buildNote();
      final imagePath = widget.initialImagePath?.trim();

      final contact = ContactModel(
        id: existing?.id ?? 'contact_${now.microsecondsSinceEpoch}',
        name: _nameController.text.trim(),
        company: _companyController.text.trim(),
        role: _roleController.text.trim(),
        phone: _phoneController.text.trim(),
        phoneAlt: existing?.phoneAlt ?? '',
        email: _emailController.text.trim(),
        website: _websiteController.text.trim(),
        linkedin: _linkedinController.text.trim(),
        instagram: existing?.instagram ?? '',
        facebook: existing?.facebook ?? '',
        note: note,
        profilePhotoPath: imagePath == null || imagePath.isEmpty
            ? existing?.profilePhotoPath
            : imagePath,
        sourceUserId: existing?.sourceUserId,
        voiceTranscripts: existing?.voiceTranscripts ?? const <String>[],
        tags: tags,
        reminderAt: reminderAt,
        reminderLabel:
            reminderAt == null ? '' : '${widget.eventName} follow-up',
        leadScore: _leadScore,
        leadSummary:
            '${_leadScore.label} priority lead captured at ${widget.eventName}.',
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      await provider.upsertContact(contact, enrichLeadInsights: false);

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Event lead saved.' : 'Event lead updated.',
          ),
        ),
      );
      Navigator.of(context).pop(contact.id);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save event lead: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  ContactModel? _findExistingContact(ContactProvider provider) {
    final scannedEmail = _emailController.text.trim().toLowerCase();
    final scannedPhone = _normalizePhone(_phoneController.text);

    for (final contact in provider.contacts) {
      final existingEmail = contact.email.trim().toLowerCase();
      final existingPhone = _normalizePhone(contact.phone);
      if (scannedEmail.isNotEmpty && existingEmail == scannedEmail) {
        return contact;
      }
      if (scannedPhone.isNotEmpty && existingPhone == scannedPhone) {
        return contact;
      }
    }
    return null;
  }

  List<String> _normalizedTags() {
    final tags = <String>{
      ..._selectedTags.map(_normalizeTag),
      _normalizeTag(widget.eventName),
      'event badge',
    }..removeWhere((tag) => tag.isEmpty);
    final ordered = tags.toList()..sort();
    return ordered;
  }

  String _buildNote() {
    final existingNote =
        _findExistingContact(context.read<ContactProvider>())?.note.trim() ??
            '';
    final newNote = _notesController.text.trim();
    final eventLine = 'Event: ${widget.eventName}';
    final pieces = <String>[
      if (existingNote.isNotEmpty) existingNote,
      if (newNote.isNotEmpty && newNote != existingNote) newNote,
      if (!existingNote.contains(eventLine) && !newNote.contains(eventLine))
        eventLine,
    ];
    return pieces.join('\n\n');
  }

  DateTime? _resolveReminderAt(DateTime now) {
    return switch (_followUpPreset) {
      _FollowUpPreset.none => null,
      _FollowUpPreset.today => DateTime(now.year, now.month, now.day, 18),
      _FollowUpPreset.tomorrow =>
        DateTime(now.year, now.month, now.day + 1, 10),
      _FollowUpPreset.nextWeek => now.add(const Duration(days: 7)).copyWith(
            hour: 10,
            minute: 0,
            second: 0,
            millisecond: 0,
            microsecond: 0,
          ),
      _FollowUpPreset.custom => _customFollowUpAt,
    };
  }

  String _normalizePhone(String value) =>
      value.replaceAll(RegExp(r'[^0-9+]'), '');

  String _normalizeTag(String value) => value.trim().toLowerCase();

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        title: const Text('Event Lead'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveLead,
            child: const Text('Save'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 120 + bottomInset),
          children: [
            _EventHeader(eventName: widget.eventName),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Contact',
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Name'),
                    validator: (value) {
                      final name = value?.trim() ?? '';
                      if (name.isEmpty) {
                        return 'Add the attendee name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _companyController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Company'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _roleController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Role'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _linkedinController,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'LinkedIn'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _websiteController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'Website'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Lead Type',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in _quickTags)
                    FilterChip(
                      label: Text(tag),
                      selected: _selectedTags.contains(tag),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedTags.add(tag);
                          } else {
                            _selectedTags.remove(tag);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Priority',
              child: Row(
                children: [
                  Expanded(
                    child: _PriorityButton(
                      label: 'Hot',
                      icon: Icons.local_fire_department_rounded,
                      selected: _leadScore == LeadScore.high,
                      onTap: () => setState(() => _leadScore = LeadScore.high),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PriorityButton(
                      label: 'Warm',
                      icon: Icons.trending_up_rounded,
                      selected: _leadScore == LeadScore.medium,
                      onTap: () =>
                          setState(() => _leadScore = LeadScore.medium),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PriorityButton(
                      label: 'Later',
                      icon: Icons.low_priority_rounded,
                      selected: _leadScore == LeadScore.low,
                      onTap: () => setState(() => _leadScore = LeadScore.low),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Follow Up',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _FollowUpPreset.values)
                    ChoiceChip(
                      label: Text(preset.label),
                      selected: _followUpPreset == preset,
                      onSelected: (_) {
                        if (preset == _FollowUpPreset.custom) {
                          _pickCustomFollowUp();
                        } else {
                          setState(() => _followUpPreset = preset);
                        }
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Notes',
              child: TextFormField(
                controller: _notesController,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  hintText: 'What did you discuss? What should happen next?',
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: FilledButton.icon(
          onPressed: _isSaving ? null : _saveLead,
          icon: _isSaving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_rounded),
          label: Text(_isSaving ? 'Saving Lead...' : 'Save Event Lead'),
        ),
      ),
    );
  }
}

enum _FollowUpPreset {
  none('None'),
  today('Today'),
  tomorrow('Tomorrow'),
  nextWeek('Next Week'),
  custom('Custom');

  const _FollowUpPreset(this.label);

  final String label;
}

class _EventHeader extends StatelessWidget {
  const _EventHeader({required this.eventName});

  final String eventName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primary.withOpacity(0.24)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.badge_outlined, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eventName,
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Badge scan, quick tags, priority, and follow-up in one pass.',
                  style: TextStyle(
                    color: AppTheme.textSoft(context),
                    fontSize: 13,
                    height: 1.3,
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PriorityButton extends StatelessWidget {
  const _PriorityButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 82,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primary.withOpacity(0.12)
              : AppTheme.elevatedSurface(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppTheme.primary : AppTheme.outline(context),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? AppTheme.primary : AppTheme.textStrong(context),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:
                    selected ? AppTheme.primary : AppTheme.textStrong(context),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
