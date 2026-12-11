import 'package:url_launcher/url_launcher.dart';

import '../../models/app_release.dart';

Future<void> downloadAndInstallApk(
  AppRelease release, {
  void Function(double progress)? onProgress,
}) async {
  onProgress?.call(1.0);
  final uri = Uri.tryParse(release.apkUrl);
  if (uri != null) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
