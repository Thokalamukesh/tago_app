import 'dart:async';
import 'dart:convert';

import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/platform_tags.dart';

class NfcService {
  static const String unavailableMessage =
      'NFC is turned off or not supported on this phone. Turn on NFC in system settings and try again.';

  Future<bool> isAvailable() {
    return NfcManager.instance.isAvailable();
  }

  Future<void> sharePayloadToTag({
    required String payload,
    void Function(String message)? onStatus,
  }) async {
    final available = await isAvailable();
    if (!available) {
      throw Exception(unavailableMessage);
    }

    await NfcManager.instance.startSession(
      onDiscovered: (NfcTag tag) async {
        try {
          final message = NdefMessage(<NdefRecord>[
            NdefRecord.createText(payload),
          ]);
          final ndef = Ndef.from(tag);
          if (ndef != null) {
            if (!ndef.isWritable) {
              throw Exception('Tag is read-only');
            }
            await ndef.write(message);
          } else {
            final formatable = NdefFormatable.from(tag);
            if (formatable == null) {
              throw Exception(
                'This NFC card cannot be set up. Use a blank NDEF-formatable tag.',
              );
            }
            onStatus?.call('Formatting blank NFC card...');
            await formatable.format(message);
          }

          NfcManager.instance
              .stopSession(alertMessage: 'Card shared successfully');
          onStatus?.call('Card written to NFC tag');
        } catch (error) {
          NfcManager.instance.stopSession(errorMessage: 'NFC share failed');
          rethrow;
        }
      },
    );
  }

  Future<String> readPayloadFromTag() async {
    final available = await isAvailable();
    if (!available) {
      throw Exception(unavailableMessage);
    }

    final completer = Completer<String>();

    await NfcManager.instance.startSession(
      onDiscovered: (NfcTag tag) async {
        try {
          final ndef = Ndef.from(tag);
          final records = ndef?.cachedMessage?.records;

          if (records == null || records.isEmpty) {
            throw Exception('No NFC card payload found');
          }

          final payload = _parseTextPayload(records.first.payload).trim();
          if (payload.isEmpty) {
            throw Exception('The NFC card is empty');
          }

          NfcManager.instance.stopSession(alertMessage: 'Card received');
          if (!completer.isCompleted) {
            completer.complete(payload);
          }
        } catch (error) {
          NfcManager.instance.stopSession(errorMessage: 'NFC read failed');
          if (!completer.isCompleted) {
            completer.completeError(error);
          }
        }
      },
    );

    return completer.future;
  }

  Future<void> readUserIdFromTag({
    required void Function(String userId) onRead,
    void Function(String error)? onError,
  }) async {
    try {
      final userId = await readPayloadFromTag();
      onRead(userId);
    } catch (error) {
      onError?.call(error.toString());
    }
  }

  String _parseTextPayload(List<int> payload) {
    if (payload.isEmpty) {
      return '';
    }

    final languageCodeLength = payload.first & 0x3F;
    final textBytes = payload.sublist(1 + languageCodeLength);
    return utf8.decode(textBytes, allowMalformed: true);
  }

  void stopSession() {
    NfcManager.instance.stopSession();
  }
}
