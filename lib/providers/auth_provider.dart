import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../repositories/auth_repository.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository) : _currentUser = _repository.currentUser;

  final IAuthRepository _repository;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  String? _pendingPhoneNumber;
  String? _pendingEmailAddress;
  bool _otpRequested = false;
  bool _magicLinkSent = false;

  // ================= GETTERS =================
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get pendingPhoneNumber => _pendingPhoneNumber;
  String? get pendingEmailAddress => _pendingEmailAddress;
  bool get otpRequested => _otpRequested;
  bool get magicLinkSent => _magicLinkSent;

  void syncCurrentUserFromRepository() {
    final user = _repository.currentUser;
    if (user == null) {
      return;
    }

    _currentUser = user;
    _pendingPhoneNumber = null;
    _pendingEmailAddress = null;
    _otpRequested = false;
    _magicLinkSent = false;
    _errorMessage = null;
    notifyListeners();
  }

  // ================= LOGIN =================
  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await _repository.signIn(email: email, password: password);
      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signup({required String email, required String password}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await _repository.signUp(email: email, password: password);
      _otpRequested = false;
      _magicLinkSent = false;
      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // ================= GOOGLE LOGIN =================
  Future<bool> loginWithGoogle() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await _repository.signInWithGoogle();
      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> loginWithApple() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await _repository.signInWithApple();
      _otpRequested = false;
      _magicLinkSent = false;
      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // ================= SEND OTP =================
  Future<bool> sendPhoneOtp({required String phoneNumber}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _repository.sendPhoneOtp(phoneNumber: phoneNumber);
      _pendingPhoneNumber = phoneNumber;

      _currentUser = _repository.currentUser;
      _otpRequested = _currentUser == null;
      if (_currentUser != null) {
        _pendingPhoneNumber = null;
      }

      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> resendPhoneOtp() async {
    final phoneNumber = _pendingPhoneNumber;
    if (phoneNumber == null || phoneNumber.trim().isEmpty) {
      _errorMessage = 'Enter your phone number first.';
      notifyListeners();
      return false;
    }
    return sendPhoneOtp(phoneNumber: phoneNumber);
  }

  void resetPhoneOtpFlow({String? phoneNumber}) {
    _pendingPhoneNumber = phoneNumber?.trim();
    _pendingEmailAddress = null;
    _otpRequested = false;
    _magicLinkSent = false;
    _errorMessage = null;
    notifyListeners();
  }

  // ================= VERIFY OTP =================
  Future<bool> verifyPhoneOtp({required String otpCode}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await _repository.verifyPhoneOtp(otpCode: otpCode);
      _pendingPhoneNumber = null;
      _otpRequested = false;
      return true;
    } catch (error) {
      final user = _repository.currentUser;
      if (user != null) {
        _currentUser = user;
        _pendingPhoneNumber = null;
        _otpRequested = false;
        return true;
      }
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> sendMagicLink({required String email}) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _repository.sendMagicLink(email: email);
      _pendingEmailAddress = email.trim();
      _magicLinkSent = true;
      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> completeMagicLinkSignIn({
    required String emailLink,
    String? email,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    final resolvedEmail = (email ?? _pendingEmailAddress ?? '').trim();
    if (resolvedEmail.isEmpty) {
      _errorMessage = 'Enter the same email address used to request the link.';
      _setLoading(false);
      return false;
    }

    try {
      _currentUser = await _repository.signInWithEmailLink(
        email: resolvedEmail,
        emailLink: emailLink.trim(),
      );
      _magicLinkSent = false;
      _pendingEmailAddress = null;
      return true;
    } catch (error) {
      _errorMessage = _formatError(error);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // ================= LOGOUT =================
  Future<void> logout() async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _repository.signOut();
      _currentUser = null;
      _pendingPhoneNumber = null;
      _pendingEmailAddress = null;
      _otpRequested = false;
      _magicLinkSent = false;
    } catch (error) {
      _errorMessage = _formatError(error);
    } finally {
      _setLoading(false);
    }
  }

  // ================= UPDATE USER =================
  Future<void> updateCurrentUser(UserModel user) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await _repository.updateCurrentUser(user);
      _currentUser = user;
    } catch (error) {
      _errorMessage = _formatError(error);
    } finally {
      _setLoading(false);
    }
  }

  // ================= HELPERS =================
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  String _formatError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }
}
