import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';

SupabaseClient get cloud => Supabase.instance.client;
String? get myId => cloud.auth.currentUser?.id;

Future<void> connect() => Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);

/// Error ka wo hissa jo user ke kaam ka hai, saaf Roman Urdu mein.
String explain(Object e) {
  final raw = switch (e) {
    AuthException(:final message) => message,
    PostgrestException(:final message) => message,
    StorageException(:final message) => message,
    String s => s,
    _ => e.toString(),
  };
  final low = raw.toLowerCase();
  if (low.contains('failed host lookup') || low.contains('socketexception') || low.contains('clientexception') ||
      low.contains('timeout') || low.contains('network') || low.contains('connection')) {
    return 'Internet nahi mila. Connection check kar ke dobara koshish karein.';
  }
  if (low.contains('invalid login credentials')) return 'Email ya password ghalat hai.';
  if (low.contains('already registered') || low.contains('already been registered') || low.contains('already exists')) {
    return 'Is email se account pehle se bana hua hai. Login karein.';
  }
  if (low.contains('email not confirmed')) return 'Pehle apni email mein aaya tasdeeq ka link dabayein, phir login karein.';
  if (low.contains('rate limit') || low.contains('too many') || low.contains('security purposes')) {
    return 'Bohat jaldi jaldi koshish hui. Thori dair baad dobara karein.';
  }
  if (low.contains('password') && (low.contains('weak') || low.contains('at least'))) {
    return 'Password kamzor hai. Kam az kam 8 harf, number ke saath rakhein.';
  }
  if (low.contains('jwt') || low.contains('refresh token') || low.contains('not authenticated')) {
    return 'Aap ka login khatam ho gaya. Dobara login karein.';
  }
  // Hamare database ke apne paighaam pehle se Roman Urdu mein hain.
  if (e is PostgrestException || e is String) return raw;
  return 'Kuch ghalat ho gaya. Dobara koshish karein.';
}

/// Alert kis wajah se laga.
const reasonText = {
  'secret': 'Khufia ishara diya gaya',
  'sos': 'SOS dabaya gaya',
  'power_button': 'Power button se SOS diya gaya',
  'power_menu': 'Phone band karne ki koshish hui',
  'timer': 'Pohanchne ka waqt guzar gaya',
  'signal_lost': 'Phone ka raabta toot gaya',
  'stolen': 'Phone chhin jane ki khabar di gayi',
  'wrong_pin': 'Baar baar ghalat PIN dala gaya',
  'duress': 'Dabao wala PIN dala gaya',
};

class Trip {
  Trip(this.map);
  final Map<String, dynamic> map;
  String get id => map['id'] as String;
  String get status => map['status'] as String? ?? 'active';
  String? get reason => map['reason'] as String?;
  String get name => (map['user_name'] as String?)?.trim().isNotEmpty == true ? map['user_name'] as String : 'Koi';
  String get destination => (map['destination'] as String?) ?? '';
  bool get preRecord => map['pre_record'] as bool? ?? false;
  int? get battery => map['battery'] as int?;
  DateTime get expiresAt => DateTime.parse(map['expires_at'] as String).toLocal();
  DateTime? get emergencyAt => _t(map['emergency_at']);
  DateTime? get endedAt => _t(map['ended_at']);
  DateTime get lastSeen => DateTime.parse(map['last_seen'] as String).toLocal();
  bool get isEmergency => status == 'emergency';
  bool get isActive => status == 'active';
}

DateTime? _t(Object? v) => v == null ? null : DateTime.parse(v as String).toLocal();
