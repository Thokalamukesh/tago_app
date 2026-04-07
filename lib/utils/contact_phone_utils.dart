import '../models/contact_model.dart';
import 'phone_utils.dart';

List<String> resolveContactPhoneEntries(ContactModel contact) {
  return resolvePhoneEntries(
    primary: contact.phone,
    secondary: contact.phoneAlt,
  );
}
