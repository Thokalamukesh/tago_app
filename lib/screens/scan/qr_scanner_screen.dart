import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../providers/contact_provider.dart';
import 'scanned_web_details_screen.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  Future<void> _handleScan(String? rawValue) async {
    if (_handled || rawValue == null || rawValue.trim().isEmpty) {
      return;
    }

    _handled = true;
    final trimmedValue = rawValue.trim();
    final contactProvider = context.read<ContactProvider>();
    final contact = await contactProvider.addFromQrPayload(trimmedValue);

    if (!mounted) {
      return;
    }

    if (contact != null) {
      Navigator.of(context).pop(contact.id);
      return;
    }

    if (_looksLikeWebLink(trimmedValue)) {
      await _controller.stop();
      if (!mounted) {
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ScannedWebDetailsScreen(rawValue: trimmedValue),
        ),
      );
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
    _handled = false;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR Scanner')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scanSize = [
            constraints.maxWidth * 0.76,
            constraints.maxHeight * 0.52,
            320.0,
          ].reduce((value, element) => value < element ? value : element);
          final width = scanSize;
          final height = scanSize;
          final left = (constraints.maxWidth - width) / 2;
          final top = (constraints.maxHeight - height) / 2;
          final scanRect = Rect.fromLTWH(left, top, width, height);

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MobileScanner(
                controller: _controller,
                scanWindow: scanRect,
                onDetect: (capture) {
                  final code = capture.barcodes.firstOrNull?.rawValue;
                  _handleScan(code);
                },
              ),
              CustomPaint(
                painter: _ScannerMaskPainter(scanRect: scanRect),
              ),
              Positioned.fromRect(
                rect: scanRect,
                child: const _ScannerFrame(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ScannerMaskPainter extends CustomPainter {
  const _ScannerMaskPainter({required this.scanRect});

  final Rect scanRect;

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Offset.zero & size;
    final cutout = RRect.fromRectAndRadius(scanRect, const Radius.circular(28));
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(screen)
      ..addRRect(cutout);

    canvas.drawPath(path, Paint()..color = Colors.black.withOpacity(0.46));
  }

  @override
  bool shouldRepaint(covariant _ScannerMaskPainter oldDelegate) {
    return oldDelegate.scanRect != scanRect;
  }
}

class _ScannerFrame extends StatelessWidget {
  const _ScannerFrame();

  @override
  Widget build(BuildContext context) {
    return const Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(28)),
              border: Border.fromBorderSide(
                BorderSide(color: Color(0x66FFFFFF), width: 1.2),
              ),
            ),
          ),
        ),
        _ScannerCorner(alignment: Alignment.topLeft),
        _ScannerCorner(alignment: Alignment.topRight),
        _ScannerCorner(alignment: Alignment.bottomLeft),
        _ScannerCorner(alignment: Alignment.bottomRight),
      ],
    );
  }
}

class _ScannerCorner extends StatelessWidget {
  const _ScannerCorner({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final isTop = alignment.y < 0;
    final isLeft = alignment.x < 0;

    return Align(
      alignment: alignment,
      child: Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: isTop && isLeft ? const Radius.circular(28) : Radius.zero,
            topRight:
                isTop && !isLeft ? const Radius.circular(28) : Radius.zero,
            bottomLeft:
                !isTop && isLeft ? const Radius.circular(28) : Radius.zero,
            bottomRight:
                !isTop && !isLeft ? const Radius.circular(28) : Radius.zero,
          ),
          border: Border(
            top: isTop
                ? const BorderSide(color: Color(0xFF78A4FF), width: 5)
                : BorderSide.none,
            left: isLeft
                ? const BorderSide(color: Color(0xFF78A4FF), width: 5)
                : BorderSide.none,
            right: !isLeft
                ? const BorderSide(color: Color(0xFF78A4FF), width: 5)
                : BorderSide.none,
            bottom: !isTop
                ? const BorderSide(color: Color(0xFF78A4FF), width: 5)
                : BorderSide.none,
          ),
        ),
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
