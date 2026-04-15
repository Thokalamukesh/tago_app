import 'dart:convert';

import '../models/user_model.dart';

class QrService {
  static const String _defaultPublicWebBaseUrl = 'https://tago-6b7e7.web.app';
  static const String _publicWebBaseUrl = String.fromEnvironment(
    'PUBLIC_WEB_BASE_URL',
    defaultValue: _defaultPublicWebBaseUrl,
  );
  static const String _userPrefix = 'go_card_user:';
  static const String _cardPrefix = 'go_card_card:';

  String createPayload(String userId) => '$_userPrefix$userId';

  String createCardPayload(String cardId) => '$_cardPrefix$cardId';

  String createPayloadFromUser(UserModel user) {
    final encoded = base64UrlEncode(
      utf8.encode(
        jsonEncode(<String, dynamic>{
          'id': user.id.trim(),
          'n': user.name.trim(),
          'r': user.role.trim(),
          'c': user.company.trim(),
          'p': user.phone.trim(),
          'pa': user.phoneAlt.trim(),
          'e': user.email.trim(),
          'w': user.website.trim(),
          'l': user.linkedin.trim(),
          'd': user.description.trim(),
          't': user.selectedTemplate.trim(),
          'pp': (user.profilePhotoPath ?? '').trim(),
          'a': user.appLinks,
        }),
      ),
    );
    final uri = Uri.parse(_publicWebBaseUrl).replace(
      queryParameters: <String, String>{'card': encoded},
    );
    return uri.toString();
  }

  UserModel? parseUserFromPayload(String rawValue) {
    final encoded = _extractEmbeddedCardToken(rawValue) ?? rawValue.trim();
    if (encoded.isEmpty) {
      return null;
    }

    return parseUserFromCardToken(encoded);
  }

  UserModel? parseUserFromToken(String encodedToken) =>
      parseUserFromCardToken(encodedToken);

  UserModel? parseUserFromCardToken(String encodedToken) {
    final encoded = encodedToken.trim();
    if (encoded.isEmpty) {
      return null;
    }

    try {
      final decoded = utf8.decode(base64Url.decode(_normalizeBase64(encoded)));
      final json = jsonDecode(decoded);
      if (json is! Map<String, dynamic>) {
        return null;
      }

      final id = _safeText(json['i']) == ''
          ? _safeText(json['id'])
          : _safeText(json['i']);
      if (id.isEmpty) {
        return null;
      }

      final email = _safeText(json['e']);
      return UserModel(
        id: id,
        authEmail: email.isEmpty ? 'scanned@tago.local' : email,
        name: _safeText(json['n']),
        company: _safeText(json['c']),
        role: _safeText(json['r']),
        phone: _safeText(json['p']),
        phoneAlt: _safeText(json['p2']).isEmpty
            ? _safeText(json['pa'])
            : _safeText(json['p2']),
        email: email,
        website: _safeText(json['w']),
        linkedin: _safeText(json['l']),
        description: _safeText(json['d']),
        selectedTemplate: _safeText(json['t']).isEmpty
            ? _safeText(json['selectedTemplate']).isEmpty
                ? 'classic'
                : _safeText(json['selectedTemplate'])
            : _safeText(json['t']),
        profilePhotoPath: _safeNullableText(json['pp']),
        appLinks: _safeStringMap(json['a']),
      );
    } catch (_) {
      return null;
    }
  }

  String? parseUserId(String rawValue) {
    final value = rawValue.trim();
    if (value.isEmpty) {
      return null;
    }

    final parsedUser = parseUserFromPayload(value);
    if (parsedUser != null) {
      return parsedUser.id.trim().isEmpty ? null : parsedUser.id.trim();
    }

    if (value.startsWith(_userPrefix)) {
      final id = value.substring(_userPrefix.length).trim();
      return id.isEmpty ? null : id;
    }

    if (value.startsWith(_cardPrefix)) {
      final cardId = value.substring(_cardPrefix.length).trim();
      if (cardId.isEmpty) {
        return null;
      }
      return _ownerIdFor(cardId);
    }

    final embeddedToken = _extractEmbeddedCardToken(value);
    if (embeddedToken != null && embeddedToken.isNotEmpty) {
      return parseUserId(embeddedToken);
    }

    // Accept plain userId as fallback only when it looks like an id.
    final looksLikeId = RegExp(r'^[a-zA-Z0-9_\-\.]{3,120}$').hasMatch(value);
    if (looksLikeId) {
      return value;
    }
    return null;
  }

  String? parseCardId(String rawValue) {
    final value = rawValue.trim();
    if (value.isEmpty) {
      return null;
    }

    if (value.startsWith(_cardPrefix)) {
      final id = value.substring(_cardPrefix.length).trim();
      return id.isEmpty ? null : id;
    }

    final embeddedToken = _extractEmbeddedCardToken(value);
    if (embeddedToken != null && embeddedToken.isNotEmpty) {
      return parseCardId(embeddedToken);
    }

    if (parseUserFromCardToken(value) != null) {
      return parseUserId(value);
    }

    return null;
  }

  String? extractPublicCardTokenFromUrl(String rawUrl) {
    final parsedUri = Uri.tryParse(rawUrl.trim());
    if (parsedUri == null) {
      return null;
    }
    return _extractCardTokenFromUri(parsedUri);
  }

  String? _extractEmbeddedCardToken(String rawValue) {
    final value = rawValue.trim();
    if (value.isEmpty) {
      return null;
    }

    if (value.startsWith(_cardPrefix)) {
      final encoded = value.substring(_cardPrefix.length).trim();
      return encoded.isEmpty ? null : encoded;
    }

    final uri = Uri.tryParse(value);
    if (uri == null) {
      return null;
    }

    return _extractCardTokenFromUri(uri);
  }

  String? _extractCardTokenFromUri(Uri uri) {
    final directCard = uri.queryParameters['card']?.trim();
    if (directCard != null && directCard.isNotEmpty) {
      return directCard;
    }

    final fragment = uri.fragment.trim();
    if (fragment.isNotEmpty) {
      final normalized = fragment.startsWith('/') ? fragment : '/$fragment';
      final fragmentUri = Uri.tryParse(normalized);
      final fragmentCard = fragmentUri?.queryParameters['card']?.trim();
      if (fragmentCard != null && fragmentCard.isNotEmpty) {
        return fragmentCard;
      }
    }

    return null;
  }

  String _normalizeBase64(String value) {
    final normalized = value.replaceAll('-', '+').replaceAll('_', '/');
    final padding = (4 - normalized.length % 4) % 4;
    return '$normalized${'=' * padding}';
  }

  String _safeText(dynamic value) {
    if (value == null) {
      return '';
    }
    return value.toString().trim();
  }

  String? _safeNullableText(dynamic value) {
    final text = _safeText(value);
    return text.isEmpty ? null : text;
  }

  Map<String, String> _safeStringMap(dynamic value) {
    if (value is! Map) {
      return <String, String>{};
    }

    final result = <String, String>{};
    value.forEach((key, item) {
      final parsedKey = key?.toString().trim() ?? '';
      final parsedValue = item?.toString().trim() ?? '';
      if (parsedKey.isNotEmpty && parsedValue.isNotEmpty) {
        result[parsedKey] = parsedValue;
      }
    });
    return result;
  }

  String _ownerIdFor(String cardId) {
    final variantIndex = cardId.indexOf('_card_');
    if (variantIndex == -1) {
      return cardId;
    }
    return cardId.substring(0, variantIndex);
  }
}
