import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class ReferenceQrWidget extends StatelessWidget {
  const ReferenceQrWidget({
    super.key,
    required this.data,
    required this.size,
    this.locked = false,
  });

  final String data;
  final double size;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    const qrColor = Color(0xFF3144A7);
    final cardSize = size * 0.9;
    final qrSize = cardSize * 0.86;
    final radius = BorderRadius.circular(size * 0.14);

    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Container(
          width: cardSize,
          height: cardSize,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: radius,
            border: Border.all(
              color: const Color(0xFFE0E6F7),
              width: size * 0.018,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A0F173A),
                blurRadius: 30,
                offset: Offset(0, 18),
              ),
              BoxShadow(
                color: Color(0x0D3144A7),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: Colors.white),
                ),
                SizedBox(
                  width: qrSize,
                  height: qrSize,
                  child: QrImageView(
                    data: data,
                    size: qrSize,
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.white,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.circle,
                      color: qrColor,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.circle,
                      color: qrColor,
                    ),
                  ),
                ),
                if (locked)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: radius,
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            color: Colors.white.withOpacity(0.22),
                          ),
                        ),
                      ),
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
