import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/card_provider.dart';
import '../../providers/contact_provider.dart';
import '../profile/edit_profile_screen.dart';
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
    final cardProvider = context.watch<CardProvider>();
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

    if (cardProvider.isLoading && cardProvider.myCard == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final activeCard = cardProvider.myCard ?? user;
    if (_requiresBusinessCardSetup(activeCard)) {
      return EditProfileScreen(
        initialCard: activeCard,
        requireCompleteSetup: true,
      );
    }

    // ================= LOGGED IN =================
    return const MainShellScreen();
  }
}

bool _requiresBusinessCardSetup(UserModel card) {
  final name = card.name.trim();
  final company = card.company.trim();
  final role = card.role.trim();
  final phone = card.phone.trim();
  final email = card.email.trim();
  final website = card.website.trim();
  final linkedin = card.linkedin.trim();

  final hasPrimaryDetails = name.isNotEmpty &&
      !_looksGeneratedName(name) &&
      company.isNotEmpty &&
      company != 'Your Company' &&
      role.isNotEmpty &&
      role != 'Your Role';

  final hasContactPoint = phone.isNotEmpty ||
      email.isNotEmpty ||
      (website.isNotEmpty && website != 'https://') ||
      (linkedin.isNotEmpty && linkedin != 'https://linkedin.com/in/');

  return !hasPrimaryDetails || !hasContactPoint;
}

bool _looksGeneratedName(String value) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    return true;
  }
  if (normalized == 'New User' || normalized == 'Phone User') {
    return true;
  }
  return RegExp(r'^User\s+\d{2,}$').hasMatch(normalized);
}
