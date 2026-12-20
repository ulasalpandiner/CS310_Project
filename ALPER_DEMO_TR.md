# Alper — Home, Search ve ekran durumları

Bu sürüm Ulaş'ın `e7423af569776d680c66b1548bbc842c742f503b` Firebase çalışmasının üzerine hazırlanmıştır. Home ve Search aynı `MarketState` Provider'ını dinler. Yeni bir Firestore snapshot'ı geldiğinde iki ekran da güncellenir. İlan kimlikleri Ulaş'ın sürümündeki gibi `String` olarak kalır.

## Çalıştırma

Proje kökü `pubspec.yaml` dosyasının olduğu `CampusMarket` klasörüdür. Flutter 3.47.9 / Dart 3.13.7 kullanılmıştır.

Ulaş'ın README'deki yerel Firebase emülatörlerini başlat:

```sh
firebase emulators:start --project demo-campusmarket-step3 --only auth,firestore,storage --export-on-exit=./firebase-export
```

İkinci terminalde:

```sh
flutter pub get
flutter run --dart-define=TEXT_ONLY_DEMO=true --dart-define=DEMO_STATES=true
```

Ortak Firebase ayarları zaten sende varsa, kendi yerel ayar dosyanı kullan:

```sh
flutter run --dart-define-from-file=firebase-local.json --dart-define=DEMO_STATES=true
```

Firebase giriş/doğrulama kurulumunu Ulaş'ın README'sindeki şekilde tamamla. Paket Firebase hesap bilgisi içermez. Ortak proje kurallarını bu paketle tek başına yayımlama; mesajlaşma kuralları ekip sürümünde birleştirilmelidir.

## 1. İlan eklenince Home'un güncellenmesi

1. Doğrulanmış hesapla giriş yap.
2. Home'da `All items` seç.
3. `+ Sell` üzerinden örnek bir ilan yayımla.
4. Home'a döndüğünde ilan, Firestore güncellemesi geldiğinde görünür. Manuel ekran yenilemesi gerekmez. Yayımlamadan sonra Home tüm kategorileri gösterir; böylece yeni ilan farklı kategoride olsa da görünür.

## 2. Düzenleme ve Search

1. Home'dan `Search listings & filters` aç.
2. İlan başlığını Keyword alanında ara.
3. İlan detayından kendi ilanını düzenle; fiyatını veya başlığını değiştir, kaydet ve geri dön.
4. Search sonucu güncel bilgiyi gösterir. Yeni başlık mevcut aramaya uymuyorsa sonuçtan çıkar. Fiyat aralığı dışına çıkan ilan da sonuçtan çıkar.
5. Home'a dön: aynı değişikliği orada da gör. `Sold` olan ilan aktif Home/Search listesinden çıkar; My listings altında kalır.

Arama metni ve fiyat aralığı Search açıkken gelen veri güncellemelerinde, loading ve hata/Retry sırasında korunur. Search'ten çıkıp tekrar açıldığında anahtar kelime/fiyat alanları sıfırlanır; kategori tercihi korunur.

## 3. Loading, empty, error ve retry

Home ve Search'ün sağ üstündeki deney tüpü menüsü yalnızca debug çalıştırmada `DEMO_STATES=true` verilince görünür.

- `Show loading`: yükleme göstergesini gösterir. Ardından menüden `Return to live data` seç.
- `Show empty`: mevcut filtreler için boş ekranı gösterir.
- `Show error, then retry`: hata mesajı ve `Retry` düğmesini gösterir.
- `Retry`: prova durumunu kaldırır ve gerçek Firestore dinleyicisini yeniden başlatır. Önce loading, sunucu yanıtından sonra güncel sonuç görünür. Firebase erişilemiyorsa gerçek hata gösterilir; başarılı olmuş gibi yapılmaz.
- `Return to live data`: en son gerçek veriye döner.

Prova menüsü Firestore verisini silmez veya değiştirmez. Demo durumu uygulama yeniden açılınca sıfırlanır. Gerçek boş sonuç için de alakasız bir kelime ara veya ilan olmayan bir kategori seç.

## 4. Kategorinin uygulama yeniden açılınca gelmesi

1. Home'da `Textbooks` seç. Search'ü açıp `Filters (1)` ve kategori etiketini göster.
2. Uygulamayı tamamen kapatıp yeniden aç; hot reload kullanma. Uygulama verisini silme veya uygulamayı kaldırma.
3. Aynı hesapla Home açıldığında `Textbooks` seçimi geri gelir.
4. Search → Filters üzerinden başka bir kategori seçip `Apply filters` yap. Home'a geri dönünce bu kategori de seçili olur.
5. İstenirse diğer hesapla giriş yap: o hesabın kendi tercihi veya `All items` görünür. İlk hesaba dönünce onun seçimi geri gelir.

Kayıt Shared Preferences ile cihazda ve Firebase UID başına tutulur. Aynı hesabın farklı cihazlarına otomatik senkronize edilmez. Cihazdan okuma/yazma hatası olursa ekran bir açıklama ve yeniden deneme düğmesi gösterir; ilanları engellemez.

## Kısa anlatım

“Ulaş'ın Firestore stream'i MarketState'i güncelliyor. Home ve Search context.watch ile aynı Provider'ı dinliyor. O yüzden ilan eklenince, düzenlenince veya satılınca ekranlar kendiliğinden güncelleniyor. Kategori de aynı state içinde ve Shared Preferences ile kullanıcıya göre kaydediliyor. Uygulamayı açınca önce kayıtlı kategori okunuyor. Loading, empty, error ve retry durumlarını iki ekranda da gösterebiliyorum.”

## Ekipte birleştirme

Yama kod, test ve bu prova rehberini içerir; genel README belgesinin güncel kopyası `CampusMarket/README.md` içindedir ve yamaya dahil değildir.

Tam proje kopyası ayrı bir kontrol sürümüdür; diğer arkadaşının yeni değişikliklerinin üzerine topluca kopyalama. Ulaş'ın commit'ini içeren temiz bir dalda `Alper_Step3.patch` dosyasını uygula:

```sh
git apply --check /tam/yol/Alper_Step3.patch
git apply /tam/yol/Alper_Step3.patch
flutter pub get
flutter analyze
flutter test
```

Kontrol çatışma verirse zorla uygulama: Home, Search, main ve MarketState değişikliklerini ekip dalıyla birleştir. Firebase servisleri ve güvenlik kuralları bu katkıda değiştirilmedi. Mesajlaşmanın Firestore entegrasyonu bu paketin kapsamı dışındadır.

## Bu pakette yapılan kontroller — 20 Aralık 2026

- Flutter 3.47.9 / Dart 3.13.7 ile `flutter analyze --no-pub`: sorun yok.
- `flutter test --no-pub`: 34 test geçti. Ulaş'ın mevcut testleri ve Alper'in eklediği state/ekran testleri birlikte çalıştırıldı.
- `DEMO_STATES=true` ile state ve Home/Search testleri: 11 test geçti.
- Testler, Firestore yerine kontrollü test stream'leriyle ekran tepkilerini denetler. Gerçek Firebase sunucusuna bağlantı veya APK çalıştırması yapıldığı anlamına gelmez.
- Android SDK/emülatörü bu ortamda bulunmadığından cihazdaki Shared Preferences entegrasyon testi, uygulamayı tamamen kapatıp açma provası ve gerçek Firebase entegrasyon testi burada çalıştırılmadı. Yukarıdaki prova adımları aynı Firebase kurulumunda cihazda tamamlanmalıdır.
- Ulaş'ın kimlik doğrulama, Firebase servisleri, ilan formu/yönetimi, mesajlaşma ve güvenlik kuralları kaynakları aynen korundu. Ortak state'e kategori/ekran davranışı eklendi; başlangıç ve paket ayarları bunun için uyarlandı.
