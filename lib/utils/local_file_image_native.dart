import 'dart:io';

import 'package:flutter/material.dart';

bool hasReadableLocalFile(String? path) {
  final cleaned = path?.trim();
  if (cleaned == null || cleaned.isEmpty) {
    return false;
  }
  return File(cleaned).existsSync();
}

ImageProvider<Object>? localFileImageProvider(String? path) {
  if (!hasReadableLocalFile(path)) {
    return null;
  }
  return FileImage(File(path!.trim()));
}

Widget buildLocalFileImage({
  required String? path,
  required Widget fallback,
  BoxFit fit = BoxFit.cover,
}) {
  if (!hasReadableLocalFile(path)) {
    return fallback;
  }

  return Image.file(
    File(path!.trim()),
    fit: fit,
    errorBuilder: (_, __, ___) => fallback,
  );
}
