import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

abstract class ICardRepository {
  Future<UserModel?> getMyCard(String userId);

  Future<List<UserModel>> getMyCards(String userId);

  Stream<List<UserModel>> watchMyCards(String userId);

  Future<UserModel?> getCardByUserId(String userId);

  Future<UserModel?> getCardById(String cardId);

  Future<void> saveCard(UserModel card);

  Future<void> deleteCard(String cardId);
}

class InMemoryCardRepository implements ICardRepository {
  final Map<String, List<UserModel>> _cardsByOwner =
      <String, List<UserModel>>{};
  final Map<String, StreamController<List<UserModel>>> _controllers =
      <String, StreamController<List<UserModel>>>{};

  @override
  Future<UserModel?> getMyCard(String userId) async {
    final cards = _cardsByOwner[userId];
    if (cards == null || cards.isEmpty) {
      return null;
    }
    return cards.first;
  }

  @override
  Future<List<UserModel>> getMyCards(String userId) async {
    return List<UserModel>.from(_cardsByOwner[userId] ?? const <UserModel>[]);
  }

  @override
  Stream<List<UserModel>> watchMyCards(String userId) {
    final controller = _controllers.putIfAbsent(
      userId,
      () => StreamController<List<UserModel>>.broadcast(),
    );
    controller.add(
        List<UserModel>.from(_cardsByOwner[userId] ?? const <UserModel>[]));
    return controller.stream;
  }

  @override
  Future<UserModel?> getCardByUserId(String userId) async {
    final cards = _cardsByOwner[userId];
    if (cards == null || cards.isEmpty) {
      return null;
    }
    return cards.first;
  }

  @override
  Future<UserModel?> getCardById(String cardId) async {
    final ownerId = _ownerIdFor(cardId);
    final cards = _cardsByOwner[ownerId];
    if (cards == null || cards.isEmpty) {
      return null;
    }
    for (final card in cards) {
      if (card.id == cardId) {
        return card;
      }
    }
    return null;
  }

  @override
  Future<void> saveCard(UserModel card) async {
    final ownerId = _ownerIdFor(card.id);
    final cards =
        List<UserModel>.from(_cardsByOwner[ownerId] ?? const <UserModel>[]);
    final index = cards.indexWhere((item) => item.id == card.id);
    if (index == -1) {
      cards.add(card);
    } else {
      cards[index] = card;
    }
    _cardsByOwner[ownerId] = _sortCards(cards, ownerId);
    _controllers
        .putIfAbsent(
          ownerId,
          () => StreamController<List<UserModel>>.broadcast(),
        )
        .add(List<UserModel>.from(_cardsByOwner[ownerId]!));
  }

  @override
  Future<void> deleteCard(String cardId) async {
    final ownerId = _ownerIdFor(cardId);
    final cards =
        List<UserModel>.from(_cardsByOwner[ownerId] ?? const <UserModel>[]);
    cards.removeWhere((item) => item.id == cardId);
    _cardsByOwner[ownerId] = _sortCards(cards, ownerId);
    _controllers
        .putIfAbsent(
          ownerId,
          () => StreamController<List<UserModel>>.broadcast(),
        )
        .add(List<UserModel>.from(_cardsByOwner[ownerId]!));
  }

  String _ownerIdFor(String cardId) {
    final variantIndex = cardId.indexOf('_card_');
    if (variantIndex == -1) {
      return cardId;
    }
    return cardId.substring(0, variantIndex);
  }
}

class FirebaseCardRepository implements ICardRepository {
  FirebaseCardRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final Map<String, List<UserModel>> _cachedCardsByOwner =
      <String, List<UserModel>>{};
  final Map<String, StreamController<List<UserModel>>> _controllers =
      <String, StreamController<List<UserModel>>>{};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _subscriptions =
      <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};

  CollectionReference<Map<String, dynamic>> _cardsCollection(String uid) {
    return _firestore.collection('users').doc(uid).collection('cards');
  }

  String? get _currentUid => _auth.currentUser?.uid;

  @override
  Future<UserModel?> getMyCard(String userId) async {
    final cards = await getMyCards(userId);
    if (cards.isEmpty) {
      return null;
    }
    return cards.first;
  }

  @override
  Future<List<UserModel>> getMyCards(String userId) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      return _cachedCards(userId);
    }

    try {
      final snapshot = await _cardsCollection(uid).get();
      if (snapshot.docs.isNotEmpty) {
        final cards = _sortCards(
          snapshot.docs.map((doc) => UserModel.fromJson(doc.data())).toList(),
          userId,
        );
        _cacheCards(userId, cards);
        return cards;
      }

      final userDoc = await _firestore.collection('users').doc(uid).get();
      final json = userDoc.data();
      if (json == null) {
        return _cachedCards(userId);
      }
      final cards = <UserModel>[UserModel.fromJson(json)];
      _cacheCards(userId, cards);
      return cards;
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return _cachedCards(userId);
      }
      rethrow;
    }
  }

  @override
  Stream<List<UserModel>> watchMyCards(String userId) {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      return Stream<List<UserModel>>.value(_cachedCards(userId));
    }

    final controller = _controllers.putIfAbsent(
      userId,
      () => StreamController<List<UserModel>>.broadcast(),
    );

    controller.add(_cachedCards(userId));

    _subscriptions.putIfAbsent(
      userId,
      () => _cardsCollection(uid).snapshots().listen(
        (snapshot) async {
          if (snapshot.docs.isNotEmpty) {
            final cards = _sortCards(
              snapshot.docs
                  .map((doc) => UserModel.fromJson(doc.data()))
                  .toList(),
              userId,
            );
            _cacheCards(userId, cards);
            return;
          }

          final cards = await getMyCards(userId);
          _cacheCards(userId, cards);
        },
        onError: (Object error) {
          if (_isRecoverableSyncError(error)) {
            controller.add(_cachedCards(userId));
            return;
          }
          controller.addError(error);
        },
      ),
    );

    return controller.stream;
  }

  @override
  Future<UserModel?> getCardByUserId(String userId) async {
    try {
      final primaryCardDoc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('cards')
          .doc(userId)
          .get();
      if (primaryCardDoc.exists && primaryCardDoc.data() != null) {
        final card = UserModel.fromJson(primaryCardDoc.data()!);
        _cacheCards(userId, <UserModel>[card]);
        return card;
      }

      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists && userDoc.data() != null) {
        final card = UserModel.fromJson(userDoc.data()!);
        _cacheCards(userId, <UserModel>[card]);
        return card;
      }
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        final cached = _cachedCards(userId);
        if (cached.isNotEmpty) {
          return cached.first;
        }
        return null;
      }
      rethrow;
    }
    return null;
  }

  @override
  Future<UserModel?> getCardById(String cardId) async {
    final ownerId = _ownerIdFor(cardId);
    final cachedOwnerCards = _cachedCards(ownerId);
    for (final card in cachedOwnerCards) {
      if (card.id == cardId) {
        return card;
      }
    }

    try {
      final cardDoc = await _firestore
          .collection('users')
          .doc(ownerId)
          .collection('cards')
          .doc(cardId)
          .get();
      if (cardDoc.exists && cardDoc.data() != null) {
        final card = UserModel.fromJson(cardDoc.data()!);
        _cacheCard(ownerId, card);
        return card;
      }

      if (cardId == ownerId) {
        final userDoc = await _firestore.collection('users').doc(ownerId).get();
        if (userDoc.exists && userDoc.data() != null) {
          final card = UserModel.fromJson(userDoc.data()!);
          _cacheCard(ownerId, card);
          return card;
        }
      }
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        for (final card in cachedOwnerCards) {
          if (card.id == cardId) {
            return card;
          }
        }
        return null;
      }
      rethrow;
    }

    return null;
  }

  @override
  Future<void> saveCard(UserModel card) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      throw Exception('Please login again to sync your digital card.');
    }

    final ownerId = _ownerIdFor(card.id);
    _cacheCard(ownerId, card);

    try {
      await _cardsCollection(uid).doc(card.id).set(card.toJson());

      if (card.id == uid) {
        await _firestore.collection('users').doc(uid).set(
              card.toJson(),
              SetOptions(merge: true),
            );
      }
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteCard(String cardId) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      throw Exception('Please login again to manage your digital cards.');
    }

    final ownerId = _ownerIdFor(cardId);
    final cards = _cachedCards(ownerId)
      ..removeWhere((item) => item.id == cardId);
    _cacheCards(ownerId, cards);

    try {
      await _cardsCollection(uid).doc(cardId).delete();
    } catch (error) {
      if (_isRecoverableSyncError(error)) {
        return;
      }
      rethrow;
    }
  }

  List<UserModel> _cachedCards(String ownerId) {
    return List<UserModel>.from(
      _cachedCardsByOwner[ownerId] ?? const <UserModel>[],
    );
  }

  void _cacheCard(String ownerId, UserModel card) {
    final cards = _cachedCards(ownerId);
    final index = cards.indexWhere((item) => item.id == card.id);
    if (index == -1) {
      cards.add(card);
    } else {
      cards[index] = card;
    }
    _cacheCards(ownerId, cards);
  }

  void _cacheCards(String ownerId, List<UserModel> cards) {
    final ordered = _sortCards(cards, ownerId);
    _cachedCardsByOwner[ownerId] = ordered;
    _controllers[ownerId]?.add(List<UserModel>.from(ordered));
  }
}

String _ownerIdFor(String cardId) {
  final variantIndex = cardId.indexOf('_card_');
  if (variantIndex == -1) {
    return cardId;
  }
  return cardId.substring(0, variantIndex);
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
      message
          .contains('failed to get document because the client is offline') ||
      message.contains('timed out') ||
      message.contains('unavailable');
}

List<UserModel> _sortCards(List<UserModel> cards, String ownerId) {
  final ordered = List<UserModel>.from(cards)
    ..sort((a, b) {
      if (a.id == ownerId && b.id != ownerId) {
        return -1;
      }
      if (b.id == ownerId && a.id != ownerId) {
        return 1;
      }
      final aName = a.name.trim();
      final bName = b.name.trim();
      if (aName.isEmpty && bName.isNotEmpty) {
        return 1;
      }
      if (bName.isEmpty && aName.isNotEmpty) {
        return -1;
      }
      return aName.toLowerCase().compareTo(bName.toLowerCase());
    });
  return ordered;
}
