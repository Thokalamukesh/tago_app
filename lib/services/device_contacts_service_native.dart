import 'package:flutter_contacts/flutter_contacts.dart';

import '../models/contact_model.dart';

enum DeviceContactSaveStatus {
  saved,
  permissionDenied,
  unsupported,
  failed,
}

class DeviceContactsService {
  Future<DeviceContactSaveStatus> saveContact(ContactModel source) async {
    try {
      final hasPermission =
          await FlutterContacts.requestPermission(readonly: false);
      if (!hasPermission) {
        return DeviceContactSaveStatus.permissionDenied;
      }

      final displayName = source.name.trim().isNotEmpty
          ? source.name.trim()
          : _fallbackName(source);
      final contact = Contact()
        ..displayName = displayName
        ..name.first = displayName
        ..name.last = '';

      final phone = source.phone.trim();
      final phoneAlt = source.phoneAlt.trim();
      if (phone.isNotEmpty || phoneAlt.isNotEmpty) {
        contact.phones = <Phone>[
          if (phone.isNotEmpty) Phone(phone, label: PhoneLabel.mobile),
          if (phoneAlt.isNotEmpty) Phone(phoneAlt, label: PhoneLabel.work),
        ];
      }

      final email = source.email.trim();
      if (email.isNotEmpty) {
        contact.emails = <Email>[Email(email, label: EmailLabel.work)];
      }

      final website = source.website.trim();
      if (website.isNotEmpty) {
        contact.websites = <Website>[
          Website(website, label: WebsiteLabel.work),
        ];
      }

      final company = source.company.trim();
      final role = source.role.trim();
      if (company.isNotEmpty || role.isNotEmpty) {
        contact.organizations = <Organization>[
          Organization(company: company, title: role),
        ];
      }

      await contact.insert();
      return DeviceContactSaveStatus.saved;
    } catch (_) {
      return DeviceContactSaveStatus.failed;
    }
  }

  String _fallbackName(ContactModel contact) {
    final email = contact.email.trim();
    if (email.isNotEmpty) {
      return email;
    }
    final phone = contact.phone.trim();
    if (phone.isNotEmpty) {
      return phone;
    }
    return 'New Contact';
  }
}
