enum LeadScore {
  high,
  medium,
  low;

  String get label => switch (this) {
        LeadScore.high => 'High',
        LeadScore.medium => 'Medium',
        LeadScore.low => 'Low',
      };

  String get storageValue => name;

  static LeadScore fromStorage(String? value) {
    return LeadScore.values.firstWhere(
      (item) => item.name == value,
      orElse: () => LeadScore.medium,
    );
  }
}

class LeadScoreResult {
  const LeadScoreResult({
    required this.score,
    required this.summary,
  });

  final LeadScore score;
  final String summary;
}
