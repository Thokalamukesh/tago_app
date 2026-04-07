import 'dart:convert';
import 'dart:html' as html;

import '../models/contact_model.dart';

Future<bool> downloadContactVCard(ContactModel contact) async {
  final name = contact.name.trim();
  final filenameBase = name.isEmpty
      ? 'contact'
      : name.replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_').toLowerCase();
  final lines = <String>[
    'BEGIN:VCARD',
    'VERSION:3.0',
    'FN:${_escapeVCard(name.isEmpty ? 'Contact' : name)}',
  ];

  if (contact.company.trim().isNotEmpty) {
    lines.add('ORG:${_escapeVCard(contact.company.trim())}');
  }
  if (contact.role.trim().isNotEmpty) {
    lines.add('TITLE:${_escapeVCard(contact.role.trim())}');
  }
  if (contact.phone.trim().isNotEmpty) {
    lines.add('TEL;TYPE=CELL:${_escapeVCard(contact.phone.trim())}');
  }
  if (contact.email.trim().isNotEmpty) {
    lines.add('EMAIL;TYPE=INTERNET:${_escapeVCard(contact.email.trim())}');
  }
  if (contact.website.trim().isNotEmpty) {
    lines.add('URL:${_escapeVCard(contact.website.trim())}');
  }
  if (contact.note.trim().isNotEmpty) {
    lines.add('NOTE:${_escapeVCard(contact.note.trim())}');
  }
  lines.add('END:VCARD');

  final data = utf8.encode(lines.join('\n'));
  final blob = html.Blob(<List<int>>[data], 'text/vcard;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = '$filenameBase.vcf'
    ..style.display = 'none';

  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
  return true;
}

String _escapeVCard(String value) {
  return value
      .replaceAll(r'\', r'\\')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,')
      .replaceAll('\n', r'\n');
}
