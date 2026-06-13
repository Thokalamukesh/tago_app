import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with WidgetsBindingObserver {
  final _phoneController = TextEditingController(text: '+91 ');
  final _phoneFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      context.read<AuthProvider>().syncCurrentUserFromRepository();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _phoneController.dispose();
    _phoneFocusNode.dispose();
    super.dispose();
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
      if (auth.currentUser != null) {
        return;
      }
      _phoneFocusNode.unfocus();
      _showSnack('OTP sent successfully.');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OtpVerificationScreen(phoneNumber: phone),
        ),
      );
      if (mounted && context.read<AuthProvider>().currentUser == null) {
        context.read<AuthProvider>().resetPhoneOtpFlow(phoneNumber: phone);
      }
    } else {
      _showSnack(auth.errorMessage ?? 'Unable to send OTP.');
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
                  const Center(
                    child: Text(
                      'Sign in with mobile',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Enter your mobile number to receive a secure OTP.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.66),
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _PhoneAuthCard(
                    phoneController: _phoneController,
                    phoneFocusNode: _phoneFocusNode,
                    isLoading: auth.isLoading,
                    onSendOtp: _sendOtp,
                  ),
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
    required this.phoneFocusNode,
    required this.isLoading,
    required this.onSendOtp,
  });

  final TextEditingController phoneController;
  final FocusNode phoneFocusNode;
  final bool isLoading;
  final VoidCallback onSendOtp;

  @override
  Widget build(BuildContext context) {
    return _AuthCard(
      title: 'Mobile number',
      subtitle: 'Use your country code so we can send the OTP correctly.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AuthField(
            controller: phoneController,
            focusNode: phoneFocusNode,
            hint: '+91 98765 43210',
            icon: Icons.phone_iphone_rounded,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSendOtp(),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: isLoading ? null : onSendOtp,
              child: isLoading
                  ? const AiSparkLoading(
                      compact: true,
                      color: Colors.white,
                      size: 18,
                    )
                  : const Text('Send OTP'),
            ),
          ),
        ],
      ),
    );
  }
}

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({super.key, required this.phoneNumber});

  final String phoneNumber;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen>
    with WidgetsBindingObserver {
  final _otpController = TextEditingController();
  final _otpFocusNode = FocusNode();
  Timer? _resendTimer;
  int _resendSeconds = 30;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startResendTimer(rebuild: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _otpFocusNode.requestFocus();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      context.read<AuthProvider>().syncCurrentUserFromRepository();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resendTimer?.cancel();
    _otpController.dispose();
    _otpFocusNode.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _startResendTimer({bool rebuild = true}) {
    _resendTimer?.cancel();
    if (rebuild) {
      setState(() => _resendSeconds = 30);
    } else {
      _resendSeconds = 30;
    }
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

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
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
      _otpController.clear();
      _startResendTimer();
      _showSnack('OTP resent.');
    } else {
      _showSnack(auth.errorMessage ?? 'Unable to resend OTP.');
    }
  }

  void _changeMobileNumber() {
    _resendTimer?.cancel();
    context.read<AuthProvider>().resetPhoneOtpFlow(
          phoneNumber: widget.phoneNumber,
        );
    Navigator.of(context).pop();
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
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: _changeMobileNumber,
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: Colors.white,
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Image.asset(
                      'assets/images/tago-logo-no-caption.png',
                      height: 72,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const Center(
                    child: Text(
                      'Enter OTP',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'We sent a 6-digit code to ${widget.phoneNumber}.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.66),
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Complete reCAPTCHA if it opens, then continue here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.accent.withOpacity(0.92),
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _AuthCard(
                    title: 'Verify your mobile number',
                    subtitle:
                        'The code expires shortly. You can resend it if needed.',
                    child: Column(
                      children: [
                        _AuthField(
                          controller: _otpController,
                          focusNode: _otpFocusNode,
                          hint: '6-digit OTP',
                          icon: Icons.lock_outline_rounded,
                          keyboardType: TextInputType.number,
                          autofocus: true,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _verifyOtp(),
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed:
                                auth.isLoading ? null : _changeMobileNumber,
                            child: const Text('Change mobile number'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: auth.isLoading ? null : _verifyOtp,
                            child: auth.isLoading
                                ? const AiSparkLoading(
                                    compact: true,
                                    color: Colors.white,
                                    size: 18,
                                  )
                                : const Text('Verify OTP'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: auth.isLoading || _resendSeconds > 0
                                ? null
                                : _resendOtp,
                            child: Text(
                              _resendSeconds > 0
                                  ? 'Resend OTP in ${_resendSeconds}s'
                                  : 'Resend OTP',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboardType,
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
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
