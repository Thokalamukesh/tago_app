import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/follow_up_template.dart';
import '../../providers/contact_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';

class MessagePreviewScreen extends StatefulWidget {
  const MessagePreviewScreen({
    super.key,
    required this.contactId,
    required this.templateType,
    required this.contactName,
    this.emailAddress = '',
    this.phoneNumber = '',
  });

  final String contactId;
  final FollowUpTemplateType templateType;
  final String contactName;
  final String emailAddress;
  final String phoneNumber;

  @override
  State<MessagePreviewScreen> createState() => _MessagePreviewScreenState();
}

class _MessagePreviewScreenState extends State<MessagePreviewScreen> {
  late final TextEditingController _messageController;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController(
      text: widget.templateType.buildMessage(name: widget.contactName),
    );
    if (widget.templateType.aiContext != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _generateDraft();
      });
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _launchUri(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Uri _buildMailUri() {
    const subject = 'Following up from our conversation';
    final body = _messageController.text.trim();
    return Uri.parse(
      'mailto:${widget.emailAddress}'
      '?subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}',
    );
  }

  Uri _buildWhatsAppUri() {
    final body = _messageController.text.trim();
    final phoneDigits = widget.phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final base =
        phoneDigits.isEmpty ? 'https://wa.me/' : 'https://wa.me/$phoneDigits';
    return Uri.parse('$base?text=${Uri.encodeComponent(body)}');
  }

  Future<void> _sendEmail() async {
    if (widget.emailAddress.trim().isEmpty) {
      _showSnackBar('No email available for this contact.');
      return;
    }
    await _launchUri(_buildMailUri());
  }

  Future<void> _sendWhatsApp() async {
    await _launchUri(_buildWhatsAppUri());
  }

  Future<void> _copyMessage() async {
    await Clipboard.setData(
        ClipboardData(text: _messageController.text.trim()));
    _showSnackBar('Message copied.');
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _generateDraft() async {
    final aiContext = widget.templateType.aiContext;
    if (aiContext == null) {
      return;
    }

    setState(() => _isGenerating = true);
    try {
      final draft = await context.read<ContactProvider>().generateFollowUp(
            contactId: widget.contactId,
            context: aiContext,
          );
      if (!mounted) {
        return;
      }
      _messageController.text = draft;
    } catch (_) {
      if (!mounted) {
        return;
      }
      _messageController.text =
          widget.templateType.buildMessage(name: widget.contactName);
      _showSnackBar('Using saved follow-up template for this draft.');
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        title: const Text('Message Preview'),
        actions: [
          if (widget.templateType.aiContext != null)
            IconButton(
              onPressed: _isGenerating ? null : _generateDraft,
              icon: const Icon(Icons.auto_awesome_rounded),
              tooltip: 'Regenerate draft',
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.panel(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppTheme.outline(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.templateType.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textStrong(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.templateType.aiContext == null
                        ? 'Start from scratch and edit the message before sending it.'
                        : 'AI created a draft for this follow-up. You can edit it before sending.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSoft(context),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isGenerating) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: AppTheme.elevatedSurface(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.outline(context)),
                      ),
                      child: const AiSparkLoading(
                        label: 'Creating your AI follow-up',
                        size: 22,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextField(
                    controller: _messageController,
                    minLines: 6,
                    maxLines: 10,
                    decoration: InputDecoration(
                      labelText: 'Message',
                      alignLabelWithHint: true,
                      suffixIcon: widget.templateType.aiContext == null
                          ? null
                          : IconButton(
                              onPressed: _isGenerating ? null : _generateDraft,
                              icon: const Icon(Icons.refresh_rounded),
                              tooltip: 'Refresh AI draft',
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _PreviewActionButton(
              icon: Icons.email_rounded,
              iconColor: const Color(0xFF2563EB),
              iconBackground: const Color(0xFFE0ECFF),
              label: 'Send via Email',
              subtitle: widget.emailAddress.trim().isEmpty
                  ? 'No email added for this contact'
                  : widget.emailAddress.trim(),
              onTap: _sendEmail,
            ),
            const SizedBox(height: 12),
            _PreviewActionButton(
              icon: Icons.chat_rounded,
              iconColor: const Color(0xFF16A34A),
              iconBackground: const Color(0xFFDCFCE7),
              label: 'Send via WhatsApp',
              subtitle: widget.phoneNumber.trim().isEmpty
                  ? 'Open WhatsApp and choose a contact'
                  : widget.phoneNumber.trim(),
              onTap: _sendWhatsApp,
            ),
            const SizedBox(height: 12),
            _PreviewActionButton(
              icon: Icons.copy_rounded,
              iconColor: const Color(0xFF7C3AED),
              iconBackground: const Color(0xFFF3E8FF),
              label: 'Copy Message',
              subtitle: 'Copy this draft to share anywhere',
              onTap: _copyMessage,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewActionButton extends StatelessWidget {
  const _PreviewActionButton({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
          side: BorderSide(color: Theme.of(context).colorScheme.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textStrong(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSoft(context),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
