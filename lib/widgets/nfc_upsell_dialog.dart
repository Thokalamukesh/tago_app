import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/nfc_order.dart';
import '../providers/auth_provider.dart';
import '../providers/card_provider.dart';
import '../screens/card/product_list_screen.dart';
import '../utils/app_theme.dart';

bool _hasShownNfcUpsellThisSession = false;

enum NfcUpsellAction {
  orderNow,
  maybeLater,
  skipped,
}

Future<NfcOrder?> startNfcOrderFlow(
  BuildContext context, {
  required String source,
}) async {
  final authProvider = context.read<AuthProvider>();
  final cardProvider = context.read<CardProvider>();
  final card = cardProvider.myCard ?? authProvider.currentUser;

  if (card == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Complete your profile before ordering.')),
    );
    return null;
  }

  return Navigator.of(context).push<NfcOrder>(
    MaterialPageRoute<NfcOrder>(
      builder: (_) => ProductListScreen(
        card: card,
        source: source,
      ),
    ),
  );
}

Future<NfcUpsellAction> showNfcPopupIfNeeded(
  BuildContext context, {
  bool forceShow = false,
}) async {
  if ((!forceShow && _hasShownNfcUpsellThisSession) || !context.mounted) {
    return NfcUpsellAction.skipped;
  }

  final action = await showDialog<NfcUpsellAction>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => const NfcUpsellDialog(),
      ) ??
      NfcUpsellAction.maybeLater;

  _hasShownNfcUpsellThisSession = true;

  if (action == NfcUpsellAction.orderNow && context.mounted) {
    await startNfcOrderFlow(
      context,
      source: 'home_popup',
    );
  }

  return action;
}

class NfcUpsellDialog extends StatelessWidget {
  const NfcUpsellDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isCompact = mediaQuery.size.width < 380;
    final isDark = AppTheme.isDark(context);
    final maxDialogHeight = mediaQuery.size.height * 0.82;
    final outlineColor = isDark
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);
    final premiumShadow = isDark
        ? Colors.black.withOpacity(0.45)
        : Colors.black.withOpacity(0.12);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: maxDialogHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            color: AppTheme.panel(context),
            border: Border.all(color: outlineColor),
            boxShadow: [
              BoxShadow(
                color: premiumShadow,
                blurRadius: 42,
                offset: const Offset(0, 24),
              ),
            ],
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 18 : 24,
              isCompact ? 18 : 22,
              isCompact ? 18 : 24,
              isCompact ? 20 : 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _NfcHeroCard(isCompact: isCompact, isDark: isDark),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(
                      NfcUpsellAction.orderNow,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Order Now',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(
                      NfcUpsellAction.maybeLater,
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      'Maybe Later',
                      style: TextStyle(
                        color: AppTheme.textSoft(context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NfcHeroCard extends StatelessWidget {
  const _NfcHeroCard({
    required this.isCompact,
    required this.isDark,
  });

  final bool isCompact;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        isCompact ? 16 : 20,
        isCompact ? 18 : 22,
        isCompact ? 16 : 20,
        isCompact ? 18 : 20,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF161C40), Color(0xFF2B377A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4F46E5).withOpacity(isDark ? 0.35 : 0.24),
            blurRadius: 26,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(isCompact ? 18 : 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            colors: <Color>[
              Color(0xFF0F1530),
              Color(0xFF1C2557),
              Color(0xFF3144A7),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 20,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: AspectRatio(
          aspectRatio: 1.62,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 24,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(
                        colors: <Color>[
                          Color(0xFFF8DB86),
                          Color(0xFFD2A93C),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.nfc_rounded,
                    size: 18,
                    color: Colors.white.withOpacity(0.92),
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                width: isCompact ? 58 : 66,
                height: isCompact ? 20 : 22,
                child: Image.asset(
                  'assets/images/tago-logo-no-caption.png',
                  fit: BoxFit.contain,
                  alignment: Alignment.centerLeft,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: Colors.white.withOpacity(0.14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 42,
                    height: 10,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: Colors.white.withOpacity(0.20),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
