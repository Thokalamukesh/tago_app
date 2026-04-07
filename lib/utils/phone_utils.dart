List<String> resolvePhoneEntries({
  required String primary,
  required String secondary,
}) {
  final normalizedPrimary = primary.trim();
  final normalizedSecondary = secondary.trim();

  final entries = <String>[];

  void addUnique(String value) {
    final text = value.trim();
    if (text.isEmpty || entries.contains(text)) {
      return;
    }
    entries.add(text);
  }

  if (normalizedSecondary.isNotEmpty) {
    addUnique(normalizedPrimary);
    addUnique(normalizedSecondary);
    return entries;
  }

  final splitCandidates = normalizedPrimary
      .split(RegExp(r'\s*(?:\n|/|\||,|;)\s*'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);

  if (splitCandidates.length >= 2) {
    for (final item in splitCandidates.take(2)) {
      addUnique(item);
    }
    return entries;
  }

  addUnique(normalizedPrimary);
  return entries;
}
