import 'package:flutter/material.dart';

import '../models/event_capture.dart';

class EventProvider extends ChangeNotifier {
  final List<EventCapture> _captures = <EventCapture>[];

  List<EventCapture> get captures => List<EventCapture>.unmodifiable(_captures);

  int get totalShares =>
      _captures.fold<int>(0, (sum, capture) => sum + capture.shareCount);

  int get eventEngagement => _captures.length + totalShares;

  void addCapture(EventCapture capture) {
    _captures.insert(0, capture);
    notifyListeners();
  }

  void markShared(String captureId) {
    final index = _captures.indexWhere((capture) => capture.id == captureId);
    if (index == -1) {
      return;
    }
    _captures[index] =
        _captures[index].copyWith(shareCount: _captures[index].shareCount + 1);
    notifyListeners();
  }

  EventCapture? getById(String captureId) {
    for (final capture in _captures) {
      if (capture.id == captureId) {
        return capture;
      }
    }
    return null;
  }
}
