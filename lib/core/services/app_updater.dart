import '../../models/app_release.dart';
import 'app_updater_web.dart' if (dart.library.io) 'app_updater_io.dart'
    as impl;

class AppVersionInfo {
  static const String currentVersionName = '1.1.0';
  static const int currentBuildNumber = 2;
}

class AppUpdater {
  static Future<void> downloadAndInstall(
    AppRelease release, {
    void Function(double progress)? onProgress,
  }) {
    return impl.downloadAndInstallApk(release, onProgress: onProgress);
  }
}
