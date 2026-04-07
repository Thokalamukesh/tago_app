class NfcService {
  static const String unavailableMessage =
      'NFC is not supported in the browser.';

  Future<bool> isAvailable() async {
    return false;
  }

  Future<void> sharePayloadToTag({
    required String payload,
    void Function(String message)? onStatus,
  }) async {
    throw Exception(unavailableMessage);
  }

  Future<String> readPayloadFromTag() async {
    throw Exception(unavailableMessage);
  }

  Future<void> readUserIdFromTag({
    required void Function(String userId) onRead,
    void Function(String error)? onError,
  }) async {
    onError?.call(unavailableMessage);
  }

  void stopSession() {}
}
