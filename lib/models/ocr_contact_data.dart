class OcrContactData {
  const OcrContactData({
    this.name,
    this.company,
    this.role,
    this.address,
    this.phone,
    this.phoneAlt,
    this.email,
    this.website,
    this.linkedin,
    this.instagram,
    this.facebook,
    this.rawText,
  });

  final String? name;
  final String? company;
  final String? role;
  final String? address;
  final String? phone;
  final String? phoneAlt;
  final String? email;
  final String? website;
  final String? linkedin;
  final String? instagram;
  final String? facebook;
  final String? rawText;

  bool get hasDetectedData {
    bool hasValue(String? value) => value != null && value.trim().isNotEmpty;
    return hasValue(name) ||
        hasValue(company) ||
        hasValue(role) ||
        hasValue(address) ||
        hasValue(phone) ||
        hasValue(phoneAlt) ||
        hasValue(email) ||
        hasValue(website) ||
        hasValue(linkedin) ||
        hasValue(instagram) ||
        hasValue(facebook);
  }
}
