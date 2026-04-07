import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../providers/auth_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';

enum _AuthMethod {
  phone,
  email,
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController(text: '+91 ');
  final _otpController = TextEditingController();
  final _emailController = TextEditingController();
  final _emailLinkController = TextEditingController();
  final _phoneFocusNode = FocusNode();
  final _otpFocusNode = FocusNode();

  _AuthMethod _selectedMethod = _AuthMethod.phone;
  Timer? _resendTimer;
  int _resendSeconds = 0;
  bool _appleAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadAppleAvailability();
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    _emailController.dispose();
    _emailLinkController.dispose();
    _phoneFocusNode.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadAppleAvailability() async {
    final available = await SignInWithApple.isAvailable();
    if (!mounted) {
      return;
    }
    setState(() => _appleAvailable = available);
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String _normalizedPhone() {
    return _phoneController.text.trim().replaceAll(' ', '');
  }

  bool _isPhoneValid(String phone) {
    return RegExp(r'^\+\d{8,15}$').hasMatch(phone);
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
        return;
      }
      setState(() => _resendSeconds -= 1);
    });
  }

  Future<void> _sendOtp() async {
    final phone = _normalizedPhone();
    if (!_isPhoneValid(phone)) {
      _showSnack('Enter a valid phone number with country code.');
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = await auth.sendPhoneOtp(phoneNumber: phone);
    if (!mounted) {
      return;
    }

    if (success) {
      _otpController.clear();
      _startResendTimer();
      _phoneFocusNode.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _otpFocusNode.requestFocus();
        }
      });
      _showSnack('OTP sent successfully.');
    } else {
      _showSnack(auth.errorMessage ?? 'Unable to send OTP.');
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();
    if (otp.length < 6) {
      _showSnack('Enter the 6-digit OTP.');
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = await auth.verifyPhoneOtp(otpCode: otp);
    if (!mounted) {
      return;
    }

    if (!success) {
      _showSnack(auth.errorMessage ?? 'OTP verification failed.');
    }
  }

  Future<void> _resendOtp() async {
    if (_resendSeconds > 0) {
      return;
    }
    final auth = context.read<AuthProvider>();
    final success = await auth.resendPhoneOtp();
    if (!mounted) {
      return;
    }

    if (success) {
      _startResendTimer();
      _showSnack('OTP resent.');
    } else {
      _showSnack(auth.errorMessage ?? 'Unable to resend OTP.');
    }
  }

  Future<void> _sendMagicLink() async {
    final email = _emailController.text.trim();
    if (!RegExp(r'^[\w\-.]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(email)) {
      _showSnack('Enter a valid email address.');
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = await auth.sendMagicLink(email: email);
    if (!mounted) {
      return;
    }

    if (success) {
      _showSnack('Magic link sent. Check your inbox.');
    } else {
      _showSnack(auth.errorMessage ?? 'Unable to send email link.');
    }
  }

  Future<void> _completeMagicLink() async {
    final link = _emailLinkController.text.trim();
    if (link.isEmpty) {
      _showSnack('Paste the email sign-in link.');
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = await auth.completeMagicLinkSignIn(
      emailLink: link,
      email: _emailController.text.trim(),
    );
    if (!mounted) {
      return;
    }

    if (!success) {
      _showSnack(auth.errorMessage ?? 'Unable to complete email sign-in.');
    }
  }

  Future<void> _signInWithApple() async {
    final auth = context.read<AuthProvider>();
    final success = await auth.loginWithApple();
    if (!mounted) {
      return;
    }

    if (!success) {
      _showSnack(auth.errorMessage ?? 'Apple sign-in failed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Stack(
        children: [
          Positioned(
            top: -120,
            right: -100,
            child: _buildGlow(300, AppTheme.primary.withOpacity(0.12)),
          ),
          Positioned(
            left: -120,
            bottom: 120,
            child: _buildGlow(260, AppTheme.secondary.withOpacity(0.12)),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/images/tago-logo-no-caption.png',
                      height: 78,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Welcome',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _appleAvailable
                        ? 'Use your mobile number, email link, or Apple ID to continue.'
                        : 'Use your mobile number or email link to continue.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.66),
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _MethodButton(
                            label: 'Mobile',
                            selected: _selectedMethod == _AuthMethod.phone,
                            onTap: () => setState(
                                () => _selectedMethod = _AuthMethod.phone),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MethodButton(
                            label: 'Email',
                            selected: _selectedMethod == _AuthMethod.email,
                            onTap: () => setState(
                                () => _selectedMethod = _AuthMethod.email),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: _selectedMethod == _AuthMethod.phone
                        ? _PhoneAuthCard(
                            key: const ValueKey<String>('phone'),
                            phoneController: _phoneController,
                            otpController: _otpController,
                            phoneFocusNode: _phoneFocusNode,
                            otpFocusNode: _otpFocusNode,
                            isLoading: auth.isLoading,
                            otpRequested: auth.otpRequested,
                            resendSeconds: _resendSeconds,
                            onSendOtp: _sendOtp,
                            onVerifyOtp: _verifyOtp,
                            onResendOtp: _resendOtp,
                          )
                        : _EmailAuthCard(
                            key: const ValueKey<String>('email'),
                            emailController: _emailController,
                            linkController: _emailLinkController,
                            isLoading: auth.isLoading,
                            linkSent: auth.magicLinkSent,
                            onSendLink: _sendMagicLink,
                            onCompleteLink: _completeMagicLink,
                          ),
                  ),
                  if (_appleAvailable) ...[
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'or continue with',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.42),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: auth.isLoading ? null : _signInWithApple,
                        icon: const Icon(Icons.apple_rounded),
                        label: const Text('Continue with Apple'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withOpacity(0.18),
                          ),
                          backgroundColor: Colors.white.withOpacity(0.05),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlow(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color,
            blurRadius: size,
            spreadRadius: size * 0.42,
          ),
        ],
      ),
    );
  }
}

class _MethodButton extends StatelessWidget {
  const _MethodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor:
            selected ? AppTheme.primary : Colors.white.withOpacity(0.04),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      child: Text(label),
    );
  }
}

class _PhoneAuthCard extends StatelessWidget {
  const _PhoneAuthCard({
    super.key,
    required this.phoneController,
    required this.otpController,
    required this.phoneFocusNode,
    required this.otpFocusNode,
    required this.isLoading,
    required this.otpRequested,
    required this.resendSeconds,
    required this.onSendOtp,
    required this.onVerifyOtp,
    required this.onResendOtp,
  });

  final TextEditingController phoneController;
  final TextEditingController otpController;
  final FocusNode phoneFocusNode;
  final FocusNode otpFocusNode;
  final bool isLoading;
  final bool otpRequested;
  final int resendSeconds;
  final VoidCallback onSendOtp;
  final VoidCallback onVerifyOtp;
  final VoidCallback onResendOtp;

  @override
  Widget build(BuildContext context) {
    return _AuthCard(
      title: otpRequested ? 'Verify your mobile number' : 'Sign in with mobile',
      subtitle: otpRequested ? 'Enter the code we sent to your number.' : '',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AuthField(
            controller: phoneController,
            focusNode: phoneFocusNode,
            hint: '+91 98765 43210',
            icon: Icons.phone_iphone_rounded,
            keyboardType: TextInputType.phone,
            readOnly: otpRequested,
          ),
          if (otpRequested) ...[
            const SizedBox(height: 14),
            _AuthField(
              controller: otpController,
              focusNode: otpFocusNode,
              hint: 'Enter 6-digit OTP',
              icon: Icons.lock_outline_rounded,
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed:
                  isLoading ? null : (otpRequested ? onVerifyOtp : onSendOtp),
              child: isLoading
                  ? const AiSparkLoading(
                      compact: true,
                      color: Colors.white,
                      size: 18,
                    )
                  : Text(otpRequested ? 'Verify OTP' : 'Send OTP'),
            ),
          ),
          if (otpRequested) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: isLoading || resendSeconds > 0 ? null : onResendOtp,
                child: Text(
                  resendSeconds > 0
                      ? 'Resend OTP in ${resendSeconds}s'
                      : 'Resend OTP',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmailAuthCard extends StatelessWidget {
  const _EmailAuthCard({
    super.key,
    required this.emailController,
    required this.linkController,
    required this.isLoading,
    required this.linkSent,
    required this.onSendLink,
    required this.onCompleteLink,
  });

  final TextEditingController emailController;
  final TextEditingController linkController;
  final bool isLoading;
  final bool linkSent;
  final VoidCallback onSendLink;
  final VoidCallback onCompleteLink;

  @override
  Widget build(BuildContext context) {
    return _AuthCard(
      title: 'Sign in with email link',
      subtitle: '',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AuthField(
            controller: emailController,
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isLoading ? null : onSendLink,
              child: isLoading
                  ? const AiSparkLoading(
                      compact: true,
                      color: Colors.white,
                      size: 18,
                    )
                  : const Text('Send Sign-In Link'),
            ),
          ),
          if (linkSent) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.secondary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppTheme.secondary.withOpacity(0.22),
                ),
              ),
              child: Text(
                'Open the email link on this device, or paste the full link below to finish sign-in.',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.82),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 14),
            _AuthField(
              controller: linkController,
              hint: 'Paste email sign-in link',
              icon: Icons.link_rounded,
              keyboardType: TextInputType.url,
              minLines: 2,
              maxLines: 3,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: isLoading ? null : onCompleteLink,
                child: const Text('Continue with Email Link'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: Colors.white.withOpacity(0.06),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withOpacity(0.66),
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.hint,
    required this.icon,
    this.focusNode,
    this.keyboardType,
    this.minLines = 1,
    this.maxLines = 1,
    this.readOnly = false,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final int minLines;
  final int maxLines;
  final bool readOnly;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboardType,
      minLines: minLines,
      maxLines: maxLines,
      readOnly: readOnly,
      style: const TextStyle(color: Colors.white, fontSize: 16),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.32)),
        prefixIcon: Icon(
          icon,
          size: 22,
          color: Colors.white.withOpacity(0.34),
        ),
        suffixIcon: readOnly
            ? Icon(
                Icons.lock_outline_rounded,
                size: 20,
                color: Colors.white.withOpacity(0.34),
              )
            : null,
        filled: true,
        fillColor: Colors.white.withOpacity(readOnly ? 0.035 : 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
