import '../models/contact_model.dart';

enum DeviceContactSaveStatus {
  saved,
  permissionDenied,
  unsupported,
  failed,
}

class DeviceContactsService {
  Future<DeviceContactSaveStatus> saveContact(ContactModel source) async {
    return DeviceContactSaveStatus.unsupported;
  }
}
