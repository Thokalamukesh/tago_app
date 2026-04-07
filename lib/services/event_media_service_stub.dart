class EventFilterPreset {
  const EventFilterPreset({
    required this.name,
    required this.overlayColor,
    required this.overlayOpacity,
    required this.contrast,
    required this.saturation,
  });

  final String name;
  final int overlayColor;
  final double overlayOpacity;
  final double contrast;
  final double saturation;
}

class EventMediaService {
  static const List<EventFilterPreset> presets = <EventFilterPreset>[
    EventFilterPreset(
      name: 'Original',
      overlayColor: 0x00000000,
      overlayOpacity: 0,
      contrast: 1,
      saturation: 1,
    ),
    EventFilterPreset(
      name: 'Neon',
      overlayColor: 0xFF0D9488,
      overlayOpacity: 0.18,
      contrast: 1.12,
      saturation: 1.25,
    ),
    EventFilterPreset(
      name: 'Sunset',
      overlayColor: 0xFFF97316,
      overlayOpacity: 0.18,
      contrast: 1.08,
      saturation: 1.15,
    ),
    EventFilterPreset(
      name: 'Mono',
      overlayColor: 0xFF111827,
      overlayOpacity: 0.1,
      contrast: 1.16,
      saturation: 0,
    ),
  ];

  Future<String> buildBrandedPhoto({
    required String sourcePath,
    required EventFilterPreset filter,
    required String brandLabel,
  }) async {
    throw Exception('Event photo editing is not supported on web.');
  }

  Future<String> buildGif({
    required List<String> framePaths,
    required EventFilterPreset filter,
    required String brandLabel,
  }) async {
    throw Exception('GIF creation is not supported on web.');
  }
}
