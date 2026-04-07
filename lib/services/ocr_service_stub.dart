import '../models/ocr_contact_data.dart';

class OcrService {
  Future<OcrContactData?> scanBusinessCardFromCamera() async {
    throw Exception('OCR scanning is not supported on web.');
  }

  Future<OcrContactData?> scanBusinessCardFromGallery() async {
    throw Exception('OCR scanning is not supported on web.');
  }

  Future<OcrContactData?> scanBusinessCardFromFile(String path) async {
    throw Exception('OCR scanning is not supported on web.');
  }

  OcrContactData extractContactFromText(String text) {
    return OcrContactData(rawText: text);
  }
}
