# NeuroScore

Dört kısa bilişsel mini oyun (tepki, dikkat, hafıza, görsel arama), her oyuna
0–100 arası bir skor ve bu skorların toplandığı bir sıralama tablosu sunan
Flutter uygulaması. Kullanıcı hesabı, skor kaydı ve sıralama Supabase
(PostgreSQL + Auth) üzerinde çalışır.

> **Önemli not:** NeuroScore eğlence ve kişisel gelişim takibi içindir. Tıbbi,
> klinik ya da bilimsel bir test değildir; skorlar tanı koymaz. Her oyunun
> ölçeği ayrıdır ve toplam skor standart bir ölçüm değildir.

Bu belge, projeyi sıfırdan kuran birinin izleyeceği yolu anlatır: hangi karar
neden alındı, hangi aşamada ne yapıldı, nasıl çalıştırılır ve nelerin
doğrulandığı / doğrulanmadığı.

---

## İçindekiler

1. [Özellikler](#1-özellikler) · [Ekran görüntüleri](#ekran-görüntüleri)
2. [Teknoloji yığını](#2-teknoloji-yığını)
3. [Proje yapısı](#3-proje-yapısı)
4. [Kurulum ve çalıştırma](#4-kurulum-ve-çalıştırma)
5. [Geliştirme aşamaları](#5-geliştirme-aşamaları)
6. [Mimari](#6-mimari)
7. [Oyunlar ve skor formülleri](#7-oyunlar-ve-skor-formülleri)
8. [Veritabanı ve güvenlik modeli](#8-veritabanı-ve-güvenlik-modeli)
9. [Gizlilik ve güvenlik kuralları](#9-gizlilik-ve-güvenlik-kuralları)
10. [Test ve doğrulama](#10-test-ve-doğrulama)
11. [Release derlemesi ve imzalama](#11-release-derlemesi-ve-imzalama)
12. [Bilinen sınırlar](#12-bilinen-sınırlar)
13. [Yol haritası](#13-yol-haritası)

---

## 1. Özellikler

- E-posta ve şifreyle kayıt / giriş / çıkış (Supabase Auth).
- Dört oyun: **Refleks**, **Odak** (Stroop), **Hafıza**, **Farklıyı bul**.
- Her oyun sonunda 0–100 skor, önceki en iyiyle kıyas ve son oyunların eğilim
  çizgisi.
- Ana ekranda "bilişsel ağ" haritası: her oyun bir düğüm, oynandıkça yanar.
- Sıralama tablosu: her oyundaki en iyi skorun toplamı.
- Profil: hesap bilgisi ve oyun başına rekorlar.
- Skorlar **sunucuda yeniden hesaplanır**; istemci yalnızca ham ölçüm gönderir.

## Ekran görüntüleri

Görüntüler Android emülatöründen alınmıştır. Hesap, ad, e-posta ve sıralama
bilgisi içeren ekranlar (Profil, Sıralama, giriş/kayıt) bilerek eklenmemiştir.

| Ana ekran (bilişsel ağ) | Oyun paneli | Refleks |
|---|---|---|
| <img src="docs/screenshots/01-ana-ekran.png" width="220"> | <img src="docs/screenshots/02-oyun-paneli.png" width="220"> | <img src="docs/screenshots/03-refleks.png" width="220"> |

| Hafıza · seviye | Hafıza · önizleme | Odak · giriş |
|---|---|---|
| <img src="docs/screenshots/04-hafiza-seviye.png" width="220"> | <img src="docs/screenshots/05-hafiza-onizleme.png" width="220"> | <img src="docs/screenshots/06-odak-giris.png" width="220"> |

| Odak · soru | Farklıyı bul |
|---|---|
| <img src="docs/screenshots/07-odak-soru.png" width="220"> | <img src="docs/screenshots/08-farkliyi-bul.png" width="220"> |

## 2. Teknoloji yığını

| Katman | Seçim | Neden |
|---|---|---|
| İstemci | Flutter (Dart `^3.10.3`), Material 3 | Tek kod tabanı, özel çizim (`CustomPainter`) ve animasyon kolaylığı |
| Backend | Supabase (PostgreSQL, Auth, RLS) | Hazır kimlik doğrulama, satır düzeyi güvenlik, ayrı sunucu yazmadan RPC |
| Paketler | `supabase_flutter`, `cupertino_icons` | Bilinçli olarak az bağımlılık |
| Tasarım | Koyu tema, tek vurgu rengi (yeşil), düz yüzeyler | Odaklanmayı bozmayan, tutarlı görünüm |

## 3. Proje yapısı

```
lib/
  main.dart                  Başlatma; Supabase ayarı yoksa uyarı ekranı
  main_shell.dart            Alt gezinme (Ağ / Sıralama / Profil)
  login.dart, signup.dart    Kimlik ekranları
  games_page.dart            Ana ekran: bilişsel ağ haritası ve düğüm paneli
  rank_page.dart             Sıralama
  profile_page.dart          Profil ve rekorlar
  games/
    game_catalog.dart        Veri odaklı oyun listesi (hazır / yakında)
    reaction_time_page.dart  Refleks
    stroop_page.dart         Odak
    memory_game.dart         Hafıza (+ memory_difficulty_page.dart)
    odd_one_out_page.dart    Farklıyı bul
    core/score_utils.dart    İstemci tarafı skor formülleri
    core/save_helper.dart    Sonucu kaydetme ve geri bildirim
  services/
    auth_service.dart        Supabase Auth'u saran tek giriş noktası
    result_service.dart      RPC, liderlik, rekorlar, önceki sonuçlar
  models/game_result.dart    Bir oyun sonucunun taşıyıcı modeli
  theme/app_theme.dart       Renk paleti ve tema
  widgets/game_kit.dart      Ortak oyun arayüz parçaları (sonuç özeti, eğilim çizgisi)
supabase/
  schema.sql                 Tablolar, fonksiyonlar, görünümler, RLS (tekrar çalıştırılabilir)
  test_scores.sql            Skor formülleri için 28 altın vektör testi
test/
  score_utils_test.dart      Dart skor birim testleri
  game_pages_test.dart       Oyun ekranı widget testleri
assets/images/               Hafıza oyunu kart görselleri
env.example.json             Ayar şablonu (gerçek değer içermez)
```

## 4. Kurulum ve çalıştırma

Gereksinimler: Flutter SDK (Dart ≥ 3.10), Android Studio / SDK (Android için),
bir Supabase projesi.

1. **Supabase projesi oluştur.** Panelden proje URL'sini ve *publishable* (anon)
   anahtarı not et.
2. **Şemayı yükle.** Supabase panelinde SQL Editor'ü aç, `supabase/schema.sql`
   dosyasının **tamamını** çalıştır. Dosya tekrar çalıştırılabilir. Liderlik
   görünümünü yeniden kurduğu için panel "destructive operation" uyarısı
   verebilir; görünüm veri tutmadığından onaylamak güvenlidir. Uyarıyı
   onaylamazsan şema yarım kalır ve Sıralama ekranı hata verir.
3. **Skor formüllerini doğrula (isteğe bağlı).** Şemadan *sonra*
   `supabase/test_scores.sql` dosyasını çalıştır. Hata yoksa "Tüm skor testleri
   geçti" mesajı çıkar. (Şemadan önce çalıştırırsan fonksiyonlar yoktur ve hata
   alırsın.)
4. **Yerel ayar dosyası oluştur.** `env.example.json` dosyasını `env.json` olarak
   kopyalayıp kendi URL ve publishable anahtarınla doldur. `env.json`
   `.gitignore`'dadır, depoya girmez.
5. **Çalıştır.**

```powershell
flutter pub get
flutter run --dart-define-from-file=env.json
```

Ayarlar verilmezse uygulama bir "Supabase ayarları eksik" ekranı gösterir.

Supabase panelinde ayrıca şunları gözden geçir: e-posta doğrulaması (Confirm
email), en düşük şifre uzunluğu, sızdırılmış şifre koruması ve Auth oran
sınırları. Bunlar panelden yönetilir; bu depodaki kod bunları belirleyemez.

## 5. Geliştirme aşamaları

Proje birkaç belirgin aşamada ilerledi. Her aşamanın nedeni ve çıktısı:

### Aşama 1 — Analiz
Mevcut başlangıç kodu incelendi. Başlıca bulgular: skorlar istemcide
hesaplanıyor ve doğrudan veritabanına yazılıyordu (istemciye güvenilen skor),
sıralama tanımı belirsizdi, oyunlar ortak bir arayüz diline sahip değildi ve
projede yinelenen kod vardı. Sonraki aşamaların yol haritası buradan çıktı.

### Aşama 2 — Firebase'den Supabase'e geçiş
Kimlik doğrulama ve veri katmanı Firebase'den Supabase'e taşındı. Gerekçe:
ilişkisel veri (kullanıcı → sonuçlar → sıralama) SQL ile daha doğal; satır
düzeyi güvenlik (RLS) ve `security definer` fonksiyonlarıyla "istemci yazamaz,
yalnızca sunucu doğrulayarak yazar" modeli kurulabiliyor. Geçişte:
- Firebase bağımlılıkları ve yapılandırma dosyaları projeden kaldırıldı.
- Tüm Supabase erişimi `AuthService` ve `ResultService` arkasına alındı;
  ekranlar sağlayıcıyı doğrudan bilmez.
- Anahtarlar kaynak koda gömülmedi; derleme sırasında `--dart-define-from-file`
  ile verilir.

### Aşama 3 — Sunucuda doğrulanan skor
`game_results` tablosuna istemci artık **yazamaz**. Tek yazma yolu
`submit_result` RPC'sidir (`security definer`). İstemci yalnızca ham ölçümleri
(tepki süreleri, doğru sayısı, deneme sayısı…) yollar; fonksiyon bunları
doğrular, skoru **kendisi hesaplar** ve kaydeder. Skor formülleri hem Dart'ta
hem SQL'de **tamsayı aritmetiğiyle** ve aynı "yarımı yukarı yuvarla" kuralıyla
yazıldı; böylece iki taraf birebir aynı sonucu verir. Aynı altın vektörler iki
tarafın testlerinde de kullanılır.

### Aşama 4 — Tasarım yenileme
Tüm ekranlar tek bir tasarım diline taşındı: koyu zemin, tek vurgu rengi,
düz yüzeyler. Ana ekran bir "nöron ağı" haritası oldu (oyunlar düğüm,
henüz yazılmamış oyunlar sönük düğüm). Ortak arayüz parçaları `game_kit.dart`
içinde toplandı, oyun listesi `game_catalog.dart` ile veri odaklı hale geldi
(yeni oyun eklemek bir kayıt eklemekle başlar).

### Aşama 5 — Açılış ekranı ve uygulama simgesi
Android'de açılışta görülen beyaz flaş giderildi: yerel açılış teması da koyu
yapıldı (normal, gece ve Android 12+ varyantları dahil). Uygulama simgesi,
koyu zemin üzerinde yeşil bir nöron ağı olarak yeniden çizildi (uyarlanabilir
simge + eski cihazlar için klasik simgeler).

### Aşama 6 — Oyunların kendi içinde iyileştirilmesi
Her oyun ayrı değerlendirildi ve şu sorunlar giderildi:
- **Refleks:** zamanlama yeşil ekran *çizildikten sonra* başlar; ortanca
  (median) kullanılır; ilk tur ısınma (puanlanmaz); aşırı yavaş tur sınırı.
- **Odak:** 20 puanlı tur + 2 ısınma, her cevap için tepki süresi, anlık
  doğru/yanlış geri bildirimi, renk körlüğüne daha uygun palet.
- **Hafıza:** zorluğa göre önizleme süresi, çevirme animasyonu, zamanlayıcı
  temizliği, kart oranı sınırı.
- **Farklıyı bul:** uyarlanabilir zorluk (3×3 → 4×4 → 5×5), tur başına süre
  sınırı, birbirine benzeyen ikonlar kaldırıldı.
- **Ortak:** sonuç ekranında önceki en iyiyle kıyas ve eğilim çizgisi, "tıbbi
  test değildir" ibaresi, sıralamanın "her oyundaki en iyi skorun toplamı"
  olarak tanımlanması.

### Aşama 7 — Emülatör testi
Android emülatöründe dört oyun baştan sona oynandı; Sıralama, Profil ve ana
ekran kontrol edildi. Bulunan küçük hatalar (çok uzun Hafıza kartları, eski
metinler) düzeltildi. Ayrıntı için [Test ve doğrulama](#10-test-ve-doğrulama).

### Aşama 8 — Güvenlik denetimi ve düzeltmeler
14 maddelik bir kontrol listesiyle denetim yapıldı; bulgular:
- Release derlemesinde `INTERNET` izni yoktu → ana manifeste eklendi.
- Release debug anahtarıyla imzalanıyordu → `key.properties` tabanlı imzalama
  düzeni kuruldu (anahtarın kendisi depoda yoktur).
- `submit_result` için sıklık sınırı yoktu → dakikada 10 / günde 500 kayıt
  sınırı ve kullanıcı başına kilit eklendi.
- Sahte skor riski → her oyuna "makullük" kontrolleri eklendi (ör. tur başına
  asgari süre, tepki süreleri toplamı oyun süresine sığmalı).
- Liderlik görünümü başkalarının kullanıcı kimliğini açıyordu → kimlik
  kaldırıldı, yerine sunucuda hesaplanan `is_me` bayrağı geldi; profil tablosu
  yalnızca kendi satırını okutur.
- Yardımcı skor fonksiyonlarının API'den çağrılması kapatıldı.
- Kayıtta en az 8 karakterlik şifre kuralı eklendi.

## 6. Mimari

```
Ekranlar (lib/*.dart, lib/games/*)
        │  yalnızca servisleri çağırır
        ▼
AuthService ─────────────┐        ResultService
(oturum, kayıt, giriş)   │        (submit_result RPC, sıralama,
                         ▼         rekorlar, önceki sonuçlar)
                 Supabase istemcisi
                         │  HTTPS, kullanıcı JWT'si
                         ▼
        PostgreSQL: games, profiles, game_results
        RLS + security definer fonksiyonlar + görünümler
```

Önemli tasarım kararları:
- **Servis katmanı:** ekranlar Supabase'i doğrudan çağırmaz; sağlayıcı
  değişirse yalnızca servis dosyaları değişir.
- **Sunucu otoritesi:** skor ve toplam, istemcinin söylediğine değil sunucunun
  hesapladığına dayanır.
- **Veri odaklı oyun listesi:** `game_catalog.dart` hangi oyunun hazır, hangisinin
  "yakında" olduğunu tanımlar; ağ haritası ve ana ekran bundan beslenir.

## 7. Oyunlar ve skor formülleri

Tüm skorlar 0–100 aralığındadır. Aşağıdaki formüller Dart (`score_utils.dart`)
ve SQL (`schema.sql`) tarafında birebir aynıdır.

| Oyun | Ne ölçer | Ana ölçüm | Skor |
|---|---|---|---|
| **Refleks** | Basit tepki süresi | Tur başına tepki süresinin **ortancası**, erken basma sayısı | `100 − eşle(ortanca, 200–500 ms) − erkenBasma × 8`, 0–100'e kırpılır |
| **Odak** (Stroop) | Dikkat ve engelleme | 20 tur: doğruluk, doğru cevapların ortalama süresi | %70 doğruluk + %30 hız (600–2500 ms) |
| **Hafıza** | Görsel eşleştirme belleği | Deneme sayısı, çift sayısı, toplam süre | %80 doğruluk (her fazla deneme −10) + %20 hız |
| **Farklıyı bul** | Görsel arama | 15 tur: doğruluk, ortalama süre, ulaşılan seviye | %60 doğruluk + %20 hız (400–3000 ms) + seviye bonusu (en çok 20) |

Ayrıntılar:
- **Refleks:** her tur rastgele bir bekleme sonrası ekran yeşile döner. Yeşilden
  önce basmak erken basmadır. 100 ms altı basışlar geçersiz sayılır. İlk tur
  ısınmadır, puanlanmaz.
- **Odak:** kelimenin *yazısı* değil *rengi* seçilir. 5 tur uyumlu (kelime ve
  renk aynı), geri kalanı uyumsuzdur; uyumsuz/uyumlu hız farkı bilgi olarak
  gösterilir.
- **Hafıza:** zorluk kart sayısını ve önizleme süresini belirler (kolay 8 kart /
  2 sn, orta 16 kart / 4 sn, zor 24 kart / 7 sn).
- **Farklıyı bul:** ızgara, üst üste 2 doğruda büyür, yanlışta ya da süre
  dolunca küçülür; tur başına 8 sn sınır vardır. İlk 2 tur ısınmadır.
- **Yuvarlama:** tüm bölmeler `round_div(n, d) = (2n + d) / (2d)` ile "yarım
  yukarı" yapılır; kayan nokta kullanılmaz. Böylece Dart ve SQL sonuçları
  farklılaşmaz.

Sıralamadaki **toplam**, her oyun için zorluklar arasındaki en yüksek skorun
toplamıdır.

## 8. Veritabanı ve güvenlik modeli

**Tablolar**

| Tablo | Amaç |
|---|---|
| `games` | Oyun kimlikleri (`reaction_time`, `stroop`, `memory`, `odd_one_out`) |
| `profiles` | Kullanıcı başına görünen ad (1–40 karakter); kayıtta tetikleyiciyle oluşur |
| `game_results` | Her oyun sonucu: skor 0–100, süre, zorluk, ham metrikler (`jsonb`) |

**Görünümler:** `leaderboard` (ad, toplam skor, `is_me`; kullanıcı kimliği
**dönmez**) ve `my_bests` (çağıranın yetkisiyle çalışır: oyun/zorluk başına en
iyi ve ortalama).

**Erişim kuralları (RLS ve yetkiler)**
- Üç tabloda da RLS açık; anonim kullanıcı hiçbir şey okuyamaz/yazamaz.
- `game_results`: yalnızca kendi satırlarını **okuyabilir**; doğrudan
  ekleme/güncelleme/silme yetkisi yoktur.
- `profiles`: yalnızca kendi satırını okuyabilir; yalnızca `display_name`
  sütununu güncelleyebilir. Rol/yetki sütunu yoktur.
- Sonuç yazmanın tek yolu `submit_result`; yalnızca giriş yapmış kullanıcı
  çağırabilir. Skor yardımcı fonksiyonları API'den çağrılamaz.
- `security definer` fonksiyonlarda `search_path` sabittir.

**`submit_result` doğrulamaları:** oyun ve zorluk beyaz listesi, süre ve
metrik boyutu sınırları, her oyuna özgü alan ve aralık kontrolleri (ör. tepki
süreleri 100–60000 ms), makullük kontrolleri (tur başına asgari süre, süreler
toplamı oyun süresini aşamaz) ve sıklık sınırı (dakikada 10, günde 500).

## 9. Gizlilik ve güvenlik kuralları

- **Gizli bilgi depoya girmez.** `env.json`, imzalama anahtarı dosyaları
  (`*.jks`, `*.keystore`) ve `android/key.properties` `.gitignore`'dadır.
  Depoya yalnızca değer içermeyen `env.example.json` konur.
- **Yalnızca publishable (anon) anahtar** uygulamaya girer. `service_role` ya da
  başka bir gizli anahtar **asla** istemciye, depoya ya da belgeye konmaz.
  Anon anahtarın korunması veritabanındaki RLS'e dayanır, anahtarın gizliliğine
  değil.
- **Sunucu otoritesi:** istemci skoru belirleyemez; ham ölçümler sunucuda
  doğrulanır ve skor yeniden hesaplanır.
- **Veri minimizasyonu:** yalnızca e-posta (kimlik doğrulama için), görünen ad
  ve oyun sonuçları tutulur. Sağlık verisi, konum, rehber gibi veriler
  toplanmaz. Başkalarının kullanıcı kimliği ve e-postası sıralamada
  gösterilmez; yalnızca görünen ad ve toplam skor görünür.
- **Veri şişirmeye karşı** sıklık sınırı vardır.
- **Şifreler** uygulamada saklanmaz; Supabase Auth yönetir. İstemci en az 8
  karakter ister; sunucunun asıl şifre politikası panel ayarına bağlıdır.
- **Girdi gösterimi:** kullanıcı adı yalnızca Flutter `Text` ile gösterilir;
  HTML/WebView kullanılmaz.
- **Bu belgede** gerçek proje adresi, anahtar, e-posta ya da kişisel bilgi yoktur;
  örnekler yer tutucudur. Kendi değerlerini yalnızca yerel `env.json` içine yaz.
- **Tıbbi iddia yoktur.** Arayüzde ve profilde skorların tıbbi/bilimsel test
  olmadığı belirtilir.

Güvenlik denetimi sonucu ve kapatılan bulgular için Aşama 8'e bak.

## 10. Test ve doğrulama

Komutlar:

```powershell
flutter analyze
flutter test
```

Veritabanı tarafı için `supabase/test_scores.sql` (altın vektörler) çalıştırılır.

Geliştirme sırasında **fiilen çalıştırılan** doğrulamalar:
- `flutter analyze` temiz; `flutter test` 37 test geçti (skor birimleri, Refleks /
  Odak / Farklıyı bul ekran akışları).
- Geçici bir yerel PostgreSQL kümesinde: şema sıfırdan ve eski şemanın üstüne
  yüklendi (tekrar çalıştırılabilirlik); 28 skor vektörü geçti; `submit_result`
  geçerli girdilerde beklenen skoru döndürdü, geçersiz girdileri (sınır dışı
  süreler, uzunluk uyuşmazlığı, çok kısa oyun süresi) reddetti; sıklık sınırı
  11. çağrıyı reddetti; anonim kullanıcı fonksiyonları çağıramadı; liderlikte
  kullanıcı kimliği dönmedi.
- Android emülatöründe canlı Supabase ile: dört oyun oynandı, sunucu skoru
  ekrandaki skorla eşleşti; Sıralama, Profil ve ana ekran hatasız açıldı.
- Release APK derlendi ve `INTERNET` izninin manifestte olduğu doğrulandı.

## 11. Release derlemesi ve imzalama

`android/key.properties` yoksa release derlemesi **debug anahtarıyla**
imzalanır ve mağazaya yüklenemez (derleme uyarı verir). Gerçek imza için:

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\neuroscore-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Ardından `android/key.properties` oluştur (depoya girmez; şifreleri kimseyle
paylaşma, anahtar dosyasını yedekle, kaybedersen uygulamayı güncelleyemezsin):

```
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=C:/Users/<kullanıcı>/neuroscore-upload.jks
```

Derleme:

```powershell
flutter build apk --release --dart-define-from-file=env.json
```

Uygulama kimliği (`applicationId`): `com.neuroscore.app`. Mağazaya yüklemeden
önce kendi alan adına uygun bir kimlikle değiştirmek istersen
`android/app/build.gradle.kts` ve `MainActivity.kt` paket yolunu birlikte güncelle.

## 12. Bilinen sınırlar

- **Sahte skor tamamen önlenmez.** Sunucu girdileri ve tutarlılığı doğrular ama
  oyunun gerçekten oynandığını bilemez; kuralları bilen biri makul değerler
  uydurabilir. Sıralama gerçekten rekabetçi olacaksa oyun mantığının sunucuya
  taşınması (tur başlangıç/bitiş zamanını sunucunun tutması) gerekir.
- Skor ölçekleri bilimsel olarak kalibre edilmemiştir; amaç kişinin kendi
  gelişimini izlemesidir. Oyunlar arası skor karşılaştırması anlamlı değildir.
- Hafıza zorlukları sıralamada ayrı ağırlıklandırılmaz (en iyi skor alınır).
- Yalnızca Android klasörü mevcuttur.
- Dokuz düğümden dördü oyun; kalanı "yakında" yer tutucusudur.
- Sunucu tarafı Auth ayarları (e-posta doğrulama, oran sınırı, şifre politikası)
  panelde yapılandırılır ve bu depodan doğrulanamaz.

## 13. Yol haritası

- Gerçek imzalama anahtarı.
- Diğer platformlar (`flutter create --platforms=...`).
- Yeni oyun türleri (katalogda yer tutucular hazır).
- Sunucu otoriteli oyun oturumları (sahte skora karşı daha güçlü koruma).
- Android 13 tek renkli (monochrome) simge katmanı.
- Erişilebilirlik gözden geçirmesi (ekran okuyucu etiketleri, kontrast ölçümü).
