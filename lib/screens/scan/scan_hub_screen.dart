import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../models/ocr_contact_data.dart';
import '../../providers/contact_provider.dart';
import '../../services/ocr_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/ai_spark_loading.dart';
import 'business_card_scanner_screen.dart';
import 'event_lead_review_screen.dart';
import 'scanned_web_details_screen.dart';
import '../contacts/contact_detail_screen.dart';

enum _ScanMode {
  paperCard('Paper Card'),
  badge('Event Badge'),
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
  final MobileScannerController _qrController = MobileScannerController();
  CameraController? _cameraController;
  List<CameraDescription> _cameras = const <CameraDescription>[];
  _ScanMode _mode = _ScanMode.paperCard;
  bool _isReady = false;
  _BusyStage? _busyStage;
  bool _flashOn = false;
  bool _qrHandled = false;

  bool get _isBusy => _busyStage != null;

  String get _busyLabel => switch (_busyStage) {
        _BusyStage.scanning => 'Hold steady',
        _BusyStage.ai => _mode == _ScanMode.badge
            ? 'Reading badge details'
            : 'Reading card details',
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
    _qrController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ScanHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _resumeActiveScanner();
    } else if (!widget.isActive && oldWidget.isActive) {
      _pauseActiveScanner();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.isActive) {
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _resumeActiveScanner();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _pauseActiveScanner();
    }
  }

  Future<void> _resumeActiveScanner() async {
    if (_mode == _ScanMode.qrCode) {
      _qrHandled = false;
      await _startQrController();
      return;
    }

    await _setupCamera();
  }

  Future<void> _pauseActiveScanner() async {
    if (_mode == _ScanMode.qrCode) {
      await _stopQrController();
      return;
    }

    await _disposeCamera();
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
    if (!widget.isActive || _mode == _ScanMode.qrCode) {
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

  Future<void> _restartQrScanner() async {
    if (_isBusy) {
      return;
    }

    if (_mode != _ScanMode.qrCode) {
      await _changeMode(_ScanMode.qrCode);
      return;
    }

    _qrHandled = false;
    await _startQrController();
  }

  Future<void> _startQrController() async {
    try {
      await _qrController.start();
    } catch (_) {
      // MobileScanner can already be running when it is mounted.
    }
  }

  Future<void> _stopQrController() async {
    try {
      await _qrController.stop();
    } catch (_) {
      // The QR controller may not have started yet.
    }
  }

  Future<void> _handleQrScan(String? rawValue) async {
    if (_qrHandled || rawValue == null || rawValue.trim().isEmpty) {
      return;
    }

    _qrHandled = true;
    final trimmedValue = rawValue.trim();
    final contactProvider = context.read<ContactProvider>();
    final contact = await contactProvider.addFromQrPayload(trimmedValue);

    if (!mounted) {
      return;
    }

    if (contact != null) {
      await _stopQrController();
      await _openResult(contact.id);
      return;
    }

    if (_looksLikeWebLink(trimmedValue)) {
      await _stopQrController();
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ScannedWebDetailsScreen(rawValue: trimmedValue),
        ),
      );
      if (mounted && _mode == _ScanMode.qrCode && widget.isActive) {
        _qrHandled = false;
        await _startQrController();
      }
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          contactProvider.errorMessage ??
              'This QR code is not supported or is invalid.',
        ),
      ),
    );
    _qrHandled = false;
  }

  Future<void> _changeMode(_ScanMode mode) async {
    if (_isBusy) {
      return;
    }

    if (mode == _mode) {
      if (mode == _ScanMode.qrCode) {
        await _restartQrScanner();
      }
      return;
    }

    final previousMode = _mode;
    setState(() => _mode = mode);
    if (mode == _ScanMode.qrCode) {
      await _disposeCamera();
      _qrHandled = false;
      await _startQrController();
      return;
    }

    if (previousMode == _ScanMode.qrCode) {
      await _stopQrController();
      _qrHandled = false;
    }
    await _setupCamera();
  }

  Future<void> _toggleFlash() async {
    if (_mode == _ScanMode.qrCode) {
      final next = !_flashOn;
      await _qrController.toggleTorch();
      if (mounted) {
        setState(() => _flashOn = next);
      }
      return;
    }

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
      await _openBusinessCardEditor(image.path, source: ImageSource.gallery);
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
      await _restartQrScanner();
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
      await _openBusinessCardEditor(image.path, source: ImageSource.camera);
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

  Future<void> _openBusinessCardEditor(
    String imagePath, {
    required ImageSource source,
  }) async {
    final ocrService = context.read<OcrService>();
    final mode = _mode;

    if (mounted) {
      setState(() => _busyStage = null);
    }

    final backSideImagePath = mode == _ScanMode.qrCode
        ? null
        : await _captureBackSideImageIfNeeded(source: source);
    if (!mounted) {
      return;
    }

    if (mounted) {
      setState(() => _busyStage = _BusyStage.scanning);
    }
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (mounted) {
      setState(() => _busyStage = _BusyStage.ai);
    }

    OcrContactData? extracted;

    try {
      final frontData = await ocrService.scanBusinessCardFromFile(imagePath);
      final backData =
          backSideImagePath == null || backSideImagePath.trim().isEmpty
              ? null
              : await ocrService.scanBusinessCardFromFile(backSideImagePath);
      extracted = _mergeOcrData(frontData, backData);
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
        builder: (_) => mode == _ScanMode.badge
            ? EventLeadReviewScreen(
                initialData: extracted,
                initialImagePath: imagePath,
              )
            : BusinessCardScannerScreen(
                initialData: extracted,
                initialImagePath: imagePath,
              ),
      ),
    );
    await _openResult(result);
  }

  Future<String?> _captureBackSideImageIfNeeded({
    required ImageSource source,
  }) async {
    final shouldCapture = await _showBackSidePrompt();
    if (!mounted || !shouldCapture) {
      return null;
    }

    try {
      if (source == ImageSource.gallery) {
        final image = await _picker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 92,
        );
        return image?.path;
      }

      final controller = _cameraController;
      if (controller == null || !controller.value.isInitialized) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera is still starting up.')),
        );
        return null;
      }

      setState(() => _busyStage = _BusyStage.scanning);
      final image = await controller.takePicture();
      return image.path;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Back side capture failed: $error')),
        );
      }
      return null;
    } finally {
      if (mounted) {
        setState(() => _busyStage = null);
      }
    }
  }

  Future<bool> _showBackSidePrompt() async {
    final title = _mode == _ScanMode.badge
        ? 'Scan badge back side?'
        : 'Scan card back side?';
    final content = _mode == _ScanMode.badge
        ? 'If the event badge has phone, email, QR text, or company details on the back, capture it too.'
        : 'If the paper card has extra contact details on the back, capture it too.';

    final decision = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppTheme.panel(context),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppTheme.textStrong(context),
          ),
        ),
        content: Text(
          content,
          style: TextStyle(
            height: 1.45,
            color: AppTheme.textSoft(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Skip',
              style: TextStyle(color: AppTheme.textSoft(context)),
            ),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.flip_to_back_rounded, size: 18),
            label: const Text('Add Back Side'),
          ),
        ],
      ),
    );

    return decision ?? false;
  }

  OcrContactData? _mergeOcrData(
    OcrContactData? frontData,
    OcrContactData? backData,
  ) {
    if (frontData == null) {
      return backData;
    }
    if (backData == null) {
      return frontData;
    }

    final primaryPhone = _firstText(frontData.phone, backData.phone);
    final alternatePhone = _firstDistinctText(
      <String?>[
        frontData.phoneAlt,
        backData.phoneAlt,
        if (!_sameText(primaryPhone, backData.phone)) backData.phone,
      ],
      primaryPhone,
    );

    return OcrContactData(
      name: _firstText(frontData.name, backData.name),
      company: _firstText(frontData.company, backData.company),
      role: _firstText(frontData.role, backData.role),
      address: _firstText(frontData.address, backData.address),
      phone: primaryPhone,
      phoneAlt: alternatePhone,
      email: _firstText(frontData.email, backData.email),
      website: _firstText(frontData.website, backData.website),
      linkedin: _firstText(frontData.linkedin, backData.linkedin),
      instagram: _firstText(frontData.instagram, backData.instagram),
      facebook: _firstText(frontData.facebook, backData.facebook),
      rawText: <String>[
        if (frontData.rawText?.trim().isNotEmpty ?? false)
          frontData.rawText!.trim(),
        if (backData.rawText?.trim().isNotEmpty ?? false)
          backData.rawText!.trim(),
      ].join('\n\n'),
    );
  }

  String? _firstText(String? primary, String? secondary) {
    final first = primary?.trim() ?? '';
    if (first.isNotEmpty) {
      return first;
    }
    final second = secondary?.trim() ?? '';
    return second.isEmpty ? null : second;
  }

  String? _firstDistinctText(List<String?> values, String? excluded) {
    for (final value in values) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty && !_sameText(trimmed, excluded)) {
        return trimmed;
      }
    }
    return null;
  }

  bool _sameText(String? left, String? right) {
    final a = left?.replaceAll(RegExp(r'\s+'), '').toLowerCase() ?? '';
    final b = right?.replaceAll(RegExp(r'\s+'), '').toLowerCase() ?? '';
    return a.isNotEmpty && a == b;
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
        _ScanMode.qrCode => 'Bring the QR code into the frame',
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
            bottom: false,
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
                Expanded(
                  child: _FocusStage(
                    mode: _mode,
                    onQrTap: _restartQrScanner,
                  ),
                ),
                _BottomPanel(
                  mode: _mode,
                  flashOn: _flashOn,
                  isBusy: _isBusy,
                  onPickGallery: _pickFromGallery,
                  onCapture: _capturePrimaryAction,
                  onToggleFlash: _toggleFlash,
                  onModeChanged: _changeMode,
                ),
              ],
            ),
          ),
          if (_isBusy)
            Positioned.fill(
              child: _CaptureBusyOverlay(
                label: _busyLabel,
                stage: _busyStage!,
                mode: _mode,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    if (_mode == _ScanMode.qrCode) {
      return MobileScanner(
        controller: _qrController,
        onDetect: (capture) {
          final code = capture.barcodes.firstOrNull?.rawValue;
          _handleQrScan(code);
        },
      );
    }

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
      );
    }

    return CameraPreview(controller);
  }
}

class _CaptureBusyOverlay extends StatelessWidget {
  const _CaptureBusyOverlay({
    required this.label,
    required this.stage,
    required this.mode,
  });

  final String label;
  final _BusyStage stage;
  final _ScanMode mode;

  @override
  Widget build(BuildContext context) {
    final detail = switch (stage) {
      _BusyStage.scanning => 'Capturing a sharp frame',
      _BusyStage.ai => mode == _ScanMode.badge
          ? 'Extracting name, company, and role'
          : 'Extracting contact details',
    };

    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.36),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.18),
              Colors.black.withOpacity(0.42),
              Colors.black.withOpacity(0.58),
            ],
          ),
        ),
        child: Center(
          child: Container(
            width: 256,
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF101524).withOpacity(0.88),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withOpacity(0.14)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.24),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AiSparkLoading(
                  color: Colors.white,
                  size: 24,
                  compact: true,
                  variant: AiSparkLoadingVariant.gemini,
                ),
                const SizedBox(height: 14),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.72),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
  const _FocusStage({
    required this.mode,
    required this.onQrTap,
  });

  final _ScanMode mode;
  final VoidCallback onQrTap;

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
              child: _FocusFrame(
                mode: mode,
                onTap: mode == _ScanMode.qrCode ? onQrTap : null,
              ),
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
  const _FocusFrame({
    required this.mode,
    this.onTap,
  });

  final _ScanMode mode;
  final VoidCallback? onTap;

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

    final child = Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withOpacity(0.16),
                  width: 1.2,
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(0.06),
                    Colors.transparent,
                    const Color(0xFF3B5BFF).withOpacity(0.09),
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
        if (widget.mode != _ScanMode.qrCode) const _CenteredAiFrameIcon(),
        _Corner(alignment: Alignment.topLeft, radius: radius),
        _Corner(alignment: Alignment.topRight, radius: radius),
        _Corner(alignment: Alignment.bottomLeft, radius: radius),
        _Corner(alignment: Alignment.bottomRight, radius: radius),
      ],
    );

    if (widget.onTap == null) {
      return child;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }
}

class _CenteredAiFrameIcon extends StatelessWidget {
  const _CenteredAiFrameIcon();

  @override
  Widget build(BuildContext context) {
    return const Positioned.fill(
      child: Center(
        child: SizedBox.square(
          dimension: 72,
          child: Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 34,
          ),
        ),
      ),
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
    required this.flashOn,
    required this.isBusy,
    required this.onPickGallery,
    required this.onCapture,
    required this.onToggleFlash,
    required this.onModeChanged,
  });

  final _ScanMode mode;
  final bool flashOn;
  final bool isBusy;
  final VoidCallback onPickGallery;
  final VoidCallback onCapture;
  final VoidCallback onToggleFlash;
  final ValueChanged<_ScanMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final sidePadding = screenWidth < 360
        ? 18.0
        : screenWidth < 400
            ? 24.0
            : 32.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        sidePadding,
        28,
        sidePadding,
        18 + bottomInset,
      ),
      decoration: BoxDecoration(
        color: AppTheme.panel(context).withOpacity(0.98),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 22,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final spacing = constraints.maxWidth < 300 ? 10.0 : 14.0;
              final tileHeight = constraints.maxWidth < 300 ? 98.0 : 106.0;
              final itemWidth = (constraints.maxWidth - (spacing * 2)) / 3;
              return Row(
                children: _ScanMode.values.map((item) {
                  return Padding(
                    padding: EdgeInsets.only(
                      right: item == _ScanMode.values.last ? 0 : spacing,
                    ),
                    child: SizedBox(
                      width: itemWidth,
                      height: tileHeight,
                      child: _ModeTile(
                        mode: item,
                        isSelected: item == mode,
                        onTap: () => onModeChanged(item),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 24),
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
                  width: 82,
                  height: 82,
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
                    size: 38,
                  ),
                ),
              ),
              _ActionCircle(
                icon: flashOn
                    ? Icons.flashlight_on_rounded
                    : Icons.flashlight_off_rounded,
                onTap: onToggleFlash,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.mode,
    required this.isSelected,
    required this.onTap,
  });

  final _ScanMode mode;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 92;
        final iconSize = compact ? 28.0 : 34.0;
        final labelFontSize = constraints.maxWidth < 82
            ? 12.0
            : compact
                ? 13.0
                : 15.0;
        final verticalPadding = compact ? 10.0 : 14.0;

        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: verticalPadding,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.primary.withOpacity(0.10)
                  : AppTheme.elevatedSurface(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color:
                    isSelected ? AppTheme.primary : AppTheme.outline(context),
                width: isSelected ? 2.4 : 1.6,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ScanModeIcon(
                  mode: mode,
                  size: iconSize,
                  color: isSelected
                      ? AppTheme.primary
                      : AppTheme.textStrong(context),
                ),
                SizedBox(height: compact ? 8 : 10),
                Flexible(
                  child: LayoutBuilder(
                    builder: (context, labelConstraints) {
                      return FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: labelConstraints.maxWidth,
                          ),
                          child: Text(
                            mode.label,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: labelFontSize,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? AppTheme.primary
                                  : AppTheme.textStrong(context),
                              height: 1.1,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ScanModeIcon extends StatelessWidget {
  const _ScanModeIcon({
    required this.mode,
    required this.size,
    required this.color,
  });

  final _ScanMode mode;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (mode == _ScanMode.qrCode) {
      return Icon(Icons.qr_code_scanner_rounded, size: size, color: color);
    }

    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: switch (mode) {
          _ScanMode.paperCard => _PaperCardIconPainter(color),
          _ScanMode.badge => _EventBadgeIconPainter(color),
          _ScanMode.qrCode => throw StateError('QR icon uses Material icon.'),
        },
      ),
    );
  }
}

class _PaperCardIconPainter extends CustomPainter {
  const _PaperCardIconPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final card = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.08,
        size.height * 0.18,
        size.width * 0.84,
        size.height * 0.64,
      ),
      Radius.circular(size.width * 0.08),
    );
    canvas.drawRRect(card, stroke);

    final detailBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.66,
        size.height * 0.28,
        size.width * 0.16,
        size.height * 0.20,
      ),
      Radius.circular(size.width * 0.025),
    );
    canvas.drawRRect(detailBox, stroke);

    canvas.drawLine(
      Offset(size.width * 0.20, size.height * 0.53),
      Offset(size.width * 0.49, size.height * 0.53),
      stroke,
    );
    canvas.drawLine(
      Offset(size.width * 0.20, size.height * 0.66),
      Offset(size.width * 0.40, size.height * 0.66),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _PaperCardIconPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _EventBadgeIconPainter extends CustomPainter {
  const _EventBadgeIconPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.07
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final centerX = size.width / 2;
    canvas.drawLine(
      Offset(size.width * 0.36, size.height * 0.03),
      Offset(centerX, size.height * 0.25),
      stroke,
    );
    canvas.drawLine(
      Offset(size.width * 0.64, size.height * 0.03),
      Offset(centerX, size.height * 0.25),
      stroke,
    );
    canvas.drawLine(
      Offset(size.width * 0.42, size.height * 0.25),
      Offset(size.width * 0.58, size.height * 0.25),
      stroke,
    );

    final badge = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.24,
        size.height * 0.28,
        size.width * 0.52,
        size.height * 0.62,
      ),
      Radius.circular(size.width * 0.055),
    );
    canvas.drawRRect(badge, stroke);

    canvas.drawCircle(
      Offset(centerX, size.height * 0.48),
      size.width * 0.075,
      stroke,
    );
    canvas.drawLine(
      Offset(size.width * 0.38, size.height * 0.65),
      Offset(size.width * 0.62, size.height * 0.65),
      stroke,
    );
    canvas.drawLine(
      Offset(size.width * 0.41, size.height * 0.76),
      Offset(size.width * 0.59, size.height * 0.76),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _EventBadgeIconPainter oldDelegate) {
    return oldDelegate.color != color;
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
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.elevatedSurface(context),
          border: Border.all(color: AppTheme.outline(context)),
        ),
        child: Icon(icon, color: AppTheme.textStrong(context), size: 30),
      ),
    );
  }
}

bool _looksLikeWebLink(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    return false;
  }

  if (trimmed.startsWith('www.')) {
    return true;
  }

  final uri = Uri.tryParse(trimmed);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}
