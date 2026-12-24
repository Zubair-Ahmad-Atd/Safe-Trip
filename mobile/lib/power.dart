import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native taraf se khabar: phone band karne ka menu khula ya screen band hui.
/// Sirf Android par; baqi jagah khamosh rehta hai.
class PowerWatch {
  static const _channel = EventChannel('nigehban/power');

  static Stream<String> stream() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const Stream.empty();
    }
    return _channel.receiveBroadcastStream().map((e) => e.toString());
  }
}

/// Battery kitni bachi hai (sirf Android). Na mile to null.
Future<int?> batteryLevel() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final v = await const MethodChannel('nigehban/battery').invokeMethod<int>('level');
    return (v != null && v >= 0 && v <= 100) ? v : null;
  } catch (_) {
    return null;
  }
}
