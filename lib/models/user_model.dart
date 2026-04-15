class UserModel {
  const UserModel({
    required this.id,
    required this.authEmail,
    required this.name,
    required this.company,
    required this.role,
    required this.phone,
    this.phoneAlt = '',
    required this.email,
    required this.website,
    required this.linkedin,
    this.description = '',
    this.selectedTemplate = 'classic',
    this.profilePhotoPath,
    this.appLinks = const <String, String>{},
    this.leadCaptureEnabled = false,
    this.analytics = const <String, dynamic>{
      'views': 0,
      'shares': 0,
      'leads': 0,
    },
  });

  final String id;
  final String authEmail;
  final String name;
  final String company;
  final String role;
  final String phone;
  final String phoneAlt;
  final String email;
  final String website;
  final String linkedin;
  final String description;
  final String selectedTemplate;
  final String? profilePhotoPath;
  final Map<String, String> appLinks;
  final bool leadCaptureEnabled;
  final Map<String, dynamic> analytics;

  UserModel copyWith({
    String? id,
    String? authEmail,
    String? name,
    String? company,
    String? role,
    String? phone,
    String? phoneAlt,
    String? email,
    String? website,
    String? linkedin,
    String? description,
    String? selectedTemplate,
    String? profilePhotoPath,
    Map<String, String>? appLinks,
    bool? leadCaptureEnabled,
    Map<String, dynamic>? analytics,
  }) {
    return UserModel(
      id: id ?? this.id,
      authEmail: authEmail ?? this.authEmail,
      name: name ?? this.name,
      company: company ?? this.company,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      phoneAlt: phoneAlt ?? this.phoneAlt,
      email: email ?? this.email,
      website: website ?? this.website,
      linkedin: linkedin ?? this.linkedin,
      description: description ?? this.description,
      selectedTemplate: selectedTemplate ?? this.selectedTemplate,
      profilePhotoPath: profilePhotoPath ?? this.profilePhotoPath,
      appLinks: appLinks ?? this.appLinks,
      leadCaptureEnabled: leadCaptureEnabled ?? this.leadCaptureEnabled,
      analytics: analytics ?? this.analytics,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'authEmail': authEmail,
      'name': name,
      'company': company,
      'role': role,
      'phone': phone,
      'phoneAlt': phoneAlt,
      'email': email,
      'website': website,
      'linkedin': linkedin,
      'description': description,
      'selectedTemplate': selectedTemplate,
      'profilePhotoPath': profilePhotoPath,
      'appLinks': appLinks,
      'leadCaptureEnabled': leadCaptureEnabled,
      'analytics': analytics,
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawAppLinks = json['appLinks'];
    final parsedAppLinks = <String, String>{};
    if (rawAppLinks is Map) {
      rawAppLinks.forEach((key, value) {
        final parsedKey = key?.toString().trim() ?? '';
        final parsedValue = value?.toString().trim() ?? '';
        if (parsedKey.isNotEmpty && parsedValue.isNotEmpty) {
          parsedAppLinks[parsedKey] = parsedValue;
        }
      });
    }

    return UserModel(
      id: json['id'] as String,
      authEmail: json['authEmail'] as String,
      name: json['name'] as String,
      company: json['company'] as String,
      role: json['role'] as String,
      phone: json['phone'] as String,
      phoneAlt: (json['phoneAlt'] as String?) ?? '',
      email: json['email'] as String,
      website: json['website'] as String,
      linkedin: json['linkedin'] as String,
      description: (json['description'] as String?) ?? '',
      selectedTemplate: (json['selectedTemplate'] as String?) ?? 'classic',
      profilePhotoPath: json['profilePhotoPath'] as String?,
      appLinks: parsedAppLinks,
      leadCaptureEnabled: (json['leadCaptureEnabled'] as bool?) ?? false,
      analytics: (json['analytics'] as Map<String, dynamic>?) ??
          const <String, dynamic>{
            'views': 0,
            'shares': 0,
            'leads': 0,
          },
    );
  }
}
