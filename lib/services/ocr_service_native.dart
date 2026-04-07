import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../models/ocr_contact_data.dart';

class OcrService {
  final ImagePicker _imagePicker = ImagePicker();

  Future<OcrContactData?> scanBusinessCardFromCamera() async {
    return _scan(source: ImageSource.camera);
  }

  Future<OcrContactData?> scanBusinessCardFromGallery() async {
    return _scan(source: ImageSource.gallery);
  }

  Future<OcrContactData?> scanBusinessCardFromFile(String path) async {
    return _scanFromPath(path);
  }

  Future<OcrContactData?> _scan({required ImageSource source}) async {
    final image = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
    );

    if (image == null) {
      return null;
    }

    return _scanFromPath(image.path);
  }

  Future<OcrContactData?> _scanFromPath(String path) async {
    final inputImage = InputImage.fromFilePath(path);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognizedText = await recognizer.processImage(inputImage);
      return extractContactFromText(recognizedText.text);
    } finally {
      await recognizer.close();
    }
  }

  OcrContactData extractContactFromText(String text) {
    final lines = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final emailRegex = RegExp(
      r'[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}',
      caseSensitive: false,
    );
    final spacedEmailRegex = RegExp(
      r'([A-Z0-9._%+-]+)\s*@\s*([A-Z0-9.-]+)\s*\.\s*([A-Z]{2,})',
      caseSensitive: false,
    );
    final phoneRegex = RegExp(r'(?:\+?\d(?:[\s().-]*\d){7,14})');
    final urlRegex = RegExp(
      r'((?:https?:\/\/)?(?:www\.)?[A-Z0-9][A-Z0-9.-]+\.[A-Z]{2,}(?:\/[^\s]*)?)',
      caseSensitive: false,
    );
    final linkedinRegex = RegExp(
      r'((?:https?:\/\/)?(?:www\.)?linkedin\.com\/[^\s]+)',
      caseSensitive: false,
    );
    final instagramUrlRegex = RegExp(
      r'((?:https?:\/\/)?(?:www\.)?instagram\.com\/[A-Z0-9._]+)',
      caseSensitive: false,
    );
    final facebookUrlRegex = RegExp(
      r'((?:https?:\/\/)?(?:www\.)?facebook\.com\/[A-Z0-9._-]+)',
      caseSensitive: false,
    );
    final handleRegex = RegExp(r'@([A-Z0-9._]{2,30})', caseSensitive: false);
    final rawJoinedText = lines.join(' ');
    final normalizedJoinedText = _normalizeDetectableText(rawJoinedText);
    final compactJoinedText = _compactDetectableText(rawJoinedText);

    String? name;
    String? company;
    String? role;
    String? address;
    String? email;
    final phoneList = <String>[];
    final phoneKeys = <String>{};
    String? website;
    String? linkedin;
    String? instagram;
    String? facebook;
    final nameCandidates = <String>[];

    for (final line in lines) {
      final lowerLine = line.toLowerCase();
      final normalizedLine = _normalizeDetectableText(line);
      final compactLine = _compactDetectableText(line);
      final candidates = <String>[line, normalizedLine, compactLine];

      email ??= _extractEmail(candidates, emailRegex, spacedEmailRegex);
      for (final candidate in candidates) {
        for (final m in phoneRegex.allMatches(candidate)) {
          _appendPhoneMatch(
            phoneList: phoneList,
            phoneKeys: phoneKeys,
            rawValue: m.group(0) ?? '',
          );
        }
        break; // only process original line form to avoid duplicates from normalized
      }

      if (linkedin == null) {
        final match = _extractFirst(candidates, linkedinRegex);
        if (match != null) {
          linkedin = _normalizeUrl(match);
        } else if (lowerLine.contains('linkedin')) {
          final handle = _extractSocialHandle(
            line: line,
            keywordRegex: RegExp(r'linkedin', caseSensitive: false),
            handleRegex: handleRegex,
          );
          if (handle != null && handle.isNotEmpty) {
            linkedin = _normalizeLinkedIn(handle);
          }
        }
      }

      if (instagram == null) {
        final urlMatch = _extractFirst(candidates, instagramUrlRegex);
        if (urlMatch != null) {
          instagram = _normalizeUrl(urlMatch);
        } else if (lowerLine.contains('instagram') ||
            lowerLine.contains('insta')) {
          final handle = _extractSocialHandle(
            line: line,
            keywordRegex: RegExp(r'instagram|insta|ig\b', caseSensitive: false),
            handleRegex: handleRegex,
          );
          if (handle != null) {
            instagram = 'https://instagram.com/$handle';
          }
        }
      }

      if (facebook == null) {
        final urlMatch = _extractFirst(candidates, facebookUrlRegex);
        if (urlMatch != null) {
          facebook = _normalizeUrl(urlMatch);
        } else if (lowerLine.contains('facebook') ||
            lowerLine.startsWith('fb ')) {
          final handle = _extractSocialHandle(
            line: line,
            keywordRegex: RegExp(r'facebook|fb\b', caseSensitive: false),
            handleRegex: handleRegex,
          );
          if (handle != null) {
            facebook = 'https://facebook.com/$handle';
          }
        }
      }

      if (website == null) {
        final match = _extractWebsite(candidates, urlRegex);
        if (match != null) {
          website = match;
        }
      }

      final isMetaLine = line.contains('@') ||
          phoneRegex.hasMatch(line) ||
          urlRegex.hasMatch(line);

      if (!isMetaLine && role == null && _looksLikeRoleLine(line)) {
        role = line;
      }

      if (!isMetaLine && company == null && _looksLikeCompanyLine(line)) {
        company = line;
      }

      if (!isMetaLine && address == null && _looksLikeAddressLine(line)) {
        address = line;
      }

      if (!isMetaLine && _looksLikeNameCandidate(line, phoneRegex, urlRegex)) {
        nameCandidates.add(line);
      }
    }

    email ??= _extractEmail(
      <String>[rawJoinedText, normalizedJoinedText, compactJoinedText],
      emailRegex,
      spacedEmailRegex,
    );
    if (phoneList.isEmpty) {
      for (final m in phoneRegex.allMatches(rawJoinedText)) {
        _appendPhoneMatch(
          phoneList: phoneList,
          phoneKeys: phoneKeys,
          rawValue: m.group(0) ?? '',
        );
      }
    }
    final phone = phoneList.isNotEmpty ? phoneList[0] : null;
    final phoneAlt = phoneList.length > 1 ? phoneList[1] : null;

    linkedin ??= _extractSocialUrl(
      <String>[rawJoinedText, normalizedJoinedText, compactJoinedText],
      linkedinRegex,
    );
    instagram ??= _extractSocialUrl(
      <String>[rawJoinedText, normalizedJoinedText, compactJoinedText],
      instagramUrlRegex,
    );
    facebook ??= _extractSocialUrl(
      <String>[rawJoinedText, normalizedJoinedText, compactJoinedText],
      facebookUrlRegex,
    );
    website ??= _extractWebsite(
      <String>[rawJoinedText, normalizedJoinedText, compactJoinedText],
      urlRegex,
    );
    name = _selectBestNameCandidate(nameCandidates);

    return OcrContactData(
      name: name,
      company: company,
      role: role,
      address: address,
      phone: phone,
      phoneAlt: phoneAlt,
      email: email,
      website: website,
      linkedin: linkedin,
      instagram: instagram,
      facebook: facebook,
      rawText: text,
    );
  }

  bool _looksLikeRoleLine(String line) {
    final lower = line.toLowerCase();
    const roleHints = <String>[
      'founder',
      'co-founder',
      'ceo',
      'cto',
      'cmo',
      'manager',
      'director',
      'lead',
      'engineer',
      'developer',
      'designer',
      'consultant',
      'marketing',
      'sales',
      'recruiter',
      'analyst',
      'officer',
      'specialist',
      'president',
      'intern',
      'student',
      'owner',
    ];

    if (line.trim().split(RegExp(r'\s+')).length > 8) {
      return false;
    }
    return roleHints.any(lower.contains);
  }

  bool _looksLikeCompanyLine(String line) {
    final lower = line.toLowerCase();
    const companyHints = <String>[
      'pvt',
      'ltd',
      'llc',
      'inc',
      'corp',
      'tech',
      'company',
      'technologies',
      'technology',
      'solutions',
      'systems',
      'group',
      'labs',
      'studio',
      'software',
      'services',
      'enterprise',
      'industries',
      'ventures',
    ];

    if (line.trim().split(RegExp(r'\s+')).length > 8) {
      return false;
    }
    return companyHints.any(lower.contains);
  }

  bool _looksLikeAddressLine(String line) {
    final lower = line.toLowerCase();
    final hasDigit = RegExp(r'\d').hasMatch(line);
    const addressHints = <String>[
      'street',
      'st',
      'road',
      'rd',
      'avenue',
      'ave',
      'lane',
      'ln',
      'suite',
      'floor',
      'building',
      'block',
      'sector',
      'city',
      'state',
      'zip',
      'pin',
      'india',
      'usa',
    ];

    if (!hasDigit && !line.contains(',')) {
      return false;
    }
    return addressHints.any((hint) => RegExp('\\b$hint\\b').hasMatch(lower));
  }

  bool _looksLikeNameCandidate(
    String line,
    RegExp phoneRegex,
    RegExp urlRegex,
  ) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    if (trimmed.split(RegExp(r'\s+')).length > 4) {
      return false;
    }
    if (trimmed.contains('@') ||
        phoneRegex.hasMatch(trimmed) ||
        urlRegex.hasMatch(trimmed)) {
      return false;
    }
    if (_looksLikeRoleLine(trimmed) ||
        _looksLikeCompanyLine(trimmed) ||
        _looksLikeAddressLine(trimmed)) {
      return false;
    }
    return RegExp(r"^[A-Za-z .'-]+$").hasMatch(trimmed);
  }

  String? _selectBestNameCandidate(List<String> candidates) {
    if (candidates.isEmpty) {
      return null;
    }

    final preferredCandidates =
        candidates.where((line) => RegExp(r'[a-z]').hasMatch(line)).toList();
    final pool = preferredCandidates.isNotEmpty
        ? preferredCandidates
        : candidates.toList();

    var best = pool.first.trim();
    var bestScore = _scoreNameCandidate(best);
    for (final candidate in pool.skip(1)) {
      final trimmed = candidate.trim();
      final score = _scoreNameCandidate(trimmed);
      if (score > bestScore) {
        best = trimmed;
        bestScore = score;
      }
    }

    return best.isEmpty ? null : best;
  }

  int _scoreNameCandidate(String line) {
    final trimmed = line.trim();
    final words =
        trimmed.split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
    final wordCount = words.length;
    final hasLowercase = RegExp(r'[a-z]').hasMatch(trimmed);
    final isAllCaps = !hasLowercase && RegExp(r'[A-Z]').hasMatch(trimmed);
    final isTitleCase =
        words.isNotEmpty && words.every((word) => _isTitleCaseWord(word));
    final lettersOnly = trimmed.replaceAll(RegExp(r'[^A-Za-z]'), '');

    var score = 0;
    if (wordCount == 2 || wordCount == 3) {
      score += 6;
    } else if (wordCount == 4) {
      score += 3;
    } else if (wordCount == 1) {
      score -= 2;
    }

    if (hasLowercase) {
      score += 8;
    }
    if (isTitleCase) {
      score += 6;
    }
    if (isAllCaps) {
      score -= 5;
    }
    if (trimmed.length >= 5 && trimmed.length <= 30) {
      score += 2;
    }
    if (trimmed.length < 4) {
      score -= 10;
    }
    if (lettersOnly.length <= 3) {
      score -= 6;
    }
    if (RegExp(r'\b(card|logo|brand|digital)\b', caseSensitive: false)
        .hasMatch(trimmed)) {
      score -= 4;
    }

    return score;
  }

  bool _isTitleCaseWord(String word) {
    final letters = word.replaceAll(RegExp(r'[^A-Za-z]'), '');
    if (letters.isEmpty) {
      return false;
    }
    if (letters.length == 1) {
      return true;
    }
    return letters[0] == letters[0].toUpperCase() &&
        letters.substring(1) == letters.substring(1).toLowerCase();
  }

  String? _extractFirst(List<String> candidates, RegExp regex) {
    for (final candidate in candidates) {
      final match = regex.firstMatch(candidate)?.group(0);
      if (match != null && match.trim().isNotEmpty) {
        return _sanitizeToken(match);
      }
    }
    return null;
  }

  String? _extractEmail(
    List<String> candidates,
    RegExp emailRegex,
    RegExp spacedEmailRegex,
  ) {
    final plain = _extractFirst(candidates, emailRegex);
    if (plain != null) {
      return plain;
    }

    for (final candidate in candidates) {
      final match = spacedEmailRegex.firstMatch(candidate);
      if (match == null) {
        continue;
      }

      final local = _sanitizeToken(match.group(1) ?? '');
      final domain = _sanitizeToken(match.group(2) ?? '');
      final tld = _sanitizeToken(match.group(3) ?? '');
      if (local.isEmpty || domain.isEmpty || tld.isEmpty) {
        continue;
      }
      return '$local@$domain.$tld'.toLowerCase();
    }
    return null;
  }

  String? _extractSocialUrl(List<String> candidates, RegExp regex) {
    final value = _extractFirst(candidates, regex);
    return value == null ? null : _normalizeUrl(value);
  }

  String? _extractWebsite(List<String> candidates, RegExp regex) {
    for (final candidate in candidates) {
      for (final match in regex.allMatches(candidate)) {
        final raw = match.group(0);
        if (raw == null || raw.trim().isEmpty) {
          continue;
        }
        if (_isEmailFragment(candidate, match)) {
          continue;
        }
        if (match.end < candidate.length && candidate[match.end] == '@') {
          continue;
        }
        if (match.start > 0 && candidate[match.start - 1] == '@') {
          continue;
        }

        final normalized = _normalizeUrl(raw);
        if (!_isSocialUrl(normalized) && !normalized.contains('@')) {
          return normalized;
        }
      }
    }
    return null;
  }

  bool _isEmailFragment(String candidate, RegExpMatch match) {
    final atIndex = candidate.indexOf('@');
    if (atIndex < 0) {
      return false;
    }

    if (match.end <= atIndex) {
      final between = candidate.substring(match.end, atIndex);
      return RegExp(r'^[\s._-]*$').hasMatch(between);
    }

    if (match.start > atIndex) {
      final between = candidate.substring(atIndex + 1, match.start);
      return RegExp(r'^[\s._-]*$').hasMatch(between);
    }

    return false;
  }

  String? _extractSocialHandle({
    required String line,
    required RegExp keywordRegex,
    required RegExp handleRegex,
  }) {
    if (!keywordRegex.hasMatch(line)) {
      return null;
    }

    final atHandle = handleRegex.firstMatch(line)?.group(1);
    if (atHandle != null && atHandle.trim().isNotEmpty) {
      return atHandle.trim();
    }

    final withoutKeyword = line
        .replaceAll(keywordRegex, '')
        .replaceAll(RegExp(r'[:|/\\-]'), ' ')
        .trim();
    final plainHandle = RegExp(
      r'\b[A-Z0-9._-]{3,40}\b',
      caseSensitive: false,
    ).firstMatch(withoutKeyword)?.group(0);
    return plainHandle?.trim();
  }

  String _normalizeLinkedIn(String value) {
    final trimmed = _sanitizeToken(value).replaceFirst(RegExp(r'^@+'), '');
    if (trimmed.contains('linkedin.com')) {
      return _normalizeUrl(trimmed);
    }

    final path = trimmed.replaceFirst(RegExp(r'^/+'), '');
    if (path.startsWith('in/') || path.startsWith('company/')) {
      return 'https://linkedin.com/$path';
    }
    return 'https://linkedin.com/in/$path';
  }

  String _normalizeDetectableText(String raw) {
    var value = raw.trim();
    value = value.replaceAll(RegExp(r'\s+'), ' ');
    value = value.replaceAll(RegExp(r'\bdot\b', caseSensitive: false), '.');
    value = value.replaceAll(RegExp(r'\bslash\b', caseSensitive: false), '/');
    value = value.replaceAll(RegExp(r'\bat\b', caseSensitive: false), '@');
    value = value.replaceAllMapped(
      RegExp(r'\s*([@./:_-])\s*'),
      (match) => match.group(1) ?? '',
    );
    value = value.replaceAll('http//', 'http://');
    value = value.replaceAll('https//', 'https://');
    value = value.replaceAllMapped(
      RegExp(r'\bwww\s+([A-Z0-9])', caseSensitive: false),
      (match) => 'www.${match.group(1)}',
    );
    return value;
  }

  String _compactDetectableText(String raw) {
    return _normalizeDetectableText(raw).replaceAll(RegExp(r'\s+'), '');
  }

  void _appendPhoneMatch({
    required List<String> phoneList,
    required Set<String> phoneKeys,
    required String rawValue,
  }) {
    final raw = _sanitizeToken(rawValue);
    if (raw.isEmpty) {
      return;
    }

    final key = _normalizePhoneKey(raw);
    if (key.length < 8 || !phoneKeys.add(key)) {
      return;
    }

    phoneList.add(raw);
  }

  String _normalizePhoneKey(String raw) {
    final hasPlus = raw.trim().startsWith('+');
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) {
      return '';
    }
    return hasPlus ? '+$digits' : digits;
  }

  String _sanitizeToken(String value) {
    return value.trim().replaceAll(RegExp(r'^[()<>]+|[()<>.,;]+$'), '');
  }

  String _normalizeUrl(String raw) {
    var value = _sanitizeToken(raw);
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    return 'https://$value';
  }

  bool _isSocialUrl(String value) {
    final lower = value.toLowerCase();
    return lower.contains('linkedin.com') ||
        lower.contains('instagram.com') ||
        lower.contains('facebook.com');
  }
}
