import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/event_capture.dart';
import '../../providers/event_provider.dart';
import '../../services/event_media_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/local_file_image.dart';

class EventModeScreen extends StatefulWidget {
  const EventModeScreen({super.key});

  @override
  State<EventModeScreen> createState() => _EventModeScreenState();
}

class _EventModeScreenState extends State<EventModeScreen> {
  CameraController? _cameraController;
  List<CameraDescription> _cameras = const <CameraDescription>[];
  int _selectedCameraIndex = 0;
  int _selectedFilterIndex = 0;
  bool _isInitializing = true;
  bool _isCapturing = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        setState(() => _isInitializing = false);
        return;
      }
      await _bindCamera(_selectedCameraIndex);
    } catch (_) {
      if (mounted) {
        setState(() => _isInitializing = false);
      }
    }
  }

  Future<void> _bindCamera(int index) async {
    await _cameraController?.dispose();

    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: false,
    );
    await controller.initialize();

    if (!mounted) {
      await controller.dispose();
      return;
    }

    setState(() {
      _selectedCameraIndex = index;
      _cameraController = controller;
      _isInitializing = false;
    });
  }

  Future<void> _toggleCamera() async {
    if (_cameras.length < 2) {
      return;
    }
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    setState(() => _isInitializing = true);
    await _bindCamera(nextIndex);
  }

  Future<void> _capturePhoto() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }

    setState(() => _isCapturing = true);
    final filter = EventMediaService.presets[_selectedFilterIndex];
    final eventProvider = context.read<EventProvider>();
    final mediaService = context.read<EventMediaService>();

    try {
      final photo = await controller.takePicture();
      final outputPath = await mediaService.buildBrandedPhoto(
        sourcePath: photo.path,
        filter: filter,
        brandLabel: 'AI Networking Pro',
      );
      eventProvider.addCapture(
        EventCapture(
          id: 'capture_${DateTime.now().microsecondsSinceEpoch}',
          path: outputPath,
          type: EventCaptureType.photo,
          filterName: filter.name,
          brandLabel: 'AI Networking Pro',
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event photo captured.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Capture failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _createGif() async {
    final eventProvider = context.read<EventProvider>();
    final photoFrames = eventProvider.captures
        .where((capture) => capture.type == EventCaptureType.photo)
        .take(4)
        .toList(growable: false);

    if (photoFrames.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Capture at least two photos first.')),
      );
      return;
    }

    setState(() => _isCapturing = true);
    final filter = EventMediaService.presets[_selectedFilterIndex];
    final mediaService = context.read<EventMediaService>();

    try {
      final gifPath = await mediaService.buildGif(
        framePaths: photoFrames.map((capture) => capture.path).toList(),
        filter: filter,
        brandLabel: 'AI Networking Pro',
      );
      eventProvider.addCapture(
        EventCapture(
          id: 'capture_${DateTime.now().microsecondsSinceEpoch}',
          path: gifPath,
          type: EventCaptureType.gif,
          filterName: filter.name,
          brandLabel: 'AI Networking Pro',
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('GIF created from recent shots.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('GIF creation failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _shareCapture(EventCapture capture) async {
    await Share.shareXFiles(
      <XFile>[XFile(capture.path)],
      text:
          'Captured with AI Networking Pro Event Mode. Link: https://ainetworkingpro.app/event/${capture.id}',
    );
    if (!mounted) {
      return;
    }
    context.read<EventProvider>().markShared(capture.id);
  }

  @override
  Widget build(BuildContext context) {
    final eventProvider = context.watch<EventProvider>();
    final filter = EventMediaService.presets[_selectedFilterIndex];
    final textStrong = AppTheme.textStrong(context);
    final textSoft = AppTheme.textSoft(context);
    final background = AppTheme.background(context);

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          Positioned(
            top: -140,
            left: -100,
            child: _buildGlow(320, AppTheme.glowPrimary(context)),
          ),
          Positioned(
            bottom: -120,
            right: -120,
            child: _buildGlow(300, AppTheme.glowSecondary(context)),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Event Mode',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: textStrong,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Capture branded moments, apply live-style filters, and export photo loops as GIFs.',
                    style: TextStyle(
                      fontSize: 15,
                      color: textSoft,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildPreviewCard(filter),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemBuilder: (context, index) {
                        final preset = EventMediaService.presets[index];
                        final selected = index == _selectedFilterIndex;
                        return ChoiceChip(
                          label: Text(preset.name),
                          selected: selected,
                          onSelected: (_) {
                            setState(() => _selectedFilterIndex = index);
                          },
                        );
                      },
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemCount: EventMediaService.presets.length,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _isCapturing ? null : _capturePhoto,
                          icon: const Icon(Icons.camera_alt_rounded),
                          label: Text(
                              _isCapturing ? 'Processing...' : 'Capture Photo'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isCapturing ? null : _createGif,
                          icon: const Icon(Icons.gif_box_rounded),
                          label: const Text('Create GIF'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _buildStatsRow(eventProvider),
                  const SizedBox(height: 24),
                  Text(
                    'Recent Event Assets',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: textStrong,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (eventProvider.captures.isEmpty)
                    _buildEmptyAssets(textSoft)
                  else
                    Column(
                      children: eventProvider.captures
                          .map((capture) => _CaptureTile(
                                capture: capture,
                                onShare: () => _shareCapture(capture),
                              ))
                          .toList(),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _cameras.length > 1
          ? FloatingActionButton(
              heroTag: null,
              onPressed: _toggleCamera,
              backgroundColor: AppTheme.secondary,
              child: const Icon(Icons.flip_camera_android_rounded),
            )
          : null,
    );
  }

  Widget _buildPreviewCard(EventFilterPreset filter) {
    final controller = _cameraController;
    final panel = AppTheme.panel(context);
    final textSoft = AppTheme.textSoft(context);
    final isReady = !_isInitializing &&
        controller != null &&
        controller.value.isInitialized;

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Container(
        height: 430,
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isReady)
              CameraPreview(controller)
            else
              Container(
                color: panel,
                child: Center(
                  child: Text(
                    'Camera preview unavailable',
                    style: TextStyle(color: textSoft),
                  ),
                ),
              ),
            if (filter.overlayOpacity > 0)
              Container(
                color: Color(filter.overlayColor)
                    .withOpacity(filter.overlayOpacity),
              ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.32),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.16)),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'AI Networking Pro',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Event mode overlay active',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        filter.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow(EventProvider eventProvider) {
    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            label: 'Assets',
            value: '${eventProvider.captures.length}',
            accent: AppTheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricCard(
            label: 'Shares',
            value: '${eventProvider.totalShares}',
            accent: AppTheme.secondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricCard(
            label: 'Engagement',
            value: '${eventProvider.eventEngagement}',
            accent: AppTheme.accent,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyAssets(Color textSoft) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Text(
        'No event assets yet. Capture a few photos, then turn them into branded GIFs for instant sharing.',
        style: TextStyle(color: textSoft, height: 1.5),
      ),
    );
  }

  Widget _buildGlow(double size, Color color) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: size,
              spreadRadius: size * 0.35,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.textStrong(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: AppTheme.textSoft(context)),
          ),
        ],
      ),
    );
  }
}

class _CaptureTile extends StatelessWidget {
  const _CaptureTile({
    required this.capture,
    required this.onShare,
  });

  final EventCapture capture;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.panel(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 74,
              height: 74,
              child: capture.type == EventCaptureType.photo
                  ? buildLocalFileImage(
                      path: capture.path,
                      fit: BoxFit.cover,
                      fallback: Container(
                        color: AppTheme.secondary.withOpacity(0.08),
                        alignment: Alignment.center,
                        child:
                            const Icon(Icons.broken_image_outlined, size: 28),
                      ),
                    )
                  : Container(
                      color: AppTheme.secondary.withOpacity(0.12),
                      alignment: Alignment.center,
                      child: const Icon(Icons.gif_box_rounded, size: 36),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${capture.type == EventCaptureType.gif ? 'GIF' : 'Photo'} • ${capture.filterName}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textStrong(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${capture.shareCount} shares • ${capture.brandLabel}',
                  style: TextStyle(color: AppTheme.textSoft(context)),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onShare,
            icon: const Icon(Icons.ios_share_rounded),
          ),
        ],
      ),
    );
  }
}
