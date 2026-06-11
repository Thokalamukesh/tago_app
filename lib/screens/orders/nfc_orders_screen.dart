import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/nfc_order.dart';
import '../../providers/nfc_order_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/nfc_upsell_dialog.dart';

class NfcOrdersScreen extends StatefulWidget {
  const NfcOrdersScreen({super.key});

  @override
  State<NfcOrdersScreen> createState() => _NfcOrdersScreenState();
}

class _NfcOrdersScreenState extends State<NfcOrdersScreen> {
  bool _didLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didLoad) return;
    _didLoad = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NfcOrderProvider>().loadOrders();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NfcOrderProvider>();
    final latestOrder = provider.latestOrder;

    return Scaffold(
      backgroundColor: AppTheme.background(context),
      appBar: AppBar(
        title: const Text('My Orders',
            style: TextStyle(fontWeight: FontWeight.w900)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _OrdersHeroCard(
            latestOrder: latestOrder,
            onOrderTap: () =>
                startNfcOrderFlow(context, source: 'nfc_orders_screen'),
          ),
          const SizedBox(height: 32),
          if (provider.isLoading && provider.orders.isEmpty)
            const _LoadingSkeleton()
          else if (provider.orders.isEmpty)
            _OrdersEmptyState(
              onOrderTap: () =>
                  startNfcOrderFlow(context, source: 'nfc_orders_screen_empty'),
            )
          else ...[
            const _SectionHeader(title: 'Active tracking'),
            const SizedBox(height: 12),
            _LatestOrderCard(order: latestOrder!),
            const SizedBox(height: 32),
            const _SectionHeader(title: 'Order history'),
            const SizedBox(height: 12),
            ...provider.orders.map(
              (order) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _OrderHistoryCard(order: order),
              ),
            ),
          ],
          if (provider.errorMessage != null &&
              provider.errorMessage!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEBEE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                provider.errorMessage!,
                style: const TextStyle(
                    color: Color(0xFFC62828), fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrdersHeroCard extends StatelessWidget {
  const _OrdersHeroCard({required this.latestOrder, required this.onOrderTap});
  final NfcOrder? latestOrder;
  final VoidCallback onOrderTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [AppTheme.primary, AppTheme.primary.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.contactless_rounded, color: Colors.white, size: 32),
          const SizedBox(height: 16),
          const Text(
            'Smart Networking',
            style: TextStyle(
                color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            'Order your custom NFC business card and start sharing your profile with a tap.',
            style: TextStyle(color: Colors.white.withOpacity(0.8), height: 1.4),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: onOrderTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              minimumSize: const Size(double.infinity, 52),
              elevation: 0,
            ),
            child: Text(
              latestOrder == null ? 'Get My NFC Card' : 'Order Another Card',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestOrderCard extends StatelessWidget {
  const _LatestOrderCard({required this.order});
  final NfcOrder order;

  @override
  Widget build(BuildContext context) {
    // Logic for user-friendly ID: Shows last 6 chars prefixed with #
    final friendlyId = order.id.length > 8
        ? '#${order.id.substring(order.id.length - 6).toUpperCase()}'
        : '#${order.id.toUpperCase()}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(friendlyId,
                        style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w900,
                            fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      order.customerName.isEmpty
                          ? 'NFC Card'
                          : order.customerName,
                      style: TextStyle(
                          color: AppTheme.textStrong(context),
                          fontSize: 18,
                          fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _StatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 24),
          _ProgressTimeline(order: order),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          _InfoRow(
              icon: Icons.calendar_today_rounded,
              label: 'Placed on',
              value: _formatDate(order.createdAt)),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.local_shipping_outlined,
            label: 'Delivery Address',
            value: order.deliveryAddress.isEmpty
                ? 'Address saved in order'
                : order.deliveryAddress,
          ),
        ],
      ),
    );
  }
}

class _OrderHistoryCard extends StatelessWidget {
  const _OrderHistoryCard({required this.order});
  final NfcOrder order;

  @override
  Widget build(BuildContext context) {
    final friendlyId = order.id.length > 6
        ? order.id.substring(order.id.length - 6).toUpperCase()
        : order.id.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: AppTheme.background(context),
                borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.style_outlined,
                color: AppTheme.textSoft(context), size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(order.cardName.isEmpty ? 'NFC Card' : order.cardName,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textStrong(context))),
                Text('ID: $friendlyId • ${_formatDate(order.createdAt)}',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSoft(context),
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _StatusChip(status: order.status, compact: true),
        ],
      ),
    );
  }
}

class _ProgressTimeline extends StatelessWidget {
  const _ProgressTimeline({required this.order});
  final NfcOrder order;

  @override
  Widget build(BuildContext context) {
    final stages = [
      NfcOrderStatus.pending,
      NfcOrderStatus.processing,
      NfcOrderStatus.shipped,
      NfcOrderStatus.completed,
    ];

    if (order.status == NfcOrderStatus.cancelled) {
      return const Text('Order Cancelled',
          style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold));
    }

    final currentIndex = stages.indexOf(order.status);

    return Column(
      children: stages.asMap().entries.map((entry) {
        final index = entry.key;
        final status = entry.value;
        final isDone = currentIndex >= index;
        final isActive = currentIndex == index;

        return _TimelineStep(
          title: status.label,
          isActive: isActive,
          isDone: isDone,
          accent: _statusColor(order.status),
          isLast: index == stages.length - 1,
        );
      }).toList(),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep(
      {required this.title,
      required this.isActive,
      required this.isDone,
      required this.accent,
      required this.isLast});
  final String title;
  final bool isActive, isDone, isLast;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: isLast ? 24 : 40,
      child: Row(
        children: [
          Column(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? accent : Colors.transparent,
                  border: Border.all(
                      color: isDone ? accent : AppTheme.outline(context),
                      width: 2),
                ),
              ),
              if (!isLast)
                Expanded(
                    child: VerticalDivider(
                        width: 14,
                        thickness: 2,
                        color: isDone ? accent : AppTheme.outline(context))),
            ],
          ),
          const SizedBox(width: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isActive
                  ? FontWeight.w900
                  : (isDone ? FontWeight.w700 : FontWeight.w500),
              color: isDone
                  ? AppTheme.textStrong(context)
                  : AppTheme.textSoft(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, this.compact = false});
  final NfcOrderStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12, vertical: compact ? 4 : 6),
      decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10)),
      child: Text(
        status.label,
        style: TextStyle(
            color: color,
            fontWeight: FontWeight.w900,
            fontSize: compact ? 10 : 12),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(
      {required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppTheme.textSoft(context)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSoft(context),
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(value,
                  softWrap: true,
                  style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textStrong(context),
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(title,
        style: TextStyle(
            color: AppTheme.textSoft(context),
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2));
  }
}

class _LoadingSkeleton extends StatelessWidget {
  const _LoadingSkeleton();
  @override
  Widget build(BuildContext context) {
    return const Center(
        child: Padding(
            padding: EdgeInsets.all(40),
            child: CircularProgressIndicator(strokeWidth: 3)));
  }
}

class _OrdersEmptyState extends StatelessWidget {
  const _OrdersEmptyState({required this.onOrderTap});
  final VoidCallback onOrderTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 40),
        Icon(Icons.shopping_bag_outlined,
            size: 64, color: AppTheme.textSoft(context).withOpacity(0.2)),
        const SizedBox(height: 16),
        const Text('No orders yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text('Place your first NFC card order today.',
            style: TextStyle(color: AppTheme.textSoft(context))),
      ],
    );
  }
}

Color _statusColor(NfcOrderStatus? status) {
  return switch (status) {
    NfcOrderStatus.pending => const Color(0xFFF59E0B),
    NfcOrderStatus.processing => const Color(0xFF3B82F6),
    NfcOrderStatus.paid => const Color(0xFF2563EB),
    NfcOrderStatus.shipped => const Color(0xFF7C3AED),
    NfcOrderStatus.completed => const Color(0xFF10B981),
    NfcOrderStatus.cancelled => const Color(0xFFDC2626),
    null => AppTheme.primary,
  };
}

String _formatDate(DateTime value) {
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$day/$month/${value.year}';
}
