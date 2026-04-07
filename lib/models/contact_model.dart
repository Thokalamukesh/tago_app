import 'package:cloud_firestore/cloud_firestore.dart';
import 'user_model.dart';
import 'lead_score.dart';

class ContactModel {
  const ContactModel({
    required this.id,
    required this.name,
    required this.company,
    required this.role,
    required this.phone,
    this.phoneAlt = '',
    required this.email,
    required this.website,
    required this.linkedin,
    this.instagram = '',
    this.facebook = '',
    this.note = '',
    this.profilePhotoPath,
    this.sourceUserId,
    this.voiceTranscripts = const <String>[],
    this.tags = const <String>[],
    this.reminderAt,
    this.reminderLabel = '',
    this.leadScore = LeadScore.medium,
    this.leadSummary = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String company;
  final String role;
  final String phone;
  final String phoneAlt;
  final String email;
  final String website;
  final String linkedin;
  final String instagram;
  final String facebook;
  final String note;
  final String? profilePhotoPath;
  final String? sourceUserId;
  final List<String> voiceTranscripts;
  final List<String> tags;
  final DateTime? reminderAt;
  final String reminderLabel;
  final LeadScore leadScore;
  final String leadSummary;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get searchBlob =>
      '$name $company $role $phone $email $website $linkedin $note '
              '$instagram $facebook ${tags.join(' ')} ${leadScore.label} '
              '$leadSummary $reminderLabel'
          .toLowerCase();

  ContactModel copyWith({
    String? id,
    String? name,
    String? company,
    String? role,
    String? phone,
    String? phoneAlt,
    String? email,
    String? website,
    String? linkedin,
    String? instagram,
    String? facebook,
    String? note,
    String? profilePhotoPath,
    String? sourceUserId,
    List<String>? voiceTranscripts,
    List<String>? tags,
    DateTime? reminderAt,
    bool clearReminderAt = false,
    String? reminderLabel,
    LeadScore? leadScore,
    String? leadSummary,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ContactModel(
      id: id ?? this.id,
      name: name ?? this.name,
      company: company ?? this.company,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      phoneAlt: phoneAlt ?? this.phoneAlt,
      email: email ?? this.email,
      website: website ?? this.website,
      linkedin: linkedin ?? this.linkedin,
      instagram: instagram ?? this.instagram,
      facebook: facebook ?? this.facebook,
      note: note ?? this.note,
      profilePhotoPath: profilePhotoPath ?? this.profilePhotoPath,
      sourceUserId: sourceUserId ?? this.sourceUserId,
      voiceTranscripts: voiceTranscripts ?? this.voiceTranscripts,
      tags: tags ?? this.tags,
      reminderAt: clearReminderAt ? null : reminderAt ?? this.reminderAt,
      reminderLabel: reminderLabel ?? this.reminderLabel,
      leadScore: leadScore ?? this.leadScore,
      leadSummary: leadSummary ?? this.leadSummary,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ContactModel.fromUserCard(UserModel user) {
    final now = DateTime.now();
    return ContactModel(
      id: 'contact_${now.microsecondsSinceEpoch}',
      name: user.name,
      company: user.company,
      role: user.role,
      phone: user.phone,
      phoneAlt: user.phoneAlt,
      email: user.email,
      website: user.website,
      linkedin: user.linkedin,
      profilePhotoPath: user.profilePhotoPath,
      sourceUserId: user.id,
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'company': company,
      'role': role,
      'phone': phone,
      'phoneAlt': phoneAlt,
      'email': email,
      'website': website,
      'linkedin': linkedin,
      'instagram': instagram,
      'facebook': facebook,
      'note': note,
      'profilePhotoPath': profilePhotoPath,
      'sourceUserId': sourceUserId,
      'voiceTranscripts': voiceTranscripts,
      'tags': tags,
      'reminderAt': reminderAt == null ? null : Timestamp.fromDate(reminderAt!),
      'reminderLabel': reminderLabel,
      'leadScore': leadScore.storageValue,
      'leadSummary': leadSummary,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory ContactModel.fromJson(Map<String, dynamic> json) {
    return ContactModel(
      id: json['id'] as String,
      name: json['name'] as String,
      company: json['company'] as String,
      role: json['role'] as String,
      phone: json['phone'] as String,
      phoneAlt: (json['phoneAlt'] as String?) ?? '',
      email: json['email'] as String,
      website: json['website'] as String,
      linkedin: json['linkedin'] as String,
      instagram: (json['instagram'] as String?) ?? '',
      facebook: (json['facebook'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      profilePhotoPath: json['profilePhotoPath'] as String?,
      sourceUserId: json['sourceUserId'] as String?,
      voiceTranscripts: (json['voiceTranscripts'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[],
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
              const <String>[],
      reminderAt: (json['reminderAt'] as Timestamp?)?.toDate(),
      reminderLabel: (json['reminderLabel'] as String?) ?? '',
      leadScore: LeadScore.fromStorage(json['leadScore'] as String?),
      leadSummary: (json['leadSummary'] as String?) ?? '',
      createdAt: (json['createdAt'] as Timestamp).toDate(),
      updatedAt: (json['updatedAt'] as Timestamp).toDate(),
    );
  }
}
