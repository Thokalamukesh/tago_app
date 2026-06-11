import 'package:flutter/material.dart';

import '../../models/nfc_order.dart';
import '../../models/product_model.dart';
import '../../models/user_model.dart';
import '../../widgets/product_card.dart';
import 'order_screen.dart';

class ProductListScreen extends StatelessWidget {
  const ProductListScreen({
    super.key,
    required this.card,
    required this.source,
  });

  final UserModel card;
  final String source;

  @override
  Widget build(BuildContext context) {
    const products = ProductModel.nfcProducts;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5F6FA),
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'NFC Cards',
          style: TextStyle(
            color: Color(0xFF111827),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Choose your style',
                    style: TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Simple shopping-style NFC card ordering with quick one-tap checkout.',
                    style: TextStyle(
                      color: Color(0xFF667085),
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth < 360 ? 1 : 2;
                  final childAspectRatio =
                      constraints.maxWidth < 360 ? 0.82 : 0.56;

                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      childAspectRatio: childAspectRatio,
                    ),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return ProductCard(
                        product: product,
                        onOrderNow: () async {
                          final order =
                              await Navigator.of(context).push<NfcOrder>(
                            MaterialPageRoute<NfcOrder>(
                              builder: (_) => OrderScreen(
                                card: card,
                                source: source,
                                product: product,
                              ),
                            ),
                          );
                          if (order != null && context.mounted) {
                            Navigator.of(context).pop(order);
                          }
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
