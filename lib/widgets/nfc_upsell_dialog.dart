import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/nfc_order.dart';
import '../providers/auth_provider.dart';
import '../providers/card_provider.dart';
import '../screens/card/nfc_order_details_screen.dart';
import '../utils/app_theme.dart';

const String _nfcUpsellShownKey = 'popupShown';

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
      builder: (_) => NfcOrderDetailsScreen(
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
  final prefs = await SharedPreferences.getInstance();
  final hasShown = prefs.getBool(_nfcUpsellShownKey) ?? false;
  if ((!forceShow && hasShown) || !context.mounted) {
    return NfcUpsellAction.skipped;
  }

  final action = await showDialog<NfcUpsellAction>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => const NfcUpsellDialog(),
      ) ??
      NfcUpsellAction.maybeLater;

  await prefs.setBool(_nfcUpsellShownKey, true);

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
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);
    final isCompact = mediaQuery.size.width < 380;
    final maxDialogHeight = mediaQuery.size.height * 0.82;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: maxDialogHeight,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 20 : 28,
            isCompact ? 24 : 30,
            isCompact ? 20 : 28,
            isCompact ? 20 : 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: isCompact ? 68 : 76,
                height: isCompact ? 68 : 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: <Color>[
                      Color(0xFFE9EEFF),
                      Color(0xFFD8E3FF),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withOpacity(0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.nfc_rounded,
                  size: 34,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Get Your NFC Card 🚀',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textStrong(context),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Share your profile instantly, track views, and stand out professionally.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.5,
                  color: AppTheme.textSoft(context),
                ),
              ),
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
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Order Now',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 10),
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
    );
  }
}
