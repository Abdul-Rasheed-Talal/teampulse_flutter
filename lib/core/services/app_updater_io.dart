import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/app_release.dart';

const _channel = MethodChannel('com.teampulse.updater');

Future<void> downloadAndInstallApk(
  AppRelease release, {
  void Function(double progress)? onProgress,
}) async {
  if (!Platform.isAndroid) {
    final uri = Uri.tryParse(release.apkUrl);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return;
  }

  final client = http.Client();
  try {
    final request = http.Request('GET', Uri.parse(release.apkUrl));
    final response = await client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Failed to download update (HTTP ${response.statusCode})',
      );
    }

    final totalBytes = response.contentLength ?? 0;
    final dir = await getTemporaryDirectory();
    final apkFile = File(
      '${dir.path}${Platform.pathSeparator}TeamPulse_v${release.versionName}_b${release.buildNumber}.apk',
    );
    if (await apkFile.exists()) {
      await apkFile.delete();
    }

    final sink = apkFile.openWrite();
    var received = 0;
    await for (final chunk in response.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (totalBytes > 0 && onProgress != null) {
        onProgress((received / totalBytes).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    onProgress?.call(1.0);

    await _channel.invokeMethod<void>('installApk', {'path': apkFile.path});
  } finally {
    client.close();
  }
}
