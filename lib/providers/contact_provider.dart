import 'dart:async';

import 'package:flutter/material.dart';

import '../models/contact_model.dart';
import '../models/lead_score.dart';
import '../repositories/card_repository.dart';
import '../repositories/contact_repository.dart';
import '../services/ai_service.dart';
import '../services/notification_service.dart';
import '../services/qr_service.dart';

class ContactProvider extends ChangeNotifier {
  ContactProvider({
    required IContactRepository contactRepository,
    required ICardRepository cardRepository,
    required QrService qrService,
    required NotificationService notificationService,
    required AiService aiService,
  })  : _contactRepository = contactRepository,
        _cardRepository = cardRepository,
        _qrService = qrService,
        _notificationService = notificationService,
        _aiService = aiService;

  final IContactRepository _contactRepository;
  final ICardRepository _cardRepository;
  final QrService _qrService;
  final NotificationService _notificationService;
  final AiService _aiService;

  List<ContactModel> _contacts = <ContactModel>[];
  StreamSubscription<List<ContactModel>>? _contactsSubscription;
  String _searchQuery = '';
  LeadScore? _leadFilter;
  String? _tagFilter;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isDisposed = false;

  List<ContactModel> get contacts => List<ContactModel>.unmodifiable(_contacts);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  LeadScore? get leadFilter => _leadFilter;
  String? get tagFilter => _tagFilter;

  List<String> get availableTags {
    final tags = <String>{};
    for (final contact in _contacts) {
      tags.addAll(contact.tags);
    }
    final ordered = tags.toList()..sort();
    return ordered;
  }

  List<ContactModel> get filteredContacts {
    Iterable<ContactModel> result = _contacts;

    if (_searchQuery.trim().isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      result = result.where((contact) => contact.searchBlob.contains(query));
    }

    if (_leadFilter != null) {
      result = result.where((contact) => contact.leadScore == _leadFilter);
    }

    if (_tagFilter != null && _tagFilter!.trim().isNotEmpty) {
      result = result.where((contact) => contact.tags.contains(_tagFilter));
    }

    return result.toList(growable: false);
  }

  List<ContactModel> get recentContacts {
    final sorted = List<ContactModel>.from(_contacts)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sorted.take(5).toList(growable: false);
  }

  List<ContactModel> get upcomingReminders {
    final now = DateTime.now();
    final reminders = _contacts
        .where((contact) => contact.reminderAt != null)
        .where((contact) => contact.reminderAt!.isAfter(now))
        .toList(growable: false)
      ..sort((a, b) => a.reminderAt!.compareTo(b.reminderAt!));
    return reminders.take(4).toList(growable: false);
  }

  int get highLeadCount =>
      _contacts.where((contact) => contact.leadScore == LeadScore.high).length;

  Future<void> loadContacts() async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    await _contactsSubscription?.cancel();
    _contactsSubscription = _contactRepository.watchContacts().listen(
      (contacts) {
        _contacts = _mergeContacts(contacts, _contacts);
        _syncReminderNotifications(_contacts);
        _errorMessage = null;
        _notifySafely();
      },
      onError: (Object error) {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _notifySafely();
      },
    );

    try {
      final contacts = await _contactRepository.getContacts();
      _contacts = _mergeContacts(contacts, _contacts);
      await _notificationService.syncScheduledReminders(_contacts);
    } catch (error) {
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  void setSearchQuery(String value) {
    _searchQuery = value;
    _notifySafely();
  }

  void setLeadFilter(LeadScore? score) {
    _leadFilter = score;
    _notifySafely();
  }

  void setTagFilter(String? tag) {
    _tagFilter = tag?.trim().isEmpty ?? true ? null : tag?.trim();
    _notifySafely();
  }

  ContactModel? getById(String id) {
    for (final contact in _contacts) {
      if (contact.id == id) {
        return contact;
      }
    }
    return null;
  }

  Future<void> upsertContact(
    ContactModel contact, {
    bool enrichLeadInsights = true,
  }) async {
    final savedContact =
        enrichLeadInsights ? await _enrichLeadInsights(contact) : contact;
    await _contactRepository.upsertContact(savedContact);
    _upsertContactInMemory(savedContact);
    await _notificationService.syncScheduledReminders(_contacts);
  }

  Future<ContactModel?> addFromQrPayload(String payload) async {
    _errorMessage = null;
    _notifySafely();

    final embeddedUser = _qrService.parseUserFromPayload(payload);
    if (embeddedUser != null) {
      final existing =
          await _contactRepository.findBySourceUserId(embeddedUser.id);
      final now = DateTime.now();

      final contactFromPayload = ContactModel.fromUserCard(embeddedUser);
      final contact = existing == null
          ? contactFromPayload
          : existing.copyWith(
              name: contactFromPayload.name,
              company: contactFromPayload.company,
              role: contactFromPayload.role,
              phone: contactFromPayload.phone,
              email: contactFromPayload.email,
              website: contactFromPayload.website,
              linkedin: contactFromPayload.linkedin,
              profilePhotoPath: contactFromPayload.profilePhotoPath,
              sourceUserId: embeddedUser.id,
              updatedAt: now,
            );

      final enriched = await _enrichLeadInsights(contact);
      await _contactRepository.upsertContact(enriched);
      _upsertContactInMemory(enriched);
      return enriched;
    }

    final cardId = _qrService.parseCardId(payload);
    final userId = _qrService.parseUserId(payload);
    if ((cardId == null || cardId.isEmpty) &&
        (userId == null || userId.isEmpty)) {
      _errorMessage = 'Invalid QR code';
      _notifySafely();
      return null;
    }

    final sourceId = cardId ?? userId!;
    final existing = await _contactRepository.findBySourceUserId(sourceId);
    if (existing != null) {
      _errorMessage = null;
      _notifySafely();
      return existing;
    }

    final card = cardId != null
        ? await _cardRepository.getCardById(cardId)
        : await _cardRepository.getCardByUserId(userId!);
    if (card == null) {
      _errorMessage = 'This QR code does not contain a valid card.';
      _notifySafely();
      return null;
    }

    final contact = ContactModel.fromUserCard(card);

    final enriched = await _enrichLeadInsights(contact);
    await _contactRepository.upsertContact(enriched);
    _upsertContactInMemory(enriched);
    _errorMessage = null;
    _notifySafely();
    return enriched;
  }

  Future<void> updateNote({
    required String contactId,
    required String note,
  }) async {
    final existing = getById(contactId);
    if (existing == null) {
      return;
    }

    await upsertContact(
      existing.copyWith(
        note: note,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> updateMetadata({
    required String contactId,
    required List<String> tags,
    required String note,
    DateTime? reminderAt,
    String reminderLabel = '',
    bool clearReminder = false,
  }) async {
    final existing = getById(contactId);
    if (existing == null) {
      return;
    }

    await upsertContact(
      existing.copyWith(
        tags: tags,
        note: note,
        reminderAt: reminderAt,
        clearReminderAt: clearReminder,
        reminderLabel: reminderLabel,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> addVoiceTranscript({
    required String contactId,
    required String transcript,
  }) async {
    final existing = getById(contactId);
    if (existing == null || transcript.trim().isEmpty) {
      return;
    }

    final notes = List<String>.from(existing.voiceTranscripts)
      ..insert(0, transcript.trim());

    await upsertContact(
      existing.copyWith(
        voiceTranscripts: notes,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteContact(String contactId) async {
    await _contactRepository.deleteContact(contactId);
    _contacts = _contacts
        .where((contact) => contact.id != contactId)
        .toList(growable: false);
    await _notificationService.cancelReminder(contactId);
    _notifySafely();
  }

  Future<String> generateFollowUp({
    required String contactId,
    String? context,
  }) async {
    final contact = getById(contactId);
    if (contact == null) {
      throw Exception('Contact not found');
    }

    return _aiService.generateFollowUp(
      contact: contact,
      meetingContext: context,
    );
  }

  Future<LeadScoreResult> rescoreContact(String contactId) async {
    final contact = getById(contactId);
    if (contact == null) {
      throw Exception('Contact not found');
    }

    final scored = _aiService.scoreLead(contact);
    await upsertContact(
      contact.copyWith(
        leadScore: scored.score,
        leadSummary: scored.summary,
        updatedAt: DateTime.now(),
      ),
    );
    return scored;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _contactsSubscription?.cancel();
    super.dispose();
  }

  void clear() {
    _contactsSubscription?.cancel();
    _contactsSubscription = null;
    _contacts = <ContactModel>[];
    _syncReminderNotifications(_contacts);
    _searchQuery = '';
    _leadFilter = null;
    _tagFilter = null;
    _errorMessage = null;
    _notifySafely();
  }

  Future<ContactModel> _enrichLeadInsights(ContactModel contact) async {
    final scored = _aiService.scoreLead(contact);
    return contact.copyWith(
      leadScore: scored.score,
      leadSummary: scored.summary,
    );
  }

  void _upsertContactInMemory(ContactModel contact) {
    _contacts = _mergeContacts(<ContactModel>[contact], _contacts);
    _errorMessage = null;
    _notifySafely();
  }

  void _syncReminderNotifications(List<ContactModel> contacts) {
    _notificationService.syncScheduledReminders(contacts);
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  List<ContactModel> _mergeContacts(
    Iterable<ContactModel> remoteContacts,
    Iterable<ContactModel> localContacts,
  ) {
    final merged = <String, ContactModel>{};

    for (final contact in localContacts) {
      merged[contact.id] = contact;
    }

    for (final contact in remoteContacts) {
      final current = merged[contact.id];
      if (current == null || contact.updatedAt.isAfter(current.updatedAt)) {
        merged[contact.id] = contact;
      }
    }

    final ordered = merged.values.toList(growable: false)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return ordered;
  }
}
