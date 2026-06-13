import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/contact_model.dart';
import '../models/lead_score.dart';

/// Generates follow-up text using randomised local templates based on real
/// contact card details. Falls back to an API when configured.
class AiService {
  static final _rng = Random();

  String _cleanMessage(String value) {
    return value
        .replaceAll('+', ' ')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  LeadScoreResult scoreLead(ContactModel contact) {
    var points = 0;
    final reasons = <String>[];

    if (contact.email.trim().isNotEmpty) {
      points += 2;
      reasons.add('email available');
    }
    if (contact.phone.trim().isNotEmpty) {
      points += 2;
      reasons.add('phone available');
    }
    if (contact.company.trim().isNotEmpty) {
      points += 1;
      reasons.add('company identified');
    }
    if (contact.role.trim().isNotEmpty) {
      points += 1;
      reasons.add('role identified');
    }
    if (contact.website.trim().isNotEmpty ||
        contact.linkedin.trim().isNotEmpty) {
      points += 2;
      reasons.add('digital presence found');
    }
    if (contact.note.trim().isNotEmpty || contact.voiceTranscripts.isNotEmpty) {
      points += 1;
      reasons.add('context captured');
    }
    if (contact.tags.isNotEmpty) {
      points += 1;
      reasons.add('tagged for follow-up');
    }

    final score = points >= 7
        ? LeadScore.high
        : points >= 4
            ? LeadScore.medium
            : LeadScore.low;
    final summary = reasons.isEmpty
        ? 'Needs more contact details to qualify properly.'
        : 'Signal based on ${reasons.join(', ')}.';

    return LeadScoreResult(score: score, summary: summary);
  }

  Future<String> generateFollowUp({
    required ContactModel contact,
    String? meetingContext,
  }) async {
    const endpoint = String.fromEnvironment('FOLLOW_UP_API');

    if (endpoint.isNotEmpty) {
      try {
        final response = await http
            .post(
              Uri.parse(endpoint),
              headers: <String, String>{'Content-Type': 'application/json'},
              body: jsonEncode(<String, String>{
                'name': contact.name,
                'company': contact.company,
                'role': contact.role,
                'email': contact.email,
                'phone': contact.phone,
                'context': meetingContext ?? 'recent conversation',
                'note': contact.note,
                'linkedin': contact.linkedin,
                'website': contact.website,
              }),
            )
            .timeout(const Duration(seconds: 5));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final parsed = _extractResponseMessage(response.body);
          if (parsed != null && parsed.trim().isNotEmpty) {
            return _cleanMessage(parsed);
          }
        }
      } catch (_) {
        // Use local fallback template.
      }
    }

    return _generateLocalMessage(contact, meetingContext);
  }

  Future<String> translateText({
    required String text,
    String targetLanguage = 'en',
  }) async {
    final value = text.trim();
    if (value.isEmpty) {
      return '';
    }

    const endpoint = String.fromEnvironment('TRANSLATE_API');
    if (endpoint.isNotEmpty) {
      try {
        final response = await http
            .post(
              Uri.parse(endpoint),
              headers: <String, String>{'Content-Type': 'application/json'},
              body: jsonEncode(<String, String>{
                'text': value,
                'targetLanguage': targetLanguage,
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final translated = _extractResponseMessage(response.body);
          if (translated != null && translated.trim().isNotEmpty) {
            return _cleanMessage(translated);
          }
        }
      } catch (_) {
        // Try the lightweight public endpoint below.
      }
    }

    try {
      final uri = Uri.https(
        'translate.googleapis.com',
        '/translate_a/single',
        <String, String>{
          'client': 'gtx',
          'sl': 'auto',
          'tl': targetLanguage,
          'dt': 't',
          'q': value,
        },
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final translated = _extractGoogleTranslateText(response.body);
        if (translated != null && translated.trim().isNotEmpty) {
          return _cleanMessage(translated);
        }
      }
    } catch (_) {
      // Fall through to original text so voice notes are still saved.
    }

    return value;
  }

  String? _extractResponseMessage(String body) {
    if (body.trim().isEmpty) {
      return null;
    }

    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final direct = decoded['message'] ??
            decoded['content'] ??
            decoded['output_text'] ??
            decoded['text'];
        if (direct is String && direct.trim().isNotEmpty) {
          return direct;
        }
      } else if (decoded is String && decoded.trim().isNotEmpty) {
        return decoded;
      }
    } catch (_) {
      return body.trim();
    }

    return body.trim().isEmpty ? null : body.trim();
  }

  String? _extractGoogleTranslateText(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! List || decoded.isEmpty || decoded.first is! List) {
        return null;
      }

      final buffer = StringBuffer();
      for (final segment in decoded.first as List<dynamic>) {
        if (segment is List && segment.isNotEmpty && segment.first is String) {
          buffer.write(segment.first as String);
        }
      }
      final translated = buffer.toString().trim();
      return translated.isEmpty ? null : translated;
    } catch (_) {
      return null;
    }
  }

  String _generateLocalMessage(ContactModel contact, String? meetingContext) {
    final name = contact.name.trim().isNotEmpty ? contact.name.trim() : 'there';
    final score = scoreLead(contact).score;

    String ctx = (meetingContext == null || meetingContext.trim().isEmpty)
        ? 'our recent conversation'
        : meetingContext.trim().replaceAll('+', ' ');

    final hasRole = contact.role.trim().isNotEmpty;
    final hasCompany = contact.company.trim().isNotEmpty;
    final hasLinkedIn = contact.linkedin.trim().isNotEmpty;
    final hasWebsite = contact.website.trim().isNotEmpty;

    final role = contact.role.trim();
    final company = contact.company.trim();
    final linkedin = contact.linkedin.trim();
    final website = contact.website.trim();

    final workLine = hasRole && hasCompany
        ? 'your work as $role at $company'
        : hasCompany
            ? 'what you do at $company'
            : hasRole
                ? 'your role as $role'
                : 'your work';

    final closingLine = hasLinkedIn
        ? "Let's connect on LinkedIn: $linkedin"
        : hasWebsite
            ? "I checked out $website and it looks great."
            : "Looking forward to keeping in touch.";
    final scoreLine = switch (score) {
      LeadScore.high =>
        'I can already see a lot of overlap in what we are building.',
      LeadScore.medium => 'I would love to explore where our work might align.',
      LeadScore.low =>
        'Happy to stay connected and learn more about your work.',
    };

    final templates = <String>[
      'Hi $name, it was great speaking with you during $ctx. I enjoyed learning more about $workLine. $scoreLine $closingLine',
      'Hello $name, following up after $ctx. I appreciated hearing more about $workLine, and I would love to stay in touch. $closingLine',
      'Hi $name, thanks again for the conversation around $ctx. Your perspective on $workLine stood out to me. $scoreLine $closingLine',
      'Hello $name, I wanted to follow up after $ctx. It was a pleasure learning more about $workLine. Looking forward to continuing the conversation. $closingLine',
      'Hi $name, I really enjoyed our chat during $ctx. There may be a strong fit between our work, and I would be glad to explore that further. $closingLine',
      'Hello $name, thanks for connecting. I enjoyed hearing about $workLine during $ctx. $scoreLine $closingLine',
    ];

    return _cleanMessage(templates[_rng.nextInt(templates.length)]);
  }
}
