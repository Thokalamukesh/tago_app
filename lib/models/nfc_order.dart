import 'package:cloud_firestore/cloud_firestore.dart';

enum NfcOrderStatus {
  pending('pending', 'Pending'),
  processing('processing', 'Processing'),
  paid('paid', 'Paid'),
  shipped('shipped', 'Shipped'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const NfcOrderStatus(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static NfcOrderStatus fromStorage(String? value) {
    final normalizedValue = value?.trim().toLowerCase();
    for (final status in values) {
      if (status.storageValue == normalizedValue) {
        return status;
      }
    }
    return NfcOrderStatus.pending;
  }
}

class NfcOrder {
  const NfcOrder({
    required this.id,
    required this.userId,
    required this.cardId,
    required this.cardName,
    required this.customerName,
    required this.email,
    required this.phone,
    this.company = '',
    this.addressLine1 = '',
    this.addressLine2 = '',
    this.city = '',
    this.state = '',
    this.postalCode = '',
    this.notes = '',
    required this.status,
    required this.source,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String cardId;
  final String cardName;
  final String customerName;
  final String email;
  final String phone;
  final String company;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String state;
  final String postalCode;
  final String notes;
  final NfcOrderStatus status;
  final String source;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get deliveryAddress => <String>[
        addressLine1,
        addressLine2,
        city,
        state,
        postalCode,
      ].where((part) => part.trim().isNotEmpty).join(', ');

  bool get isOpen => switch (status) {
        NfcOrderStatus.pending ||
        NfcOrderStatus.processing ||
        NfcOrderStatus.paid ||
        NfcOrderStatus.shipped =>
          true,
        NfcOrderStatus.completed || NfcOrderStatus.cancelled => false,
      };

  NfcOrder copyWith({
    String? id,
    String? userId,
    String? cardId,
    String? cardName,
    String? customerName,
    String? email,
    String? phone,
    String? company,
    String? addressLine1,
    String? addressLine2,
    String? city,
    String? state,
    String? postalCode,
    String? notes,
    NfcOrderStatus? status,
    String? source,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return NfcOrder(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      cardId: cardId ?? this.cardId,
      cardName: cardName ?? this.cardName,
      customerName: customerName ?? this.customerName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      company: company ?? this.company,
      addressLine1: addressLine1 ?? this.addressLine1,
      addressLine2: addressLine2 ?? this.addressLine2,
      city: city ?? this.city,
      state: state ?? this.state,
      postalCode: postalCode ?? this.postalCode,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'userId': userId,
      'cardId': cardId,
      'cardName': cardName,
      'customerName': customerName,
      'email': email,
      'phone': phone,
      'company': company,
      'addressLine1': addressLine1,
      'addressLine2': addressLine2,
      'city': city,
      'state': state,
      'postalCode': postalCode,
      'deliveryAddress': deliveryAddress,
      'shippingAddress': <String, dynamic>{
        'line1': addressLine1,
        'line2': addressLine2,
        'city': city,
        'state': state,
        'postalCode': postalCode,
      },
      'notes': notes,
      'status': status.storageValue,
      'source': source,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory NfcOrder.fromJson(Map<String, dynamic> json) {
    final shippingAddress =
        (json['shippingAddress'] as Map<String, dynamic>?) ??
            const <String, dynamic>{};

    return NfcOrder(
      id: json['id'] as String,
      userId: json['userId'] as String? ?? '',
      cardId: json['cardId'] as String? ?? '',
      cardName: json['cardName'] as String? ?? '',
      customerName: json['customerName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      company: json['company'] as String? ?? '',
      addressLine1: json['addressLine1'] as String? ??
          shippingAddress['line1'] as String? ??
          '',
      addressLine2: json['addressLine2'] as String? ??
          shippingAddress['line2'] as String? ??
          '',
      city: json['city'] as String? ?? shippingAddress['city'] as String? ?? '',
      state:
          json['state'] as String? ?? shippingAddress['state'] as String? ?? '',
      postalCode: json['postalCode'] as String? ??
          shippingAddress['postalCode'] as String? ??
          '',
      notes: json['notes'] as String? ?? '',
      status: NfcOrderStatus.fromStorage(json['status'] as String?),
      source: json['source'] as String? ?? '',
      createdAt: (json['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (json['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class NfcOrderDraft {
  const NfcOrderDraft({
    required this.customerName,
    required this.phone,
    required this.email,
    required this.company,
    required this.addressLine1,
    this.addressLine2 = '',
    required this.city,
    required this.state,
    required this.postalCode,
    this.notes = '',
  });

  final String customerName;
  final String phone;
  final String email;
  final String company;
  final String addressLine1;
  final String addressLine2;
  final String city;
  final String state;
  final String postalCode;
  final String notes;
}
