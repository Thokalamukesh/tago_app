import '../models/user_model.dart';
import 'phone_utils.dart';

String buildCardShareText({
  required UserModel user,
  required String payload,
}) {
  final role = user.role.trim();
  final company = user.company.trim();
  final phoneEntries = resolvePhoneEntries(
    primary: user.phone,
    secondary: user.phoneAlt,
  );

  final lines = <String>[
    'Digital Contact Card',
    '',
    if (user.name.trim().isNotEmpty) 'Name: ${user.name.trim()}',
    if (role.isNotEmpty) 'Role: $role',
    if (company.isNotEmpty) 'Company: $company',
    for (var index = 0; index < phoneEntries.length; index++)
      '${index == 0 ? 'Phone' : 'Phone ${index + 1}'}: ${phoneEntries[index]}',
    if (user.email.trim().isNotEmpty) 'Email: ${user.email.trim()}',
    if (user.website.trim().isNotEmpty) 'Website: ${user.website.trim()}',
    if (user.linkedin.trim().isNotEmpty) 'LinkedIn: ${user.linkedin.trim()}',
    if (user.description.trim().isNotEmpty) 'About: ${user.description.trim()}',
    '',
    'Open public card link: $payload',
    'Shared via Tago',
  ];

  return lines.join('\n');
}
