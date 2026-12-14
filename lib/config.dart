/// Supabase bağlantı bilgileri.
/// Derlerken --dart-define ile verilebilir; verilmezse aşağıdaki varsayılanlar kullanılır.
/// (Bu anahtar herkese açık bir anahtardır; güvenliği veritabanındaki RLS kuralları sağlar.)
const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://gdisavlbfztrnhrnzzaw.supabase.co',
);
const supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_XWIbKmp5wZ8ekvIixH2pSQ_L3VBRvmB',
);
