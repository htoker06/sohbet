/// Supabase bağlantı bilgileri.
/// Derlerken --dart-define ile verilebilir; verilmezse aşağıdaki varsayılanlar kullanılır.
/// (Bu anahtar herkese açık bir anahtardır; güvenliği veritabanındaki RLS kuralları sağlar.)
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://YOUR_PROJECT.supabase.co',
);
const supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'YOUR_PUBLISHABLE_KEY',
);
