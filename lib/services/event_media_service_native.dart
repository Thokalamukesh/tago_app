import 'dart:io';

import 'package:image/image.dart' as img;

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
    final bytes = await File(sourcePath).readAsBytes();
    final source = img.decodeImage(bytes);
    if (source == null) {
      throw Exception('Could not read captured image.');
    }

    final processed = _applyFilter(img.copyResize(source, width: 1080), filter);
    _drawBranding(processed, brandLabel);

    final outputPath =
        _buildOutputPath(prefix: 'event_photo', extension: 'jpg');
    final encoded = img.encodeJpg(processed, quality: 92);
    await File(outputPath).writeAsBytes(encoded, flush: true);
    return outputPath;
  }

  Future<String> buildGif({
    required List<String> framePaths,
    required EventFilterPreset filter,
    required String brandLabel,
  }) async {
    if (framePaths.length < 2) {
      throw Exception('Capture at least 2 photos to create a GIF.');
    }

    final gifEncoder = img.GifEncoder();
    for (final path in framePaths) {
      final bytes = await File(path).readAsBytes();
      final frame = img.decodeImage(bytes);
      if (frame == null) {
        continue;
      }
      final processed = _applyFilter(img.copyResize(frame, width: 720), filter);
      _drawBranding(processed, brandLabel);
      gifEncoder.addFrame(processed, duration: 18);
    }

    final encoded = gifEncoder.finish();
    if (encoded == null || encoded.isEmpty) {
      throw Exception('Could not assemble GIF frames.');
    }

    final outputPath = _buildOutputPath(prefix: 'event_gif', extension: 'gif');
    await File(outputPath).writeAsBytes(encoded, flush: true);
    return outputPath;
  }

  img.Image _applyFilter(img.Image image, EventFilterPreset filter) {
    final processed = img.adjustColor(
      image,
      contrast: filter.contrast,
      saturation: filter.saturation,
    );

    if (filter.overlayOpacity > 0) {
      final overlay =
          img.Image(width: processed.width, height: processed.height);
      img.fill(
        overlay,
        color: img.ColorRgba8(
          (filter.overlayColor >> 16) & 0xFF,
          (filter.overlayColor >> 8) & 0xFF,
          filter.overlayColor & 0xFF,
          (filter.overlayOpacity * 255).round(),
        ),
      );
      img.compositeImage(
        processed,
        overlay,
        blend: img.BlendMode.overlay,
      );
    }

    return processed;
  }

  void _drawBranding(img.Image image, String brandLabel) {
    final safeLabel =
        brandLabel.trim().isEmpty ? 'AI Networking Pro' : brandLabel.trim();
    final badgeHeight = image.height ~/ 9;
    final margin = image.width ~/ 18;

    img.fillRect(
      image,
      x1: margin,
      y1: image.height - badgeHeight - margin,
      x2: image.width - margin,
      y2: image.height - margin,
      color: img.ColorRgba8(15, 23, 42, 180),
      radius: 28,
    );
    img.drawString(
      image,
      safeLabel,
      x: margin + 28,
      y: image.height - badgeHeight,
      font: img.arial48,
      color: img.ColorRgb8(255, 255, 255),
    );
    img.drawString(
      image,
      'Event Mode',
      x: margin + 28,
      y: image.height - badgeHeight + 54,
      font: img.arial24,
      color: img.ColorRgb8(147, 197, 253),
    );
  }

  String _buildOutputPath({
    required String prefix,
    required String extension,
  }) {
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    return '${Directory.systemTemp.path}/$prefix$timestamp.$extension';
  }
}
