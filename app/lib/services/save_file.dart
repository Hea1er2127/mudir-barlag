import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';

/// Saves a file. In the browser it downloads; on a phone the system asks where
/// to put it. Returns the path or name, or null when cancelled.
Future<String?> saveBytes(String title, Uint8List bytes, String extension, MimeType mimeType) async {
  final safe = title.replaceAll(RegExp(r'[^\w\-а-яА-ЯёЁäçňöşüýžÄÇŇÖŞÜÝŽ ]'), '_');
  final name = safe.isEmpty ? 'file' : safe;
  if (kIsWeb) {
    return FileSaver.instance.saveFile(name: name, bytes: bytes, fileExtension: extension, mimeType: mimeType);
  }
  return FileSaver.instance.saveAs(name: name, bytes: bytes, fileExtension: extension, mimeType: mimeType);
}
