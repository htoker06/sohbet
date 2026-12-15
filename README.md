# Sohbet

WhatsApp benzeri, Flutter + Supabase ile yazılmış Android ve iPhone mesajlaşma uygulaması. Uygulama dili Türkçedir.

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
3. `main` dalına yüklediğinde GitHub Actions Android için **Sohbet.apk**, iPhone için **Sohbet.ipa** üretir; **Releases** sayfasından indirebilirsin.

## iPhone'a kurulum
IPA dosyası Apple imzası olmadan derlenir (ücretli Apple geliştirici hesabı gerekmez).
1. Bilgisayara [Sideloadly](https://sideloadly.io) veya [AltStore](https://altstore.io) kur.
2. iPhone'u kabloyla bağla, **Sohbet.ipa** dosyasını sürükle ve kendi Apple kimliğinle imzalayıp kur.
3. iPhone'da **Ayarlar > Genel > VPN ve Aygıt Yönetimi** bölümünden geliştiriciye güven.
4. Ücretsiz Apple kimliğiyle imza 7 gün geçerlidir; sonra aynı araçla yenilemen gerekir.
   App Store / TestFlight dağıtımı için Apple Developer Program üyeliği (yıllık ücretli) gerekir.
