import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Downloads a release APK into the app's cache and hands it to Android's
/// package installer.
///
/// The alternative was leaving the app for a browser and finding the APK
/// among a release page's assets by hand, then handing that file to a file
/// manager. Every step of that is a place for the user to get stuck, and
/// none of it is Unplug's fault, which is exactly why it should not be the
/// upgrade path.
///
/// The download itself is deliberately not streamed to the Downloads folder.
/// There is no way to write there without a permission prompt on modern
/// Android, and the installer only needs to read the file once, through a
/// content:// grant that [install] hands it. The cache directory is the
/// right home: it is private, it needs no permission, and the OS reclaims it
/// on its own.
class ApkDownloader {
  static const MethodChannel _channel = MethodChannel('unplug/apk');

  /// Downloads [url] to the cache directory, reporting progress in the range
  /// 0.0–1.0.
  ///
  /// Throws [ApkDownloadException] with a message meant for the user if
  /// anything goes wrong. Callers are expected to show it and offer the
  /// browser fallback rather than leaving a dead button on screen.
  static Future<File> download(
    String url, {
    required void Function(double progress) onProgress,
  }) async {
    final http.Client client = http.Client();
    File? partial;
    var complete = false;
    try {
      onProgress(0.0);

      final request = http.Request('GET', Uri.parse(url));
      final response = await client.send(request).timeout(
        const Duration(seconds: 60),
      );

      if (response.statusCode != 200) {
        throw ApkDownloadException(
          'The download failed (HTTP ${response.statusCode}).',
        );
      }

      final total = response.contentLength;
      final dir = await getTemporaryDirectory();
      partial = File('${dir.path}/unplug-update.apk');
      // A leftover from an interrupted attempt would otherwise be appended
      // to or mistaken for the new file.
      if (await partial.exists()) await partial.delete();

      final sink = partial.openWrite();
      var received = 0;
      var head = <int>[];
      try {
        await for (final chunk in response.stream.timeout(
          const Duration(seconds: 60),
        )) {
          if (head.length < 4) {
            head.addAll(chunk.take(4 - head.length));
          }
          received += chunk.length;
          sink.add(chunk);
          if (total != null && total > 0) {
            onProgress((received / total).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (!looksLikeApk(head)) {
        throw ApkDownloadException(
          "That wasn't an APK file. The release may have been taken down.",
        );
      }

      onProgress(1.0);
      complete = true;
      return partial;
    } on TimeoutException {
      throw ApkDownloadException('The download timed out.');
    } on SocketException {
      throw ApkDownloadException("Couldn't reach the server. Check your connection.");
    } on ApkDownloadException {
      rethrow;
    } on FormatException {
      throw ApkDownloadException("That link doesn't look right.");
    } catch (e) {
      throw ApkDownloadException('The download failed. ($e)');
    } finally {
      client.close();
      // A failed or rejected download leaves nothing for the installer to
      // pick up later, and a half-written APK would fail the install with a
      // far more confusing message.
      if (!complete && partial != null) {
        try {
          if (await partial.exists()) await partial.delete();
        } catch (_) {}
      }
    }
  }

  /// Asks Android to install [file].
  ///
  /// The three outcomes are deliberately distinct. Collapsing them into a
  /// boolean — which this used to do — meant "you have not granted the install
  /// permission yet, and I have opened the screen that grants it" was reported
  /// to the user as a failed install. On a first update that sent people who
  /// had done exactly the right thing straight to the browser fallback.
  static Future<InstallOutcome> install(File file) async {
    try {
      final outcome = await _channel.invokeMethod<String>('installApk', {
        'path': file.path,
      });
      switch (outcome) {
        case 'handed_off':
          return InstallOutcome.handedOff;
        case 'needs_permission':
          return InstallOutcome.needsPermission;
        default:
          return InstallOutcome.failed;
      }
    } on MissingPluginException {
      return InstallOutcome.failed;
    } on PlatformException {
      return InstallOutcome.failed;
    }
  }

  /// Whether this app may currently open the package installer.
  ///
  /// Asked on resume, after [install] returned
  /// [InstallOutcome.needsPermission] and the user went to the settings screen.
  /// If they granted it, the install can be resumed with the file that is
  /// already on disk. On error this says false: waiting one more resume is
  /// better than opening an installer that cannot work.
  static Future<bool> canInstall() async {
    try {
      final allowed = await _channel.invokeMethod<bool>('canInstallApk');
      return allowed ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the per-app "allow from this source" screen.
  static Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod<bool>('openInstallPermissionSettings');
    } catch (_) {}
  }

  /// Whether the bytes at the head of a file are a ZIP local-file header,
  /// which every APK starts with.
  ///
  /// This check is the reason the browser fallback can be trusted. GitHub
  /// answers a missing or renamed asset with a 200 and an HTML error page,
  /// and an HTML page named `.apk` handed straight to the package installer
  /// produces either a silent failure or a confusing system dialog. Four
  /// bytes rule that out before anything else happens.
  @visibleForTesting
  static bool looksLikeApk(List<int> bytes) {
    if (bytes.length < 4) return false;
    return bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;
  }

  static Future<bool> looksLikeApkFile(File file) async {
    try {
      final handle = await file.open();
      try {
        final head = await handle.read(4);
        return looksLikeApk(head);
      } finally {
        await handle.close();
      }
    } catch (_) {
      return false;
    }
  }
}

class ApkDownloadException implements Exception {
  final String message;
  const ApkDownloadException(this.message);
  @override
  String toString() => message;
}

/// What the package installer did with a downloaded APK.
enum InstallOutcome {
  /// The system installer was opened. The user still has to confirm it.
  handedOff,

  /// This app is not allowed to install packages yet. The settings screen for
  /// that permission has already been opened; the install can continue once
  /// the user returns, without downloading anything again.
  needsPermission,

  /// The installer could not be opened at all.
  failed,
}