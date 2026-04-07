import '../models/user_model.dart';

class AuthService {
  final Map<String, _AuthRecord> _accounts = <String, _AuthRecord>{};
  UserModel? _currentUser;

  UserModel? get currentUser => _currentUser;

  Future<UserModel> signUp({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));

    final normalizedEmail = email.trim().toLowerCase();
    if (_accounts.containsKey(normalizedEmail)) {
      throw Exception('Account already exists for this email');
    }

    final now = DateTime.now().microsecondsSinceEpoch;
    final userId = 'user_$now';
    final displayName = _nameFromEmail(normalizedEmail);

    final user = UserModel(
      id: userId,
      authEmail: normalizedEmail,
      name: displayName,
      company: 'Your Company',
      role: 'Your Role',
      phone: '+1 ',
      phoneAlt: '',
      email: normalizedEmail,
      website: 'https://',
      linkedin: 'https://linkedin.com/in/',
    );

    _accounts[normalizedEmail] = _AuthRecord(password: password, user: user);
    _currentUser = user;
    return user;
  }

  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));

    final normalizedEmail = email.trim().toLowerCase();
    final account = _accounts[normalizedEmail];
    if (account == null || account.password != password) {
      throw Exception('Invalid email or password');
    }

    _currentUser = account.user;
    return account.user;
  }

  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    _currentUser = null;
  }

  Future<void> updateCurrentUser(UserModel user) async {
    final account = _accounts[user.authEmail];
    if (account != null) {
      _accounts[user.authEmail] =
          _AuthRecord(password: account.password, user: user);
    }
    _currentUser = user;
  }

  String _nameFromEmail(String email) {
    final localPart = email.split('@').first;
    if (localPart.isEmpty) {
      return 'New User';
    }
    return '${localPart[0].toUpperCase()}${localPart.substring(1)}';
  }
}

class _AuthRecord {
  const _AuthRecord({
    required this.password,
    required this.user,
  });

  final String password;
  final UserModel user;
}
