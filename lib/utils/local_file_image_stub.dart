import 'package:flutter/material.dart';

bool hasReadableLocalFile(String? path) {
  return false;
}

ImageProvider<Object>? localFileImageProvider(String? path) {
  return null;
}

Widget buildLocalFileImage({
  required String? path,
  required Widget fallback,
  BoxFit fit = BoxFit.cover,
}) {
  return fallback;
}
