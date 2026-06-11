import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/nfc_order.dart';
import '../../utils/app_theme.dart';

class NfcOrdersAdminScreen extends StatefulWidget {
  const NfcOrdersAdminScreen({super.key});

  @override
  State<NfcOrdersAdminScreen> createState() => _NfcOrdersAdminScreenState();
}

class _NfcOrdersAdminScreenState extends State<NfcOrdersAdminScreen> {
  String _statusFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance
        .collection('nfc_orders')
        .orderBy('updatedAt', descending: true);

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        title: const Text('NFC Orders Admin'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    label: 'All',
                    selected: _statusFilter == 'all',
                    onTap: () => setState(() => _statusFilter = 'all'),
                  ),
                  _FilterChip(
                    label: 'Pending',
                    selected:
                        _statusFilter == NfcOrderStatus.pending.storageValue,
                    onTap: () => setState(
                      () => _statusFilter = NfcOrderStatus.pending.storageValue,
                    ),
                  ),
                  _FilterChip(
                    label: 'Processing',
                    selected:
                        _statusFilter == NfcOrderStatus.processing.storageValue,
                    onTap: () => setState(
                      () => _statusFilter =
                          NfcOrderStatus.processing.storageValue,
                    ),
                  ),
                  _FilterChip(
                    label: 'Completed',
                    selected:
                        _statusFilter == NfcOrderStatus.completed.storageValue,
                    onTap: () => setState(
                      () =>
                          _statusFilter = NfcOrderStatus.completed.storageValue,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: query.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _AdminStateMessage(
                    title: 'Unable to load orders',
                    subtitle: snapshot.error.toString(),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final orders = snapshot.data!.docs
                    .map(
                      (doc) => NfcOrder.fromJson(
                        <String, dynamic>{
                          ...doc.data(),
                          'id': (doc.data()['id'] as String?)
                                      ?.trim()
                                      .isNotEmpty ==
                                  true
                              ? doc.data()['id']
                              : doc.id,
                        },
                      ),
                    )
                    .where(
                      (order) =>
                          _statusFilter == 'all' ||
                          order.status.storageValue == _statusFilter,
                    )
                    .toList(growable: false);

                if (orders.isEmpty) {
                  return const _AdminStateMessage(
                    title: 'No orders found',
                    subtitle:
                        'New NFC orders will appear here for admin review.',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemBuilder: (context, index) => _AdminOrderTile(
                    order: orders[index],
                  ),
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemCount: orders.length,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _AdminOrderTile extends StatefulWidget {
  const _AdminOrderTile({required this.order});

  final NfcOrder order;

  @override
  State<_AdminOrderTile> createState() => _AdminOrderTileState();
}

class _AdminOrderTileState extends State<_AdminOrderTile> {
  bool _isUpdating = false;

  Future<void> _updateStatus(NfcOrderStatus status) async {
    if (_isUpdating || status == widget.order.status) {
      return;
    }
    setState(() => _isUpdating = true);
    final payload = <String, dynamic>{
      'status': status.storageValue,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    };

    try {
      final firestore = FirebaseFirestore.instance;
      final batch = firestore.batch();
      batch.update(
        firestore.collection('nfc_orders').doc(widget.order.id),
        payload,
      );
      batch.update(
        firestore
            .collection('users')
            .doc(widget.order.userId)
            .collection('nfc_orders')
            .doc(widget.order.id),
        payload,
      );
      await batch.commit();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order marked as ${status.label}.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final addressParts = <String>[
      order.addressLine1,
      order.addressLine2,
      order.city,
      order.state,
      order.postalCode,
    ].where((item) => item.trim().isNotEmpty).join(', ');
    final createdAt = order.createdAt;
    final createdLabel =
        '${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 380;
          final statusMenu = _AdminStatusMenu(
            status: order.status,
            isUpdating: _isUpdating,
            onSelected: _updateStatus,
          );
          final customerName = Text(
            order.customerName.isEmpty
                ? 'Unknown customer'
                : order.customerName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppTheme.textStrong(context),
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (compact) ...[
                customerName,
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: statusMenu,
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: customerName),
                    const SizedBox(width: 12),
                    statusMenu,
                  ],
                ),
              const SizedBox(height: 8),
              Text(
                '${order.phone} • ${order.email}',
                style: TextStyle(
                  color: AppTheme.textSoft(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (order.company.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  order.company,
                  style: TextStyle(
                    color: AppTheme.textSoft(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (addressParts.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  addressParts,
                  style: TextStyle(
                    color: AppTheme.textStrong(context),
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                'Card: ${order.cardName} • Source: ${order.source}',
                style: TextStyle(
                  color: AppTheme.textSoft(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Order ID: ${order.id}',
                style: TextStyle(
                  color: AppTheme.textSoft(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Placed on $createdLabel',
                style: TextStyle(
                  color: AppTheme.textSoft(context),
                ),
              ),
              if (order.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.elevatedSurface(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    order.notes,
                    style: TextStyle(
                      color: AppTheme.textStrong(context),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _AdminStatusMenu extends StatelessWidget {
  const _AdminStatusMenu({
    required this.status,
    required this.isUpdating,
    required this.onSelected,
  });

  final NfcOrderStatus status;
  final bool isUpdating;
  final ValueChanged<NfcOrderStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<NfcOrderStatus>(
      enabled: !isUpdating,
      onSelected: onSelected,
      itemBuilder: (context) => NfcOrderStatus.values
          .map(
            (status) => PopupMenuItem<NfcOrderStatus>(
              value: status,
              child: Text(status.label),
            ),
          )
          .toList(growable: false),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isUpdating)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              const Icon(Icons.edit_rounded, size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminStateMessage extends StatelessWidget {
  const _AdminStateMessage({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textStrong(context),
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSoft(context),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
