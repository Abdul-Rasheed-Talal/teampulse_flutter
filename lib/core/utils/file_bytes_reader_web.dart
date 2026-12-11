import 'dart:typed_data';

import 'package:http/http.dart' as http;

Future<String> createTempVoicePath(String fileName) async {
  return fileName;
}

Future<Uint8List> readRecordedBytes(String path) async {
  final response = await http.get(Uri.parse(path));
  if (response.statusCode >= 200 && response.statusCode < 300) {
    return response.bodyBytes;
  }
  return Uint8List(0);
}
