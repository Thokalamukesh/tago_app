import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/card_provider.dart';
import '../../providers/contact_provider.dart';
import '../main_shell_screen.dart';
import 'login_screen.dart';

/// Routes users to Login or Main App based on auth state
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _bootstrappedUserId;

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    // ================= NOT LOGGED IN =================
    if (user == null) {
      _bootstrappedUserId = null;
      return const LoginScreen();
    }

    // ================= FIRST TIME LOAD DATA =================
    if (_bootstrappedUserId != user.id) {
      _bootstrappedUserId = user.id;

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;

        try {
          final cardProvider = context.read<CardProvider>();
          await cardProvider.loadCardForUser(user);
          if (!context.mounted) return;
          final contactProvider = context.read<ContactProvider>();
          await contactProvider.loadContacts();
        } catch (e) {
          debugPrint("Error loading initial data: $e");
        }
      });
    }

    // ================= LOGGED IN =================
    return const MainShellScreen();
  }
}
