enum EventCaptureType {
  photo,
  gif;

  String get storageValue => name;

  static EventCaptureType fromStorage(String? value) {
    return EventCaptureType.values.firstWhere(
      (item) => item.name == value,
      orElse: () => EventCaptureType.photo,
    );
  }
}

class EventCapture {
  const EventCapture({
    required this.id,
    required this.path,
    required this.type,
    required this.filterName,
    required this.brandLabel,
    required this.createdAt,
    this.shareCount = 0,
  });

  final String id;
  final String path;
  final EventCaptureType type;
  final String filterName;
  final String brandLabel;
  final DateTime createdAt;
  final int shareCount;

  EventCapture copyWith({
    String? id,
    String? path,
    EventCaptureType? type,
    String? filterName,
    String? brandLabel,
    DateTime? createdAt,
    int? shareCount,
  }) {
    return EventCapture(
      id: id ?? this.id,
      path: path ?? this.path,
      type: type ?? this.type,
      filterName: filterName ?? this.filterName,
      brandLabel: brandLabel ?? this.brandLabel,
      createdAt: createdAt ?? this.createdAt,
      shareCount: shareCount ?? this.shareCount,
    );
  }
}
