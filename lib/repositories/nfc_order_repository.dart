import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/nfc_order.dart';
import '../models/user_model.dart';

abstract class INfcOrderRepository {
  Stream<List<NfcOrder>> watchOrders();

  Future<List<NfcOrder>> getOrders();

  Future<NfcOrder> submitOrder({
    required UserModel card,
    required String source,
    required NfcOrderDraft draft,
  });
}

class InMemoryNfcOrderRepository implements INfcOrderRepository {
  final List<NfcOrder> _orders = <NfcOrder>[];
  final StreamController<List<NfcOrder>> _controller =
      StreamController<List<NfcOrder>>.broadcast();

  @override
  Stream<List<NfcOrder>> watchOrders() {
    _controller.add(List<NfcOrder>.from(_orders));
    return _controller.stream;
  }

  @override
  Future<List<NfcOrder>> getOrders() async {
    return List<NfcOrder>.from(_orders);
  }

  @override
  Future<NfcOrder> submitOrder({
    required UserModel card,
    required String source,
    required NfcOrderDraft draft,
  }) async {
    final now = DateTime.now();
    final existing = _orders.cast<NfcOrder?>().firstWhere(
          (order) => order != null && order.isOpen && order.cardId == card.id,
          orElse: () => null,
        );
    final order = existing?.copyWith(
          cardName:
              card.company.trim().isEmpty ? 'My Card' : card.company.trim(),
          customerName: draft.customerName,
          email: draft.email,
          phone: draft.phone,
          company: draft.company,
          addressLine1: draft.addressLine1,
          addressLine2: draft.addressLine2,
          city: draft.city,
          state: draft.state,
          postalCode: draft.postalCode,
          notes: draft.notes,
          source: source,
          updatedAt: now,
        ) ??
        NfcOrder(
          id: 'nfc_order_${now.microsecondsSinceEpoch}',
          userId: card.id,
          cardId: card.id,
          cardName:
              card.company.trim().isEmpty ? 'My Card' : card.company.trim(),
          customerName: draft.customerName,
          email: draft.email,
          phone: draft.phone,
          company: draft.company,
          addressLine1: draft.addressLine1,
          addressLine2: draft.addressLine2,
          city: draft.city,
          state: draft.state,
          postalCode: draft.postalCode,
          notes: draft.notes,
          status: NfcOrderStatus.pending,
          source: source,
          createdAt: now,
          updatedAt: now,
        );

    _orders
      ..removeWhere((item) => item.id == order.id)
      ..insert(0, order);
    _controller.add(List<NfcOrder>.from(_orders));
    return order;
  }
}

class FirebaseNfcOrderRepository implements INfcOrderRepository {
  FirebaseNfcOrderRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final StreamController<List<NfcOrder>> _controller =
      StreamController<List<NfcOrder>>.broadcast();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  List<NfcOrder> _cachedOrders = <NfcOrder>[];
  String? _activeUid;

  String? get _currentUid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>> _ordersCollection(String uid) {
    return _firestore.collection('users').doc(uid).collection('nfc_orders');
  }

  CollectionReference<Map<String, dynamic>> get _globalOrdersCollection =>
      _firestore.collection('nfc_orders');

  Query<Map<String, dynamic>> _userOrdersQuery(String uid) {
    // Read from the shared top-level collection so admin status updates
    // appear immediately in the user app without depending on nested copies.
    return _globalOrdersCollection.where('userId', isEqualTo: uid);
  }

  @override
  Stream<List<NfcOrder>> watchOrders() {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      _clearActiveListener();
      return Stream<List<NfcOrder>>.value(_cachedOrderList);
    }

    if (_activeUid != uid || _subscription == null) {
      _clearActiveListener(emitEmptyState: false);
      _activeUid = uid;
      _controller.add(_cachedOrderList);
      _subscription = _userOrdersQuery(uid).snapshots().listen(
        (snapshot) {
          _cachedOrders = _mapOrders(snapshot.docs);
          _controller.add(_cachedOrderList);
        },
        onError: (Object error) {
          _controller.addError(error);
        },
      );
    } else {
      _controller.add(_cachedOrderList);
    }

    return _controller.stream;
  }

  @override
  Future<List<NfcOrder>> getOrders() async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      _clearActiveListener();
      return _cachedOrderList;
    }

    if (_activeUid != uid) {
      _clearActiveListener(emitEmptyState: false);
      _activeUid = uid;
    }

    final snapshot = await _userOrdersQuery(uid).get();
    _cachedOrders = _mapOrders(snapshot.docs);
    return _cachedOrderList;
  }

  @override
  Future<NfcOrder> submitOrder({
    required UserModel card,
    required String source,
    required NfcOrderDraft draft,
  }) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      throw Exception('Please login again to place an NFC order.');
    }

    final orders = await getOrders();
    final now = DateTime.now();
    for (final order in orders) {
      if (order.isOpen && order.cardId == card.id) {
        final updatedOrder = order.copyWith(
          cardName:
              card.company.trim().isEmpty ? 'My Card' : card.company.trim(),
          customerName: draft.customerName,
          email: draft.email,
          phone: draft.phone,
          company: draft.company,
          addressLine1: draft.addressLine1,
          addressLine2: draft.addressLine2,
          city: draft.city,
          state: draft.state,
          postalCode: draft.postalCode,
          notes: draft.notes,
          source: source,
          updatedAt: now,
        );
        final payload = updatedOrder.toJson();
        await Future.wait<void>([
          _ordersCollection(uid).doc(updatedOrder.id).set(payload),
          _globalOrdersCollection.doc(updatedOrder.id).set(payload),
        ]);
        _cacheOrder(updatedOrder);
        return updatedOrder;
      }
    }

    final order = NfcOrder(
      id: 'nfc_order_${now.microsecondsSinceEpoch}',
      userId: uid,
      cardId: card.id,
      cardName: card.company.trim().isEmpty ? 'My Card' : card.company.trim(),
      customerName: draft.customerName,
      email: draft.email,
      phone: draft.phone,
      company: draft.company,
      addressLine1: draft.addressLine1,
      addressLine2: draft.addressLine2,
      city: draft.city,
      state: draft.state,
      postalCode: draft.postalCode,
      notes: draft.notes,
      status: NfcOrderStatus.pending,
      source: source,
      createdAt: now,
      updatedAt: now,
    );

    final payload = order.toJson();
    await Future.wait<void>([
      _ordersCollection(uid).doc(order.id).set(payload),
      _globalOrdersCollection.doc(order.id).set(payload),
    ]);
    _cacheOrder(order);
    return order;
  }

  List<NfcOrder> get _cachedOrderList => List<NfcOrder>.from(_cachedOrders);

  List<NfcOrder> _mapOrders(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final orders = docs
        .map(
          (doc) => NfcOrder.fromJson(
            <String, dynamic>{
              ...doc.data(),
              'id': (doc.data()['id'] as String?)?.trim().isNotEmpty == true
                  ? doc.data()['id']
                  : doc.id,
            },
          ),
        )
        .toList(growable: false);
    return _sortOrders(orders);
  }

  List<NfcOrder> _sortOrders(List<NfcOrder> orders) {
    final sortedOrders = List<NfcOrder>.from(orders);
    sortedOrders.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sortedOrders;
  }

  void _cacheOrder(NfcOrder order) {
    final items = _cachedOrderList;
    final index = items.indexWhere((item) => item.id == order.id);
    if (index == -1) {
      items.insert(0, order);
    } else {
      items[index] = order;
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _cachedOrders = items;
    _controller.add(_cachedOrderList);
  }

  void _clearActiveListener({bool emitEmptyState = true}) {
    _subscription?.cancel();
    _subscription = null;
    _activeUid = null;
    _cachedOrders = <NfcOrder>[];
    if (emitEmptyState) {
      _controller.add(_cachedOrderList);
    }
  }
}
