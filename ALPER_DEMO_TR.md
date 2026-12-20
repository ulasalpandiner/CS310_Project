# Home ve Search provası

[README](README.md) içindeki Android kurulumunu kullan. Varsayılan yerel
Firebase demosunda fotoğraf gerekir. Ortak Spark projesinde ilanlar
fotoğrafsızdır. SUCourse PDF’indeki TA hesabı yalnızca ortak Firebase
ayarlarıyla çalışır. `firebase-local.json` depo klasörünün bir üstündeyse
proje kökünde `flutter run --dart-define-from-file=../firebase-local.json`
komutunu kullan.

## İlanın iki ekranda güncellenmesi

1. Doğrulanmış hesapla giriş yap. **+ Sell** üzerinden **Textbooks**
   kategorisinde 125 TL’lik bir ilan yayımla. Home, **All items** seçimine
   döner. İlan Firestore’dan gelince yenileme yapmadan görünür.
2. **Search listings & filters** ekranında ilanın başlığını ara. **Filters**
   altında üst fiyatı 150 TL yap ve **Apply filters** seç.
3. İlanı açıp **Edit** ile fiyatı 175 TL’ye çıkar. Search’e döndüğünde ilan
   artık sonuçlarda yer almaz. **Clear filters** ile fiyat sınırını kaldır.
   Güncel bedeli Search’te ve Home’da göster.
4. **My listings** üzerinden ilanı satıldı olarak işaretle. İlan Home ve
   Search’ten çıkar, **My listings** altında kalır.

## Kategori ve fiyatların kontrolü

1. Home’da **Textbooks** seç. Search’te aynı kategoriyi göster. **Filters**
   panelinde fiyatı değiştir ve uygulamadan paneli kapat. Yeniden açtığında
   son uygulanmış değerler görünür.
2. Search’te başka bir kategori seçip uygula. Home’a dön. Seçim iki ekranda
   da aynıdır. Uygulama verisini silmeden uygulamayı tamamen kapatıp yeniden
   aç. Aynı hesapta son seçilen kategoriyi göster.
3. Başka hesapla giriş yap. Her hesap kendi kayıtlı kategorisini veya ilk
   kullanımda **All items** seçimini görür. Anahtar kelime ve fiyat aralığı
   yalnızca Search açıkken korunur.

## Yüklenme, boş sonuç ve hata

Gerçek bir boş sonuç için hiçbir ilana uymayan bir kelime ara. Teslim
görüntüsünde bu canlı sonucu kullan. İlanlar yüklenirken gösterge çıkar.
İlk sunucu yanıtı 10 saniyeyi aşarsa **Retry** ile yeniden dene. Arama
metni ve uygulanmış filtreler korunur. Kategori tercihi okunamazsa veya
kaydedilemezse **Retry category preference** ile ayrı olarak dene.

Prova menüsü yalnızca debug sürümünde `DEMO_STATES=true` ile açılır.
Yerel Firebase emülatörleri çalışırken şu komutu kullan.

```sh
flutter run --dart-define=DEMO_STATES=true
```

Home veya Search’te deney tüpü simgesinden **Show loading**, **Show empty**
veya **Show error, then retry** seç. **Return to live data** son gerçek
veriyi gösterir. **Retry** Firestore dinleyicisini yeniden başlatır.
Önizlemeler kayıtları değiştirmez.

## Kodda gösterilecek akış

`MarketService.watchListings` Firestore belgelerini `Listing.fromMap` ile
modele dönüştürür. `MarketState` liste değiştiğinde `notifyListeners()`
çağırır. Home ve Search, `context.watch<MarketState>()` ile aynı veriyi
izler. `MarketState.search` satılmış ilanları dışarıda bırakıp filtreleri
uygular. `DeviceCategoryPreferences` seçilen kategoriyi Shared Preferences
ile cihazda Firebase UID başına saklar.
