import 'package:flutter/services.dart';

class AndroidUpdateInstaller {
  const AndroidUpdateInstaller();
  static const _channel = MethodChannel('com.drhair.app/android_update');

  Future<int> androidSdk() async =>
      await _channel.invokeMethod<int>('androidSdk') ?? 0;

  Future<bool> canInstall() async =>
      await _channel.invokeMethod<bool>('canInstall') ?? false;

  Future<void> openInstallSettings() =>
      _channel.invokeMethod<void>('openInstallSettings');

  Future<void> install({required String path, required String signerSha256}) =>
      _channel.invokeMethod<void>('install', {
        'path': path,
        'signerSha256': signerSha256,
      });
}
