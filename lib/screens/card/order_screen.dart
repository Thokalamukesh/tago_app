import 'package:flutter/material.dart';

import '../../models/nfc_order.dart';
import '../../models/product_model.dart';
import '../../models/user_model.dart';
import 'nfc_order_details_screen.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({
    super.key,
    required this.card,
    required this.source,
    required this.product,
  });

  final UserModel card;
  final String source;
  final ProductModel product;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  int _quantity = 1;

  int get _totalPrice => widget.product.price * _quantity;

  void _updateQuantity(int nextValue) {
    if (nextValue < 1) {
      return;
    }
    setState(() => _quantity = nextValue);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6FA),
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Select quantity',
          style: TextStyle(
            color: Color(0xFF111827),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 24,
                            offset: Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Hero(
                            tag: 'nfc_product_${widget.product.id}',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: AspectRatio(
                                aspectRatio: 1.15,
                                child: _OrderProductImage(
                                  product: widget.product,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            widget.product.name,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: const Color(0xFF111827),
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.product.description,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: const Color(0xFF667085),
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F8FC),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.sell_rounded,
                                  color: Color(0xFF3144A7),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  widget.product.formattedPrice,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: const Color(0xFF111827),
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x12000000),
                            blurRadius: 24,
                            offset: Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quantity',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: const Color(0xFF111827),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              _QuantityButton(
                                icon: Icons.remove_rounded,
                                onTap: () => _updateQuantity(_quantity - 1),
                              ),
                              Container(
                                width: 84,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF7F8FC),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$_quantity',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: const Color(0xFF111827),
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              _QuantityButton(
                                icon: Icons.add_rounded,
                                onTap: () => _updateQuantity(_quantity + 1),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          const Divider(height: 1),
                          const SizedBox(height: 18),
                          _PriceLine(
                            label: 'Item price',
                            value: widget.product.formattedPrice,
                          ),
                          const SizedBox(height: 10),
                          _PriceLine(
                            label: 'Quantity',
                            value: 'x $_quantity',
                          ),
                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: _PriceLine(
                              key: ValueKey<int>(_totalPrice),
                              label: 'Total',
                              value: '₹$_totalPrice',
                              isBold: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final navigator = Navigator.of(context);
                    final order = await navigator.push<NfcOrder>(
                      MaterialPageRoute<NfcOrder>(
                        builder: (_) => NfcOrderDetailsScreen(
                          card: widget.card,
                          source: '${widget.source}_${widget.product.id}',
                          selectedProduct: widget.product,
                          quantity: _quantity,
                        ),
                      ),
                    );
                    if (order != null && mounted) {
                      navigator.pop(order);
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF111827),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 17),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: Text(
                    'Continue • ₹$_totalPrice',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderProductImage extends StatelessWidget {
  const _OrderProductImage({required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    if (product.imageAssetPath != null && product.imageAssetPath!.isNotEmpty) {
      return Image.asset(
        product.imageAssetPath!,
        fit: BoxFit.cover,
      );
    }

    return Image.network(
      product.imageUrl ?? '',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                Color(0xFFEEF2FF),
                Color(0xFFDCE4FF),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: Icon(
              Icons.contactless_rounded,
              size: 58,
              color: Color(0xFF3144A7),
            ),
          ),
        );
      },
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Icon(icon, color: const Color(0xFF111827)),
        ),
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    super.key,
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final color = isBold ? const Color(0xFF111827) : const Color(0xFF667085);

    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: const Color(0xFF111827),
            fontSize: isBold ? 18 : 15,
            fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
