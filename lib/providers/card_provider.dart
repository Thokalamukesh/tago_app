import 'dart:async';

import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../repositories/card_repository.dart';

class CardProvider extends ChangeNotifier {
  CardProvider(this._repository);

  final ICardRepository _repository;

  final List<UserModel> _myCards = <UserModel>[];
  StreamSubscription<List<UserModel>>? _cardsSubscription;
  String? _ownerUserId;
  int _activeCardIndex = 0;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isDisposed = false;

  UserModel? get myCard {
    if (_myCards.isEmpty) {
      return null;
    }
    final safeIndex = _activeCardIndex.clamp(0, _myCards.length - 1);
    return _myCards[safeIndex];
  }

  List<UserModel> get myCards => List<UserModel>.unmodifiable(_myCards);
  int get activeCardIndex => _activeCardIndex;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get ownerUserId => _ownerUserId;

  Future<void> loadCardForUser(UserModel user) async {
    _isLoading = true;
    _errorMessage = null;
    _ownerUserId = user.id;
    _notifySafely();

    await _cardsSubscription?.cancel();
    _cardsSubscription = _repository.watchMyCards(user.id).listen(
      (cards) {
        if (cards.isEmpty) {
          return;
        }
        _replaceCards(cards);
      },
      onError: (Object error) {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _notifySafely();
      },
    );

    try {
      final existingCards = await _repository.getMyCards(user.id);
      if (existingCards.isEmpty) {
        await _repository.saveCard(user);
        _replaceCards(<UserModel>[user]);
      } else {
        _replaceCards(existingCards);
      }
    } catch (error) {
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<void> updateMyCard(UserModel card) async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      await _repository.saveCard(card);
      _upsertLocalCard(card);
    } catch (error) {
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<void> addCardVariant(UserModel card) async {
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      await _repository.saveCard(card);
      _upsertLocalCard(card);
    } catch (error) {
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<UserModel> createNewCardVariant() async {
    final baseCard = myCard;
    if (baseCard == null) {
      throw Exception('Create your first card before adding another one.');
    }

    final now = DateTime.now().microsecondsSinceEpoch;
    final newCard = UserModel(
      id: '${baseCard.id}_card_$now',
      authEmail: baseCard.authEmail,
      name: '',
      company: '',
      role: '',
      phone: '',
      phoneAlt: '',
      email: '',
      website: '',
      linkedin: '',
      description: '',
      profilePhotoPath: null,
      appLinks: const <String, String>{},
      leadCaptureEnabled: false,
      analytics: const <String, dynamic>{
        'views': 0,
        'shares': 0,
        'leads': 0,
      },
    );
    return newCard;
  }

  Future<void> deleteCard(String cardId) async {
    if (_ownerUserId != null && cardId == _ownerUserId) {
      throw Exception('Your main card cannot be deleted.');
    }

    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      await _repository.deleteCard(cardId);
      _removeLocalCard(cardId);
    } catch (error) {
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  void switchActiveCard(int index) {
    if (index < 0 || index >= _myCards.length || _activeCardIndex == index) {
      return;
    }
    _activeCardIndex = index;
    _notifySafely();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cardsSubscription?.cancel();
    super.dispose();
  }

  void clear() {
    _cardsSubscription?.cancel();
    _cardsSubscription = null;
    _myCards.clear();
    _ownerUserId = null;
    _activeCardIndex = 0;
    _errorMessage = null;
    _notifySafely();
  }

  void _replaceCards(List<UserModel> cards) {
    _myCards
      ..clear()
      ..addAll(cards);
    if (_myCards.isEmpty) {
      _activeCardIndex = 0;
    } else {
      _activeCardIndex = _activeCardIndex.clamp(0, _myCards.length - 1);
    }
    _errorMessage = null;
    _notifySafely();
  }

  void _upsertLocalCard(UserModel card) {
    final index = _myCards.indexWhere((item) => item.id == card.id);
    if (index == -1) {
      _myCards.add(card);
    } else {
      _myCards[index] = card;
    }
    _sortCards();
    _activeCardIndex = _myCards
        .indexWhere((item) => item.id == card.id)
        .clamp(0, _myCards.length - 1);
    _errorMessage = null;
  }

  void _sortCards() {
    final ownerId = _ownerUserId;
    _myCards.sort((a, b) {
      if (ownerId != null && a.id == ownerId && b.id != ownerId) {
        return -1;
      }
      if (ownerId != null && b.id == ownerId && a.id != ownerId) {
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
  }

  void _removeLocalCard(String cardId) {
    final removedIndex = _myCards.indexWhere((item) => item.id == cardId);
    if (removedIndex == -1) {
      return;
    }
    _myCards.removeAt(removedIndex);
    if (_myCards.isEmpty) {
      _activeCardIndex = 0;
    } else {
      _activeCardIndex = removedIndex.clamp(0, _myCards.length - 1);
    }
    _errorMessage = null;
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }
}
