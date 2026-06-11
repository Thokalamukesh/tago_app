import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../providers/auth_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController(text: '+91 ');
  final _otpController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneFocusNode = FocusNode();
  final _otpFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();

  Timer? _resendTimer;
  int _resendSeconds = 0;
  bool _appleAvailable = false;
  bool _emailSignupMode = false;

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
    _passwordController.dispose();
    _phoneFocusNode.dispose();
    _otpFocusNode.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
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

  void _changeMobileNumber() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 0);
    _otpController.clear();
    context.read<AuthProvider>().resetPhoneOtpFlow(
          phoneNumber: _normalizedPhone(),
        );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _phoneFocusNode.requestFocus();
      }
    });
  }

  Future<void> _signInWithGoogle() async {
    final auth = context.read<AuthProvider>();
    final success = await auth.loginWithGoogle();
    if (!mounted) {
      return;
    }

    if (!success) {
      _showSnack(auth.errorMessage ?? 'Google sign-in failed.');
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

  bool _isEmailValid(String email) {
    return RegExp(r'^[\w\-.]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(email);
  }

  Future<void> _submitEmailAuth() async {
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (!_isEmailValid(email)) {
      _showSnack('Enter a valid email address.');
      _emailFocusNode.requestFocus();
      return;
    }
    if (password.length < 6) {
      _showSnack('Password must be at least 6 characters.');
      _passwordFocusNode.requestFocus();
      return;
    }

    final auth = context.read<AuthProvider>();
    final success = _emailSignupMode
        ? await auth.signup(email: email, password: password)
        : await auth.login(email: email, password: password);
    if (!mounted) {
      return;
    }

    if (!success) {
      _showSnack(
        auth.errorMessage ??
            (_emailSignupMode
                ? 'Unable to create account.'
                : 'Email sign-in failed.'),
      );
    }
  }

  void _toggleEmailMode() {
    setState(() => _emailSignupMode = !_emailSignupMode);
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
                    '',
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
                        ? ''
                        : 'Use your mobile number or Google account to continue.',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.66),
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 28),
                  _PhoneAuthCard(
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
                    onChangeNumber: _changeMobileNumber,
                  ),
                  const SizedBox(height: 16),
                  _EmailAuthCard(
                    emailController: _emailController,
                    passwordController: _passwordController,
                    emailFocusNode: _emailFocusNode,
                    passwordFocusNode: _passwordFocusNode,
                    isLoading: auth.isLoading,
                    isSignupMode: _emailSignupMode,
                    onSubmit: _submitEmailAuth,
                    onToggleMode: _toggleEmailMode,
                  ),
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
                      onPressed: auth.isLoading ? null : _signInWithGoogle,
                      icon: const _GoogleMark(),
                      label: const Text('Continue with Google'),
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
                  if (_appleAvailable) ...[
                    const SizedBox(height: 12),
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

class _PhoneAuthCard extends StatelessWidget {
  const _PhoneAuthCard({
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
    required this.onChangeNumber,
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
  final VoidCallback onChangeNumber;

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
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: isLoading ? null : onChangeNumber,
                child: const Text('Change mobile number'),
              ),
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
    required this.emailController,
    required this.passwordController,
    required this.emailFocusNode,
    required this.passwordFocusNode,
    required this.isLoading,
    required this.isSignupMode,
    required this.onSubmit,
    required this.onToggleMode,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final FocusNode emailFocusNode;
  final FocusNode passwordFocusNode;
  final bool isLoading;
  final bool isSignupMode;
  final VoidCallback onSubmit;
  final VoidCallback onToggleMode;

  @override
  Widget build(BuildContext context) {
    return _AuthCard(
      title: isSignupMode ? 'Create account with email' : 'Sign in with email',
      subtitle: isSignupMode
          ? 'Use email if OTP is not available on your device.'
          : 'Already have an email account? Continue here.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AuthField(
            controller: emailController,
            focusNode: emailFocusNode,
            hint: 'you@example.com',
            icon: Icons.email_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          _AuthField(
            controller: passwordController,
            focusNode: passwordFocusNode,
            hint: 'Password',
            icon: Icons.lock_outline_rounded,
            obscureText: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => isLoading ? null : onSubmit(),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isLoading ? null : onSubmit,
              child: isLoading
                  ? const AiSparkLoading(
                      compact: true,
                      color: Colors.white,
                      size: 18,
                    )
                  : Text(isSignupMode ? 'Create Account' : 'Sign In'),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: isLoading ? null : onToggleMode,
              child: Text(
                isSignupMode
                    ? 'Already have an account? Sign in'
                    : 'New here? Create email account',
              ),
            ),
          ),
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

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Text(
        'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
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
    this.readOnly = false,
    this.autofocus = false,
    this.obscureText = false,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool readOnly;
  final bool autofocus;
  final bool obscureText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboardType,
      readOnly: readOnly,
      obscureText: obscureText,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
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
