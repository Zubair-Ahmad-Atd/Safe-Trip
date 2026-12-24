import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import 'cloud.dart';

/// Safar se pehle location, camera aur mic ki ijazat. Location ke baghair safar
/// nahi chalta; camera ya mic na mile to baqi app phir bhi chalti hai.
/// Null matlab sab theek; warna masle ki baat Roman Urdu mein.
Future<String?> askPermissions() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    return 'Phone ki Location (GPS) on karein, phir dobara koshish karein.';
  }
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
    return 'Location ki ijazat zaroori hai. Phone ki Settings mein Nigehban ko Location dein.';
  }
  try {
    final mic = AudioRecorder();
    await mic.hasPermission();
    await mic.dispose();
  } catch (_) {}
  try {
    final lenses = await availableCameras();
    if (lenses.isNotEmpty) {
      final cam = CameraController(lenses.first, ResolutionPreset.medium, enableAudio: false);
      await cam.initialize();
      await cam.dispose();
    }
  } catch (_) {}
  return null;
}

/// Emergency (ya pehle se recording) mein photos aur 10 second ke audio tukre
/// cloud par bhejta hai. Har tukra alag jata hai, taake phone band ho to pehle wale mehfooz hon.
class EvidenceRecorder {
  EvidenceRecorder(this.tripId);
  final String tripId;
  bool _running = false;
  int _count = 0;
  CameraController? _cam;
  AudioRecorder? _mic;

  void start() {
    if (_running) return;
    _running = true;
    _photos();
    _audio();
  }

  /// Camera aur mic foran chhor deta hai, taake safar ke baad phone par koi aur app unhein le sake.
  Future<void> stop() async {
    _running = false;
    final cam = _cam, mic = _mic;
    _cam = null;
    _mic = null;
    try {
      await cam?.dispose();
    } catch (_) {}
    try {
      await mic?.stop();
    } catch (_) {}
  }

  Future<void> _photos() async {
    for (var i = 0; _running; i++) {
      CameraController? cam;
      try {
        final lenses = await availableCameras();
        if (lenses.isEmpty) return;
        final back = lenses.where((c) => c.lensDirection != CameraLensDirection.front);
        final front = lenses.where((c) => c.lensDirection == CameraLensDirection.front);
        final wanted = i.isEven ? back : front; // baari baari dono taraf
        cam = CameraController(wanted.isEmpty ? lenses.first : wanted.first, ResolutionPreset.medium, enableAudio: false);
        _cam = cam;
        await cam.initialize();
        if (!_running) break;
        final shot = await cam.takePicture();
        await _upload('photo', await shot.readAsBytes(), 'jpg', 'image/jpeg');
      } catch (e) {
        debugPrint('Photo nahi hui: $e');
      } finally {
        if (_cam == cam) _cam = null;
        try {
          await cam?.dispose();
        } catch (_) {}
      }
      if (!_running) break;
      await Future<void>.delayed(const Duration(seconds: 6));
    }
  }

  Future<void> _audio() async {
    final mic = AudioRecorder();
    _mic = mic;
    // WAV har jagah chalta hai (browser bhi), aur hamara cloud sirf wav/jpeg leta hai.
    const config = RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1);
    try {
      while (_running) {
        try {
          if (!await mic.hasPermission()) {
            await Future<void>.delayed(const Duration(seconds: 5));
            continue;
          }
          final path = kIsWeb ? 'clip.wav' : '${(await getTemporaryDirectory()).path}/clip.wav';
          await mic.start(config, path: path);
          await Future<void>.delayed(const Duration(seconds: 10));
          final file = await mic.stop();
          if (file == null) continue;
          final bytes = await XFile(file).readAsBytes();
          unawaited(_upload('audio', bytes, 'wav', 'audio/wav')
              .catchError((Object e) => debugPrint('Audio nahi gayi: $e')));
        } catch (e) {
          debugPrint('Audio nahi hui: $e');
          await Future<void>.delayed(const Duration(seconds: 5));
        }
      }
    } finally {
      await mic.dispose();
    }
  }

  Future<void> _upload(String kind, Uint8List bytes, String ext, String type) async {
    final path = '$myId/$tripId/${DateTime.now().millisecondsSinceEpoch}-${_count++}.$ext';
    await cloud.storage.from('evidence').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type));
    await cloud.rpc('add_evidence', params: {'trip': tripId, 'kind': kind, 'path': path});
  }
}
