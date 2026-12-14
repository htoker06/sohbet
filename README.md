# Sohbet

WhatsApp benzeri, Flutter + Supabase ile yazılmış Android mesajlaşma uygulaması.

## Özellikler
- E-posta ile kayıt / giriş, benzersiz kullanıcı adı
- Birebir ve grup sohbetleri
- Anlık mesajlaşma (Supabase Realtime)
- Fotoğraf gönderme (kamera / galeri)
- Okundu bilgisi (mavi tik), okunmamış mesaj sayacı
- "yazıyor..." göstergesi, çevrimiçi / son görülme
- Profil fotoğrafı, isim ve "hakkında" düzenleme
- Mesajı herkesten silme (uzun bas)

## Kurulum
1. `supabase/schema.sql` dosyasını Supabase SQL Editor'de çalıştır.
2. Supabase bağlantı bilgileri `lib/config.dart` içinde.
3. `main` dalına yüklediğinde GitHub Actions APK ve AAB üretir; **Releases** sayfasından indirebilirsin.
