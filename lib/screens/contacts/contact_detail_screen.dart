import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/contact_model.dart';
import '../../models/lead_score.dart';
import '../../providers/contact_provider.dart';
import '../../services/ai_service.dart';
import '../../services/speech_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/contact_phone_utils.dart';
import '../../utils/local_file_image.dart';
import '../../widgets/follow_up_bottom_sheet.dart';

class ContactDetailScreen extends StatefulWidget {
  const ContactDetailScreen({super.key, required this.contactId});

  final String contactId;

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  DateTime? _reminderAt;
  bool _didSeedFields = false;
  bool _isSavingDetails = false;
  bool _isListening = false;
  bool _isTranslatingVoice = false;
  bool _isDeletingContact = false;

  @override
  void dispose() {
    _noteController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _launchUri(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _pickReminder() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      initialDate: _reminderAt ?? now,
    );
    if (pickedDate == null || !mounted) {
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_reminderAt ?? now),
    );
    if (pickedTime == null) {
      return;
    }

    setState(() {
      _reminderAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _saveLeadDetails(ContactModel contact) async {
    setState(() => _isSavingDetails = true);
    try {
      final tags = _tagsController.text
          .split(',')
          .map((item) => item.trim().toLowerCase())
          .where((item) => item.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

      await context.read<ContactProvider>().updateMetadata(
            contactId: contact.id,
            tags: tags,
            note: _noteController.text.trim(),
            reminderAt: _reminderAt,
            reminderLabel: _reminderAt == null ? '' : 'Follow up reminder',
            clearReminder: _reminderAt == null,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contact notes updated.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingDetails = false);
      }
    }
  }

  Future<void> _toggleVoiceNote(
    ContactModel contact, {
    bool translate = false,
  }) async {
    final speechService = context.read<SpeechService>();
    if (_isListening) {
      await speechService.stopListening();
      if (mounted) {
        setState(() => _isListening = false);
      }
      return;
    }

    try {
      final contactProvider = context.read<ContactProvider>();
      final aiService = context.read<AiService>();
      await speechService.startListening(
        onResult: (text, isFinal) async {
          if (!isFinal || text.trim().isEmpty) {
            return;
          }
          try {
            final originalText = text.trim();
            var noteText = originalText;
            if (translate) {
              if (mounted) {
                setState(() => _isTranslatingVoice = true);
              }
              try {
                final translatedText = await aiService.translateText(
                  text: originalText,
                  targetLanguage: 'en',
                );
                if (!_sameNormalizedText(originalText, translatedText)) {
                  noteText =
                      'Original: $originalText\nEnglish: $translatedText';
                }
              } catch (_) {
                noteText = originalText;
              }
            }
            await contactProvider.addVoiceTranscript(
              contactId: contact.id,
              transcript: noteText,
            );
          } finally {
            if (mounted) {
              setState(() {
                _isListening = false;
                _isTranslatingVoice = false;
              });
            }
          }
        },
      );
      if (mounted) {
        setState(() => _isListening = true);
      }
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Voice capture unavailable: $error')),
      );
    } finally {
      if (mounted && !_isListening) {
        setState(() => _isTranslatingVoice = false);
      }
    }
  }

  bool _sameNormalizedText(String left, String right) {
    String normalize(String value) {
      return value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    }

    return normalize(left) == normalize(right);
  }

  Future<void> _rescoreLead(ContactModel contact) async {
    final result =
        await context.read<ContactProvider>().rescoreContact(contact.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Lead scored ${result.score.label}.')),
    );
  }

  Future<void> _deleteContact(ContactModel contact) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            decoration: BoxDecoration(
              color: AppTheme.panel(sheetContext),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.outline(sheetContext),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Delete contact?',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textStrong(sheetContext),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This will remove ${contact.name} from your contacts list.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppTheme.textSoft(sheetContext),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                    ),
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    child: const Text('Delete Contact'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _isDeletingContact = true);
    try {
      await context.read<ContactProvider>().deleteContact(contact.id);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${contact.name} deleted.')),
      );
      Navigator.of(context).pop();
    } finally {
      if (mounted) {
        setState(() => _isDeletingContact = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ContactProvider>();
    final contact = provider.getById(widget.contactId);

    if (contact == null) {
      return Scaffold(
        backgroundColor: AppTheme.background(context),
        body: Center(
          child: Text(
            'Contact not found',
            style: TextStyle(color: AppTheme.textStrong(context)),
          ),
        ),
      );
    }

    if (!_didSeedFields) {
      _didSeedFields = true;
      _noteController.text = contact.note;
      _tagsController.text = contact.tags.join(', ');
      _reminderAt = contact.reminderAt;
    }

    final phoneEntries = resolveContactPhoneEntries(contact);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: FilledButton.icon(
          onPressed: () => showFollowUpTemplateBottomSheet(
            context: context,
            contactId: contact.id,
            contactName: contact.name,
            emailAddress: contact.email,
            phoneNumber:
                phoneEntries.isEmpty ? contact.phone : phoneEntries.first,
          ),
          icon: const Icon(Icons.auto_awesome_rounded),
          label: const Text('Follow Up'),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 360,
            backgroundColor: AppTheme.background(context),
            flexibleSpace: FlexibleSpaceBar(
              background: _Header(contact: contact),
            ),
            actions: [
              IconButton(
                onPressed: () => _rescoreLead(contact),
                icon: const Icon(Icons.auto_graph_rounded),
              ),
              IconButton(
                onPressed:
                    _isDeletingContact ? null : () => _deleteContact(contact),
                icon: _isDeletingContact
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    : const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LeadScoreBanner(contact: contact),
                  const SizedBox(height: 20),
                  _SectionCard(
                    title: 'Quick Actions',
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (var index = 0;
                            index < phoneEntries.length;
                            index++)
                          _ActionChip(
                            icon: index == 0
                                ? Icons.phone_rounded
                                : Icons.phone_in_talk_rounded,
                            label:
                                index == 0 ? 'Call Primary' : 'Call Alternate',
                            onTap: () => _launchUri(
                              Uri.parse('tel:${phoneEntries[index]}'),
                            ),
                          ),
                        for (var index = 0;
                            index < phoneEntries.length;
                            index++)
                          _ActionChip(
                            icon: Icons.chat_rounded,
                            label: index == 0 ? 'WhatsApp' : 'WhatsApp Alt',
                            onTap: () => _launchUri(_whatsAppUri(
                              phoneEntries[index],
                            )),
                          ),
                        if (contact.email.isNotEmpty)
                          _ActionChip(
                            icon: Icons.mail_rounded,
                            label: 'Email',
                            onTap: () => _launchUri(
                                Uri.parse('mailto:${contact.email}')),
                          ),
                        if (contact.linkedin.isNotEmpty)
                          _ActionChip(
                            icon: Icons.business_center_rounded,
                            label: 'LinkedIn',
                            onTap: () =>
                                _launchUri(Uri.parse(contact.linkedin)),
                          ),
                        if (contact.website.isNotEmpty)
                          _ActionChip(
                            icon: Icons.language_rounded,
                            label: 'Website',
                            onTap: () => _launchUri(Uri.parse(contact.website)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Contact Info',
                    child: Column(
                      children: [
                        if (phoneEntries.isEmpty)
                          const _ContactInfoRow(
                            label: 'Phone',
                            value: 'No phone number added',
                          ),
                        for (var index = 0;
                            index < phoneEntries.length;
                            index++)
                          _ContactInfoRow(
                            label: index == 0
                                ? 'Primary Mobile'
                                : 'Alternate Mobile',
                            value: phoneEntries[index],
                          ),
                        _ContactInfoRow(
                          label: 'Email',
                          value: contact.email.trim().isEmpty
                              ? 'No email added'
                              : contact.email.trim(),
                        ),
                        if (contact.website.trim().isNotEmpty)
                          _ContactInfoRow(
                            label: 'Website',
                            value: contact.website.trim(),
                          ),
                        if (contact.linkedin.trim().isNotEmpty)
                          _ContactInfoRow(
                            label: 'LinkedIn',
                            value: contact.linkedin.trim(),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Notes & Reminders',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _tagsController,
                          decoration: const InputDecoration(
                            labelText: 'Labels',
                            hintText: 'client, founder, partner',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          minLines: 4,
                          maxLines: 6,
                          decoration: const InputDecoration(
                            labelText: 'Conversation Notes',
                            hintText:
                                'Add key points, next steps, or anything worth remembering.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _pickReminder,
                                icon: const Icon(Icons.alarm_rounded),
                                label: Text(
                                  _reminderAt == null
                                      ? 'Set Reminder'
                                      : '${_reminderAt!.day}/${_reminderAt!.month} ${_reminderAt!.hour.toString().padLeft(2, '0')}:${_reminderAt!.minute.toString().padLeft(2, '0')}',
                                ),
                              ),
                            ),
                            if (_reminderAt != null) ...[
                              const SizedBox(width: 10),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _reminderAt = null),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _isSavingDetails
                                ? null
                                : () => _saveLeadDetails(contact),
                            child: Text(
                              _isSavingDetails ? 'Saving...' : 'Save Updates',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Voice Notes',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: _isListening ? 'Stop recording' : 'Record',
                          onPressed: _isTranslatingVoice
                              ? null
                              : () => _toggleVoiceNote(contact),
                          icon: Icon(
                            _isListening
                                ? Icons.stop_circle_rounded
                                : Icons.mic_rounded,
                            color: _isListening
                                ? AppTheme.accent
                                : AppTheme.secondary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Record and translate',
                          onPressed: _isListening || _isTranslatingVoice
                              ? null
                              : () => _toggleVoiceNote(
                                    contact,
                                    translate: true,
                                  ),
                          icon: _isTranslatingVoice
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : const Icon(Icons.translate_rounded),
                          color: AppTheme.primary,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_isListening || _isTranslatingVoice) ...[
                          LinearProgressIndicator(
                            color: _isTranslatingVoice
                                ? AppTheme.primary
                                : AppTheme.secondary,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (contact.voiceTranscripts.isEmpty)
                          Text(
                            'Tap the mic to record, or use translate to save the note in English.',
                            style: TextStyle(color: AppTheme.textSoft(context)),
                          )
                        else
                          Column(
                            children: contact.voiceTranscripts
                                .map((item) => _TranscriptTile(text: item))
                                .toList(),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Uri _whatsAppUri(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  return Uri.parse('https://wa.me/$digits');
}

class _Header extends StatelessWidget {
  const _Header({required this.contact});

  final ContactModel contact;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = hasReadableLocalFile(contact.profilePhotoPath);
    final avatarImage = localFileImageProvider(contact.profilePhotoPath);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasPhoto)
          buildLocalFileImage(
            path: contact.profilePhotoPath,
            fit: BoxFit.cover,
            fallback: Container(color: const Color(0xFF0F172A)),
          )
        else
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  Color(0xFF0F172A),
                  Color(0xFF0F766E),
                  Color(0xFF2563EB)
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.transparent,
                Colors.black.withOpacity(0.22),
                AppTheme.background(context),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 120, 20, 24),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white.withOpacity(0.18),
                  backgroundImage: avatarImage,
                  child: avatarImage == null
                      ? Text(
                          contact.name.isEmpty
                              ? '?'
                              : contact.name[0].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 10),
                Text(
                  contact.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${contact.role} @ ${contact.company}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LeadScoreBanner extends StatelessWidget {
  const _LeadScoreBanner({required this.contact});

  final ContactModel contact;

  @override
  Widget build(BuildContext context) {
    final color = switch (contact.leadScore) {
      LeadScore.high => const Color(0xFF10B981),
      LeadScore.medium => const Color(0xFFF59E0B),
      LeadScore.low => const Color(0xFF64748B),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const Icon(Icons.insights_rounded, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${contact.leadScore.label} priority lead',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: AppTheme.textStrong(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  contact.leadSummary.isEmpty
                      ? 'AI scoring will update as more context is added.'
                      : contact.leadSummary,
                  style:
                      TextStyle(color: AppTheme.textSoft(context), height: 1.4),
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
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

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
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: AppTheme.textStrong(context),
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: AppTheme.primary),
      label: Text(label),
      onPressed: onTap,
    );
  }
}

class _ContactInfoRow extends StatelessWidget {
  const _ContactInfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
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
              style: TextStyle(
                color: AppTheme.textStrong(context),
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TranscriptTile extends StatelessWidget {
  const _TranscriptTile({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final translated = _TranslatedTranscript.from(text);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.elevatedSurface(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.mic_rounded, color: AppTheme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: translated == null
                ? Text(
                    text,
                    style: TextStyle(
                      color: AppTheme.textStrong(context),
                      height: 1.4,
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TranscriptLabel(
                        label: 'Original',
                        text: translated.original,
                      ),
                      const SizedBox(height: 10),
                      _TranscriptLabel(
                        label: 'English',
                        text: translated.english,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TranscriptLabel extends StatelessWidget {
  const _TranscriptLabel({
    required this.label,
    required this.text,
  });

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppTheme.textSoft(context),
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          text,
          style: TextStyle(
            color: AppTheme.textStrong(context),
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _TranslatedTranscript {
  const _TranslatedTranscript({
    required this.original,
    required this.english,
  });

  final String original;
  final String english;

  static _TranslatedTranscript? from(String text) {
    const originalPrefix = 'Original: ';
    const englishPrefix = '\nEnglish: ';
    if (!text.startsWith(originalPrefix) || !text.contains(englishPrefix)) {
      return null;
    }

    final splitIndex = text.indexOf(englishPrefix);
    final original = text.substring(originalPrefix.length, splitIndex).trim();
    final english = text.substring(splitIndex + englishPrefix.length).trim();
    if (original.isEmpty || english.isEmpty) {
      return null;
    }

    return _TranslatedTranscript(original: original, english: english);
  }
}
