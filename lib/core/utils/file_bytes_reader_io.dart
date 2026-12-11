import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

Future<String> createTempVoicePath(String fileName) async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}${Platform.pathSeparator}$fileName';
}

Future<Uint8List> readRecordedBytes(String path) async {
  final file = File(path);
  if (await file.exists()) {
    return file.readAsBytes();
  }
  return Uint8List(0);
}
