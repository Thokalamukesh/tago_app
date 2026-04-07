import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/ocr_contact_data.dart';
import '../../services/ocr_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';
import 'business_card_scanner_screen.dart';
import 'qr_scanner_screen.dart';
import '../contacts/contact_detail_screen.dart';

enum _ScanMode {
  paperCard('Paper Card'),
  badge('Badge'),
  qrCode('QR Code');

  const _ScanMode(this.label);

  final String label;
}

enum _BusyStage {
  scanning,
  ai,
}

class ScanHubScreen extends StatefulWidget {
  const ScanHubScreen({
    super.key,
    this.isActive = true,
    this.onExitRequested,
    this.onSaveComplete,
  });

  final bool isActive;
  final VoidCallback? onExitRequested;
  final VoidCallback? onSaveComplete;

  @override
  State<ScanHubScreen> createState() => _ScanHubScreenState();
}

class _ScanHubScreenState extends State<ScanHubScreen>
    with WidgetsBindingObserver {
  final ImagePicker _picker = ImagePicker();
  CameraController? _cameraController;
  List<CameraDescription> _cameras = const <CameraDescription>[];
  _ScanMode _mode = _ScanMode.paperCard;
  bool _isReady = false;
  _BusyStage? _busyStage;
  bool _flashOn = false;

  bool get _isBusy => _busyStage != null;

  String get _busyLabel => switch (_busyStage) {
        _BusyStage.scanning => 'Scanning your capture',
        _BusyStage.ai => 'AI is reading your card',
        null => '',
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.isActive) {
      _setupCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ScanHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _setupCamera();
    } else if (!widget.isActive && oldWidget.isActive) {
      _disposeCamera();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.isActive) {
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _setupCamera();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _disposeCamera();
    }
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    _isReady = false;
    _flashOn = false;
    if (mounted) {
      setState(() {});
    }
    await controller?.dispose();
  }

  Future<void> _setupCamera() async {
    if (!widget.isActive) {
      return;
    }

    if (_cameraController != null && _cameraController!.value.isInitialized) {
      if (mounted && !_isReady) {
        setState(() => _isReady = true);
      }
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() => _isReady = false);
        }
        return;
      }

      final preferred = _cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      final controller = CameraController(
        preferred,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isReady = true;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Camera unavailable. Please allow camera access and reopen Scan.',
          ),
        ),
      );
    }
  }

  Future<void> _openResult(String? result) async {
    if (!mounted || result == null || result.trim().isEmpty) {
      return;
    }

    if (widget.onSaveComplete != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ContactDetailScreen(contactId: result),
        ),
      );
      widget.onSaveComplete!();
      return;
    }

    Navigator.of(context).pop(result);
  }

  Future<void> _openQrScanner() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const QrScannerScreen()),
    );
    await _openResult(result);
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final next = !_flashOn;
    await controller.setFlashMode(next ? FlashMode.torch : FlashMode.off);
    if (mounted) {
      setState(() => _flashOn = next);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isBusy) {
      return;
    }

    if (_mode == _ScanMode.qrCode) {
      await _openQrScanner();
      return;
    }

    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
    );
    if (image == null || !mounted) {
      return;
    }

    try {
      await _openBusinessCardEditor(image.path);
    } finally {
      if (mounted) {
        setState(() => _busyStage = null);
      }
    }
  }

  Future<void> _capturePrimaryAction() async {
    if (_isBusy) {
      return;
    }

    if (_mode == _ScanMode.qrCode) {
      await _openQrScanner();
      return;
    }

    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Camera is still starting up.')),
      );
      return;
    }

    setState(() => _busyStage = _BusyStage.scanning);
    try {
      final image = await controller.takePicture();
      await _openBusinessCardEditor(image.path);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Capture failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _busyStage = null);
      }
    }
  }

  Future<void> _openBusinessCardEditor(String imagePath) async {
    final ocrService = context.read<OcrService>();

    if (mounted) {
      setState(() => _busyStage = _BusyStage.scanning);
    }
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted) {
      setState(() => _busyStage = _BusyStage.ai);
    }

    OcrContactData? extracted;

    try {
      extracted = await ocrService.scanBusinessCardFromFile(imagePath);
    } catch (_) {
      // Let the editor open even if OCR fails so the user can enter manually.
    }

    if (!mounted) {
      return;
    }

    if (extracted == null || !extracted.hasDetectedData) {
      final continueToEditor = await _showInvalidCaptureDialog();
      if (!mounted || !continueToEditor) {
        return;
      }
    }

    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => BusinessCardScannerScreen(
          initialData: extracted,
          initialImagePath: imagePath,
        ),
      ),
    );
    await _openResult(result);
  }

  Future<bool> _showInvalidCaptureDialog() async {
    final decision = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppTheme.panel(context),
        title: Text(
          'Invalid image capture',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppTheme.textStrong(context),
          ),
        ),
        content: Text(
          'We could not find enough contact details in this image. Try another capture or continue and type the details manually.',
          style: TextStyle(
            height: 1.45,
            color: AppTheme.textSoft(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Scan Again',
              style: TextStyle(color: AppTheme.textSoft(context)),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Continue'),
          ),
        ],
      ),
    );

    return decision ?? false;
  }

  String get _headline => switch (_mode) {
        _ScanMode.paperCard =>
          'Center the business card and capture it clearly',
        _ScanMode.badge => 'Focus on the attendee badge text and scan it',
        _ScanMode.qrCode => 'Open the QR scanner and bring the code into view',
      };

  String get _hint => switch (_mode) {
        _ScanMode.paperCard => 'Best for printed business cards',
        _ScanMode.badge => 'Useful for name badges and simple contact cards',
        _ScanMode.qrCode => 'Jump straight into the live QR scanner',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background(context),
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildPreview(),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppTheme.background(context).withOpacity(0.12),
                  Colors.black.withOpacity(0.12),
                  AppTheme.background(context).withOpacity(0.62),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: _TopInstructionBar(
                    title: _headline,
                    onBack: widget.onExitRequested ??
                        () => Navigator.of(context).maybePop(),
                  ),
                ),
                Expanded(child: _FocusStage(mode: _mode)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: _BottomPanel(
                    mode: _mode,
                    hint: _hint,
                    flashOn: _flashOn,
                    isBusy: _isBusy,
                    onPickGallery: _pickFromGallery,
                    onCapture: _capturePrimaryAction,
                    onToggleFlash: _toggleFlash,
                    onModeChanged: (_ScanMode mode) {
                      setState(() => _mode = mode);
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_isBusy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withOpacity(0.44),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.panel(context).withOpacity(0.9),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppTheme.outline(context)),
                    ),
                    child: AiSparkLoading(
                      label: _busyLabel,
                      size: 28,
                      variant: AiSparkLoadingVariant.gemini,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    final controller = _cameraController;
    if (!_isReady || controller == null || !controller.value.isInitialized) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[
              Color(0xFF0E1024),
              Color(0xFF312E81),
              Color(0xFF6366F1)
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: const Center(
          child: AiSparkLoading(
            label: 'Starting AI camera',
            color: Colors.white,
            size: 24,
            variant: AiSparkLoadingVariant.gemini,
          ),
        ),
      );
    }

    return CameraPreview(controller);
  }
}

class _TopInstructionBar extends StatelessWidget {
  const _TopInstructionBar({
    required this.title,
    required this.onBack,
  });

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.panel(context).withOpacity(0.94),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.outline(context)),
          ),
          child: Row(
            children: [
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.elevatedSurface(context),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.outline(context)),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: AppTheme.textStrong(context),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: compact ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 15 : 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textStrong(context),
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FocusStage extends StatelessWidget {
  const _FocusStage({required this.mode});

  final _ScanMode mode;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth - 84;

        final frameWidth = switch (mode) {
          _ScanMode.paperCard =>
            math.max(240.0, math.min(availableWidth, 340.0)).toDouble(),
          _ScanMode.badge =>
            math.max(210.0, math.min(availableWidth - 10, 300.0)).toDouble(),
          _ScanMode.qrCode => math
              .max(
                180.0,
                math.min(constraints.maxWidth - 96, constraints.maxHeight - 40),
              )
              .toDouble(),
        };

        final frameHeight = switch (mode) {
          _ScanMode.paperCard => frameWidth / 1.58,
          _ScanMode.badge => frameWidth * 1.22,
          _ScanMode.qrCode => frameWidth,
        };

        final left = (constraints.maxWidth - frameWidth) / 2;
        final top = (constraints.maxHeight - frameHeight) / 2;

        return Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              height: top,
              child: const _MaskSegment(),
            ),
            Positioned(
              left: 0,
              top: top,
              width: left,
              height: frameHeight,
              child: const _MaskSegment(),
            ),
            Positioned(
              right: 0,
              top: top,
              width: left,
              height: frameHeight,
              child: const _MaskSegment(),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: top + frameHeight,
              bottom: 0,
              child: const _MaskSegment(),
            ),
            Positioned(
              left: left,
              top: top,
              width: frameWidth,
              height: frameHeight,
              child: _FocusFrame(mode: mode),
            ),
          ],
        );
      },
    );
  }
}

class _MaskSegment extends StatelessWidget {
  const _MaskSegment();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.24),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.18),
            Colors.black.withOpacity(0.28),
          ],
        ),
      ),
    );
  }
}

class _FocusFrame extends StatefulWidget {
  const _FocusFrame({required this.mode});

  final _ScanMode mode;

  @override
  State<_FocusFrame> createState() => _FocusFrameState();
}

class _FocusFrameState extends State<_FocusFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = switch (widget.mode) {
      _ScanMode.paperCard => 24.0,
      _ScanMode.badge => 24.0,
      _ScanMode.qrCode => 26.0,
    };

    return Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withOpacity(0.12),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(0.04),
                    Colors.transparent,
                    const Color(0xFF3B5BFF).withOpacity(0.07),
                  ],
                ),
              ),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final sweep = Curves.easeInOut.transform(_controller.value);
                  return Align(
                    alignment: Alignment(0, -0.92 + (sweep * 1.84)),
                    child: Container(
                      height: widget.mode == _ScanMode.qrCode ? 4 : 3,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0x003B5BFF),
                            Color(0xFF78A4FF),
                            Color(0xFF3B5BFF),
                            Color(0x003B5BFF),
                          ],
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x993B5BFF),
                            blurRadius: 16,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        _Corner(alignment: Alignment.topLeft, radius: radius),
        _Corner(alignment: Alignment.topRight, radius: radius),
        _Corner(alignment: Alignment.bottomLeft, radius: radius),
        _Corner(alignment: Alignment.bottomRight, radius: radius),
      ],
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({
    required this.alignment,
    required this.radius,
  });

  final Alignment alignment;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFF3B5BFF);
    final isTop = alignment.y < 0;
    final isLeft = alignment.x < 0;

    return Align(
      alignment: alignment,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: isTop && isLeft ? Radius.circular(radius) : Radius.zero,
            topRight: isTop && !isLeft ? Radius.circular(radius) : Radius.zero,
            bottomLeft:
                !isTop && isLeft ? Radius.circular(radius) : Radius.zero,
            bottomRight:
                !isTop && !isLeft ? Radius.circular(radius) : Radius.zero,
          ),
          border: Border(
            top: isTop
                ? const BorderSide(color: color, width: 4)
                : BorderSide.none,
            left: isLeft
                ? const BorderSide(color: color, width: 4)
                : BorderSide.none,
            right: !isLeft
                ? const BorderSide(color: color, width: 4)
                : BorderSide.none,
            bottom: !isTop
                ? const BorderSide(color: color, width: 4)
                : BorderSide.none,
          ),
        ),
      ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.mode,
    required this.hint,
    required this.flashOn,
    required this.isBusy,
    required this.onPickGallery,
    required this.onCapture,
    required this.onToggleFlash,
    required this.onModeChanged,
  });

  final _ScanMode mode;
  final String hint;
  final bool flashOn;
  final bool isBusy;
  final VoidCallback onPickGallery;
  final VoidCallback onCapture;
  final VoidCallback onToggleFlash;
  final ValueChanged<_ScanMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
      decoration: BoxDecoration(
        color: AppTheme.panel(context).withOpacity(0.96),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.outline(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              final itemWidth = (constraints.maxWidth - (spacing * 2)) / 3;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: _ScanMode.values
                    .map(
                      (item) => SizedBox(
                        width: itemWidth,
                        child: _ModePill(
                          label: item.label,
                          isSelected: item == mode,
                          onTap: () => onModeChanged(item),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            hint,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSoft(context),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ActionCircle(
                icon: Icons.photo_library_outlined,
                onTap: onPickGallery,
              ),
              GestureDetector(
                onTap: isBusy ? null : onCapture,
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primary,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primary.withOpacity(0.28),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: Icon(
                    mode == _ScanMode.qrCode
                        ? Icons.qr_code_scanner_rounded
                        : Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),
              _ActionCircle(
                icon:
                    flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                onTap: onToggleFlash,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primary.withOpacity(0.12)
              : AppTheme.elevatedSurface(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? AppTheme.primary.withOpacity(0.38)
                : AppTheme.outline(context),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isSelected ? AppTheme.primary : AppTheme.textSoft(context),
          ),
        ),
      ),
    );
  }
}

class _ActionCircle extends StatelessWidget {
  const _ActionCircle({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.elevatedSurface(context),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Icon(icon, color: AppTheme.textStrong(context)),
      ),
    );
  }
}
