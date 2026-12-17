import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

// geolocator_android 4.6.2 reads the result of a failed Play Services task
// after delivering its error. That exception escapes Dart on Android's main
// thread. Query the system setting directly, including on app resume.
Future<bool> locationServicesEnabled() {
  if (!kIsWeb && Platform.isAndroid) return androidLocationEnabled();
  return Geolocator.isLocationServiceEnabled();
}

@visibleForTesting
Future<bool> androidLocationEnabled() async =>
    await const MethodChannel(
      'baraka30/location',
    ).invokeMethod<bool>('enabled') ??
    false;
