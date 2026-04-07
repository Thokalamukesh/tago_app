import 'dart:async';

import 'package:flutter/material.dart';

import '../models/nfc_order.dart';
import '../models/user_model.dart';
import '../repositories/nfc_order_repository.dart';

class NfcOrderProvider extends ChangeNotifier {
  NfcOrderProvider(this._repository);

  final INfcOrderRepository _repository;

  List<NfcOrder> _orders = <NfcOrder>[];
  StreamSubscription<List<NfcOrder>>? _ordersSubscription;
  bool _isLoading = false;
  String? _errorMessage;
  bool _didLoad = false;
  bool _isDisposed = false;

  List<NfcOrder> get orders => List<NfcOrder>.unmodifiable(_orders);
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  NfcOrder? get latestOrder => _orders.isEmpty ? null : _orders.first;

  Future<void> loadOrders() async {
    if (_didLoad) {
      return;
    }
    _didLoad = true;
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    await _ordersSubscription?.cancel();
    _ordersSubscription = _repository.watchOrders().listen(
      (orders) {
        _orders = orders;
        _errorMessage = null;
        _notifySafely();
      },
      onError: (Object error) {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _notifySafely();
      },
    );

    try {
      _orders = await _repository.getOrders();
    } catch (error) {
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  Future<NfcOrder> createOrder({
    required UserModel card,
    required String source,
    required NfcOrderDraft draft,
  }) async {
    await loadOrders();
    final order = await _repository.submitOrder(
      card: card,
      source: source,
      draft: draft,
    );
    _upsertOrder(order);
    return order;
  }

  void clear() {
    _ordersSubscription?.cancel();
    _ordersSubscription = null;
    _orders = <NfcOrder>[];
    _isLoading = false;
    _errorMessage = null;
    _didLoad = false;
    _notifySafely();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _ordersSubscription?.cancel();
    super.dispose();
  }

  void _upsertOrder(NfcOrder order) {
    final items = List<NfcOrder>.from(_orders);
    final index = items.indexWhere((item) => item.id == order.id);
    if (index == -1) {
      items.insert(0, order);
    } else {
      items[index] = order;
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _orders = items;
    _notifySafely();
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }
}
