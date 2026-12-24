/// Cloud ki settings build ke waqt aati hain:
///   flutter build apk --release --dart-define-from-file=env.json
/// Publishable key public hoti hai (RLS data ki hifazat karta hai), is liye app mein rakhna theek hai.
/// Secret/service key yahan kabhi na dalein.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_KEY');
const siteUrl = String.fromEnvironment('SITE_URL');

bool get configured => supabaseUrl.startsWith('http') && supabaseKey.isNotEmpty;

/// Website ka pata, aakhri / ke baghair.
String site(String path) => '${siteUrl.replaceAll(RegExp(r'/+$'), '')}$path';
