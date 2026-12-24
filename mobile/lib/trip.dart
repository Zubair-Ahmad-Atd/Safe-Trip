import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'cloud.dart';
import 'power.dart';
import 'recorder.dart';
import 'widgets.dart';

/// Safar ke dauran ki kaali screen.
/// 3 dafa tez tap: khufia alert. Daba kar rakhna: PIN se safar khatam.
/// Safar ke dauran phone band karne ki koshish bhi alert bhejti hai.
class TripPage extends StatefulWidget {
  const TripPage({super.key, required this.trip});
  final Map<String, dynamic> trip;
  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  late Trip trip = Trip(widget.trip);
  late final String id = trip.id;
  late final EvidenceRecorder recorder = EvidenceRecorder(id);
  final List<DateTime> taps = [];
  StreamSubscription<Position>? gps;
  StreamSubscription<String>? power;
  Position? position;
  Timer? beat, tick;
  DateTime? lastOk;
  String pendingReason = '';
  bool sending = false, confirmed = false, done = false, hint = true;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    confirmed = trip.isEmergency;
    if (confirmed) recorder.start();
    if (trip.preRecord) recorder.start(); // pehle se recording, lekin ghar walon ko tab tak nahi dikhti
    listenGps();
    power = PowerWatch.stream().listen((event) {
      // Safar mein phone band karne ki koshish: foran alert.
      if (event == 'power_menu') raise('power_menu');
    });
    beat = Timer.periodic(const Duration(seconds: 10), (_) => send());
    tick = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
    send();
    showHint(8);
  }

  void listenGps() {
    gps = Geolocator.getPositionStream(locationSettings: settings()).listen(
      (p) => position = p,
      onError: (Object e) {
        debugPrint('Location nahi mili: $e');
        gps?.cancel();
        gps = null;
      },
    );
  }

  LocationSettings settings() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return const LocationSettings();
    return AndroidSettings(
      intervalDuration: const Duration(seconds: 10),
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'Nigehban',
        notificationText: 'Safar jaari hai, aap mehfooz hain',
        enableWakeLock: true,
        setOngoing: true,
      ),
    );
  }

  Future<void> send() async {
    if (sending || done) return;
    sending = true;
    if (gps == null) listenGps();
    try {
      if (pendingReason.isNotEmpty) {
        await cloud.rpc('trigger_alert', params: {'trip': id, 'why': pendingReason});
        pendingReason = '';
      }
      final level = await batteryLevel();
      final p = position;
      final status = await cloud.rpc('heartbeat', params: {
        'trip': id, 'lat': p?.latitude, 'lng': p?.longitude, 'accuracy': p?.accuracy, 'battery': level,
      }).timeout(const Duration(seconds: 20));
      lastOk = DateTime.now();
      if (status == 'emergency' && !confirmed) {
        confirmed = true;
        recorder.start();
        HapticFeedback.heavyImpact();
        Timer(const Duration(milliseconds: 280), HapticFeedback.heavyImpact);
      } else if (status == 'ended') {
        close();
      }
    } catch (e) {
      debugPrint('Cloud tak nahi pohancha, phir koshish hogi: $e');
    } finally {
      sending = false;
      if (mounted) setState(() {});
    }
  }

  void raise(String reason) {
    if (confirmed || pendingReason.isNotEmpty) {
      pendingReason = pendingReason.isEmpty ? reason : pendingReason;
    } else {
      pendingReason = reason;
    }
    recorder.start();
    setState(() => hint = false);
    HapticFeedback.heavyImpact();
    send();
  }

  void tap() {
    final now = DateTime.now();
    taps
      ..removeWhere((t) => now.difference(t) > const Duration(milliseconds: 1200))
      ..add(now);
    if (taps.length < 3) return showHint(3);
    taps.clear();
    raise('secret');
  }

  void showHint(int seconds) {
    setState(() => hint = true);
    Timer(Duration(seconds: seconds), () { if (mounted && !confirmed) setState(() => hint = false); });
  }

  Future<void> finish() async {
    final pin = await askPin(context, 'Safar khatam karne ka PIN');
    if (pin == null || !mounted) return;
    try {
      final r = await cloud.rpc('finish_trip', params: {'trip': id, 'pin': pin}) as String;
      if (r == 'ok' && !confirmed && trip.preRecord) unawaited(clearRecording());
      if (r == 'ok' || r == 'gone') return close();
      if (r == 'duress') return close(); // dabao wala PIN: khamoshi se alert, user ko "khatam" dikhao
      if (r == 'wait' && mounted) return toast(context, 'Bohat ghalat PIN. 1 minute baad dobara.', bad: true);
      if (mounted) toast(context, 'PIN ghalat hai', bad: true);
    } catch (e) {
      if (mounted) toast(context, explain(e), bad: true);
    }
  }

  /// Khairiyat se pohanche: pehle se hui recording ki files mita dein. Alert laga ho to cloud khud rok deta hai.
  Future<void> clearRecording() async {
    try {
      await recorder.stop();
      final store = cloud.storage.from('evidence');
      // Ek dafa mein 100 files aati hain, lambi recording mein kai chakkar lagte hain.
      for (var turn = 0; turn < 20; turn++) {
        final files = await store.list(path: '$myId/$id');
        if (files.isEmpty) break;
        await store.remove([for (final f in files) '$myId/$id/${f.name}']);
      }
    } catch (e) {
      debugPrint('Recording nahi miti: $e');
    }
  }

  String get statusText {
    final left = trip.expiresAt.difference(DateTime.now()).inMinutes;
    final silent = lastOk == null ? 99 : DateTime.now().difference(lastOk!).inSeconds;
    return '${left > 0 ? '$left minute baqi' : 'Waqt poora ho gaya'}\n'
        '${silent < 25 ? 'Nigehbanon se raabta jaari' : 'Internet nahi mila, koshish jaari'}\n\n'
        '3 dafa tez tap: khufia alert\n'
        'Daba kar rakhein: PIN se khatam';
  }

  void close() {
    if (done || !mounted) return;
    done = true;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    beat?.cancel();
    tick?.cancel();
    gps?.cancel();
    power?.cancel();
    recorder.stop();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: tap,
            onLongPress: finish,
            child: SizedBox.expand(
              child: Center(
                child: confirmed
                    ? const Text('✓✓', style: TextStyle(color: Color(0xFF2A2A2A), fontSize: 20))
                    : AnimatedOpacity(
                        opacity: hint ? 1 : 0,
                        duration: const Duration(milliseconds: 400),
                        child: Text(statusText, textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF9AA0A6), fontSize: 16, height: 1.6)),
                      ),
              ),
            ),
          ),
        ),
      );
}
