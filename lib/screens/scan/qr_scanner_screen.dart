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
          final width = constraints.maxWidth * 0.86;
          final height = constraints.maxHeight * 0.28;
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
              Container(color: Colors.black.withOpacity(0.24)),
              Positioned.fromRect(
                rect: scanRect,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          );
        },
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
