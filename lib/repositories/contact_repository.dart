import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/contact_model.dart';
import '../models/lead_score.dart';

abstract class IContactRepository {
  Stream<List<ContactModel>> watchContacts();

  Future<List<ContactModel>> getContacts();

  Future<ContactModel?> getContactById(String contactId);

  Future<ContactModel?> findBySourceUserId(String userId);

  Future<void> upsertContact(ContactModel contact);

  Future<void> deleteContact(String contactId);
}

class InMemoryContactRepository implements IContactRepository {
  final List<ContactModel> _contacts = <ContactModel>[];
  final StreamController<List<ContactModel>> _controller =
      StreamController<List<ContactModel>>.broadcast();

  InMemoryContactRepository() {
    _emit();
  }

  @override
  Stream<List<ContactModel>> watchContacts() => _controller.stream;

  @override
  Future<List<ContactModel>> getContacts() async {
    final copy = List<ContactModel>.from(_contacts);
    copy.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return copy;
  }

  @override
  Future<ContactModel?> getContactById(String contactId) async {
    for (final contact in _contacts) {
      if (contact.id == contactId) {
        return contact;
      }
    }
    return null;
  }

  @override
  Future<ContactModel?> findBySourceUserId(String userId) async {
    for (final contact in _contacts) {
      if (contact.sourceUserId == userId) {
        return contact;
      }
    }
    return null;
  }

  @override
  Future<void> upsertContact(ContactModel contact) async {
    final index = _contacts.indexWhere((item) => item.id == contact.id);
    if (index == -1) {
      _contacts.add(contact);
    } else {
      _contacts[index] = contact;
    }
    _emit();
  }

  @override
  Future<void> deleteContact(String contactId) async {
    _contacts.removeWhere((item) => item.id == contactId);
    _emit();
  }

  void _emit() {
    final copy = List<ContactModel>.from(_contacts)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _controller.add(copy);
  }
}

class FirebaseContactRepository implements IContactRepository {
  FirebaseContactRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final StreamController<List<ContactModel>> _controller =
      StreamController<List<ContactModel>>.broadcast();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  List<ContactModel> _cachedContacts = <ContactModel>[];

  CollectionReference<Map<String, dynamic>> _contactsCollection(String uid) {
    return _firestore.collection('users').doc(uid).collection('contacts');
  }

  String? get _currentUid => _auth.currentUser?.uid;

  @override
  Stream<List<ContactModel>> watchContacts() {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      return Stream<List<ContactModel>>.value(_cachedContactList);
    }

    _controller.add(_cachedContactList);

    _subscription ??= _contactsCollection(uid)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .listen(
      (snapshot) {
        _cacheContacts(snapshot.docs.map(_fromDoc).toList(growable: false));
      },
      onError: (Object error) {
        if (_isRecoverableSyncError(error)) {
          _controller.add(_cachedContactList);
          return;
        }
        _controller.addError(error);
      },
    );

    return _controller.stream;
  }

  @override
  Future<List<ContactModel>> getContacts() async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      return _cachedContactList;
    }

    try {
      final snapshot = await _contactsCollection(uid)
          .orderBy('updatedAt', descending: true)
          .get();
      final contacts = snapshot.docs.map(_fromDoc).toList(growable: false);
      _cacheContacts(contacts);
      return contacts;
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return _cachedContactList;
      }
      rethrow;
    }
  }

  @override
  Future<ContactModel?> getContactById(String contactId) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      return _cachedContactById(contactId);
    }

    try {
      final doc = await _contactsCollection(uid).doc(contactId).get();
      if (!doc.exists || doc.data() == null) {
        return _cachedContactById(contactId);
      }
      final contact = _fromDoc(doc);
      _cacheContact(contact);
      return contact;
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return _cachedContactById(contactId);
      }
      rethrow;
    }
  }

  @override
  Future<ContactModel?> findBySourceUserId(String userId) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      return _cachedContactBySourceUserId(userId);
    }

    try {
      final snapshot = await _contactsCollection(uid)
          .where('sourceUserId', isEqualTo: userId)
          .limit(1)
          .get();
      if (snapshot.docs.isEmpty) {
        return _cachedContactBySourceUserId(userId);
      }
      final contact = _fromDoc(snapshot.docs.first);
      _cacheContact(contact);
      return contact;
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return _cachedContactBySourceUserId(userId);
      }
      rethrow;
    }
  }

  @override
  Future<void> upsertContact(ContactModel contact) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      throw Exception('Please login again to sync contacts.');
    }

    _cacheContact(contact);

    try {
      await _contactsCollection(uid).doc(contact.id).set(_toMap(contact));
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteContact(String contactId) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      throw Exception('Please login again to sync contacts.');
    }

    _cacheDelete(contactId);

    try {
      await _contactsCollection(uid).doc(contactId).delete();
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return;
      }
      rethrow;
    }
  }

  List<ContactModel> get _cachedContactList =>
      List<ContactModel>.from(_cachedContacts);

  ContactModel? _cachedContactById(String contactId) {
    for (final contact in _cachedContacts) {
      if (contact.id == contactId) {
        return contact;
      }
    }
    return null;
  }

  ContactModel? _cachedContactBySourceUserId(String userId) {
    for (final contact in _cachedContacts) {
      if (contact.sourceUserId == userId) {
        return contact;
      }
    }
    return null;
  }

  void _cacheContact(ContactModel contact) {
    final contacts = _cachedContactList;
    final index = contacts.indexWhere((item) => item.id == contact.id);
    if (index == -1) {
      contacts.add(contact);
    } else {
      contacts[index] = contact;
    }
    _cacheContacts(contacts);
  }

  void _cacheDelete(String contactId) {
    final contacts = _cachedContactList
        .where((contact) => contact.id != contactId)
        .toList(growable: false);
    _cacheContacts(contacts);
  }

  void _cacheContacts(List<ContactModel> contacts) {
    final ordered = List<ContactModel>.from(contacts)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _cachedContacts = ordered;
    _controller.add(_cachedContactList);
  }

  ContactModel _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final json = doc.data() ?? <String, dynamic>{};
    return ContactModel(
      id: _asString(json['id'], fallback: doc.id),
      name: _asString(json['name']),
      company: _asString(json['company']),
      role: _asString(json['role']),
      phone: _asString(json['phone']),
      phoneAlt: _asString(json['phoneAlt']),
      email: _asString(json['email']),
      website: _asString(json['website']),
      linkedin: _asString(json['linkedin']),
      instagram: _asString(json['instagram']),
      facebook: _asString(json['facebook']),
      profilePhotoPath: _asNullableString(json['profilePhotoPath']),
      sourceUserId: _asNullableString(json['sourceUserId']),
      note: _asString(json['note']),
      voiceTranscripts: _asStringList(json['voiceTranscripts']),
      tags: _asStringList(json['tags']),
      reminderAt: _asNullableDateTime(json['reminderAt']),
      reminderLabel: _asString(json['reminderLabel']),
      leadScore: LeadScore.fromStorage(_asNullableString(json['leadScore'])),
      leadSummary: _asString(json['leadSummary']),
      createdAt: _asDateTime(json['createdAt']),
      updatedAt: _asDateTime(json['updatedAt']),
    );
  }

  Map<String, dynamic> _toMap(ContactModel contact) {
    return <String, dynamic>{
      'id': contact.id,
      'name': contact.name,
      'company': contact.company,
      'role': contact.role,
      'phone': contact.phone,
      'phoneAlt': contact.phoneAlt,
      'email': contact.email,
      'website': contact.website,
      'linkedin': contact.linkedin,
      'instagram': contact.instagram,
      'facebook': contact.facebook,
      'profilePhotoPath': contact.profilePhotoPath,
      'sourceUserId': contact.sourceUserId,
      'note': contact.note,
      'voiceTranscripts': contact.voiceTranscripts,
      'tags': contact.tags,
      'reminderAt': contact.reminderAt == null
          ? null
          : Timestamp.fromDate(contact.reminderAt!),
      'reminderLabel': contact.reminderLabel,
      'leadScore': contact.leadScore.storageValue,
      'leadSummary': contact.leadSummary,
      'createdAt': Timestamp.fromDate(contact.createdAt),
      'updatedAt': Timestamp.fromDate(contact.updatedAt),
    };
  }

  String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) {
      return fallback;
    }
    return value.toString();
  }

  String? _asNullableString(dynamic value) {
    if (value == null) {
      return null;
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  List<String> _asStringList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList(growable: false);
    }
    return const <String>[];
  }

  DateTime _asDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  DateTime? _asNullableDateTime(dynamic value) {
    if (value == null) {
      return null;
    }
    return _asDateTime(value);
  }
}

bool _isRecoverableSyncError(Object error) {
  if (error is FirebaseException) {
    const recoverableCodes = <String>{
      'unavailable',
      'network-request-failed',
      'aborted',
      'deadline-exceeded',
    };
    if (recoverableCodes.contains(error.code)) {
      return true;
    }
  }

  final message = error.toString().toLowerCase();
  return message.contains('unable to resolve host') ||
      message.contains('unknownhostexception') ||
      message.contains('network is unreachable') ||
      message.contains('failed to get document because the client is offline') ||
      message.contains('timed out') ||
      message.contains('unavailable');
}
