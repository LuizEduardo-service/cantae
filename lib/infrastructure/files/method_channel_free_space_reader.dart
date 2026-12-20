import 'package:flutter/services.dart';

import 'package:cantae/domain/studio/studio_ports.dart';

/// Free space for the app's files through `cantae/storage`, handled in
/// `MainActivity.kt` and `AppDelegate.swift` (STU-38).
class MethodChannelFreeSpaceReader implements FreeSpaceReader {
  const MethodChannelFreeSpaceReader();

  static const _channel = MethodChannel('cantae/storage');

  @override
  Future<int?> freeBytes() async {
    try {
      final value = await _channel.invokeMethod<Object?>('freeBytes');
      return value is int ? value : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
