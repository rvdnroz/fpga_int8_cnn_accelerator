# INT8 CNN hızlandırıcısı için yapılacaklar

**IP0 tamamlandı. IP1 için kullanıcı onayı bekleniyor.** [Proje planına](PROJECT_PLAN.md) göre V1 ve V2 zorunlu.

Her paket sonunda değişen dosyaları, komutları, test sonuçlarını, kararları ve açık sorunları `docs/development_log.md` içinde kaydet. Kabul koşullarını kontrol et ve küçük bir commit öner. Testler geçmeden sonraki donanım entegrasyonuna geçme.

## V1 · Tang Nano 9K üzerinde tek MAC

### IP0 · Proje ve ortam kurulumu

- [x] Ana planı kök dizine `PROJECT_PLAN.md` olarak yerleştir.
- [x] Yerel Git deposunu başlat.
- [x] Planın 9. bölümündeki klasörleri, README ve .gitignore dosyalarını oluştur. README’ye MNIST kaynağını ve lisans bilgisini ekle.
- [x] Python 3.11 veya 3.12 ile `.venv` sanal ortamını oluştur. NumPy, PyTorch, torchvision, pytest ve pyserial kurulumlarını içe aktarma testiyle doğrula. Sürümleri requirements.txt içinde sabitle.
- [x] Python, Gowin ve simülatör sürümlerini kaydet. XSim veya Icarus Verilog ile basit bir RTL simülasyonu çalıştır.
- [x] TinyCNN ve Tang Nano 9K yapılandırmalarını oluştur. Katman boyutlarını, 2.324 ağırlığı, 22 bias değerini ve 61.184 MAC işlemini otomatik testle doğrula.
- [x] Sayısal kuralları ve UART taslağını `docs/numeric_contract.md` ile `docs/uart_protocol.md` dosyalarına aktar.
- [x] IP0 sonuçlarını gözden geçir, teslimatları commit et ve IP1 için kullanıcı onayını bekle.

### IP1 · FP32 TinyCNN

- [ ] MNIST eğitim verisinden sabit tohumla doğrulama kümesi ayır. Resmî test kümesini model seçiminden ayrı tut.
- [ ] TinyCNN’i eğit. Eğitim ayarlarını, rastgelelik tohumunu ve model ağırlıklarını kaydet.
- [ ] Doğrulama ve test doğruluğunu raporla. Test hedefi en az %95. Sapma varsa nedenini açıkla.

### IP2 · INT8 nicemleme ve Python referansı

- [ ] Eğitim sonrası nicemlemeyi (PTQ) uygula. Kalibrasyonda yalnızca eğitim veya doğrulama verisini kullan.
- [ ] Tamsayı referansını yaz. Sıfır tensörü, taşma, yarım değerlerde sıfırdan uzağa yuvarlama, kaydırma ve doyum sınırlarını elle hesaplanmış örneklerle test et.
- [ ] Ağırlıkları, bias değerlerini, ölçekleri ve M/S parametrelerini dışa aktar. Manifesti, sağlama toplamlarını, veri sırasını ve geri okumayı doğrula.
- [ ] INT8 test doğruluğunu FP32 ile karşılaştır. Kayıp 2 yüzde puanını aşarsa nedenini incele ve gerekirse kalibrasyonu veya eğitimi iyileştir.
- [ ] Mümkünse sınıf dengeli en az 100 sabit görüntü için ara tensörleri, 10 logit değerini ve sınıfı referans olarak kaydet.

### IP3 · MAC ve yeniden nicemleme

- [ ] Verilog-2001 ile işaretli INT8 çarpma, INT32 biriktirme ve INT64 ara çarpımlı yeniden nicemleme modüllerini yaz.
- [ ] −128 dahil uç değerleri, bias’ın bir kez eklenmesini, sıfırlamayı, beklemeyi, yuvarlamayı ve doyumu test et.

### IP4 · Evrişim

- [ ] Tek MAC ile 3×3 çekirdeği ters çevirmeden evrişim ve adres üretimini gerçekleştir.
- [ ] Tek ve çok kanallı girişlerde CHW/OIHW adreslerini, sınırları ve katman çıktılarını Python ile karşılaştır.

### IP5 · ReLU, havuzlama ve bellek

- [ ] ReLU ve 2×2 maksimum havuzlamayı uygula. 11×11 girdinin 5×5 çıktıya indiğini doğrula.
- [ ] İki aktivasyon bankasını ve ağırlık ROM’unu kur. Senkron okuma gecikmesini, banka geçişlerini ve BSRAM eşlemesini kontrol et.

### IP6 · Tam bağlantılı katman ve sınıf seçimi

- [ ] MAC birimini Dense katmanında yeniden kullan. CHW sırasını ve 10 INT32 logit değerini doğrula.
- [ ] Argmax eşitliğinde en küçük sınıf indeksinin seçildiğini test et.

### IP7 · Çekirdek entegrasyonu

- [ ] Katmanları kontrol FSM’i ile birleştir. Başlatma, meşgul, tamamlanma, hata, reset ve valid/ready davranışını test et.
- [ ] En az 100 sabit görüntüde RTL ara tensörlerini, logitleri ve sınıfları Python ile bit düzeyinde karşılaştır. Kabul için sıfır fark gerekli. Çevrim sayılarını kaydet.

### IP8 · Gowin ve UART

- [ ] UART protokolünü kesinleştir. 115200 baud, 8N1 için alıcı, verici, paket ayrıştırıcı ve Python istemcisini hazırla.
- [ ] PING/PONG, CRC, yanlış uzunluk, eksik paket, meşgul durum, zaman aşımı ve tekrar denemeyi test et.
- [ ] Kart üst modülünü, CST/SDC kısıtlarını ve ROM başlangıç verilerini doğrula. Gowin sentezi ve yerleştirme-yönlendirmeyi tamamla.
- [ ] DSP ve BSRAM kullanımını kontrol et. Başlangıç hedefi 27 MHz. Seçilen saatte setup ve hold ihlali kalmadığını doğrula.

### IP9 · Fiziksel V1 doğrulaması

- [ ] Tang Nano 9K üzerinde UART bağlantısını ve model sağlama toplamını doğrula.
- [ ] En az 100 görüntüde 10 logit değerinin ve sınıfın Python INT8 ile %100 eşleştiğini doğrula. UART hatalarını ayrı say.
- [ ] LUT, FF, BSRAM, DSP, tahmini Fmax, saat, çevrim, çekirdek gecikmesi, ardışık çıkarım hızı ve UART gidiş-dönüş süresini kaydet. Simülasyon ve kart sonuçlarını ayrı raporla.
- [ ] V1’i yeniden üretme komutlarını doğrula ve çalışan tek MAC sürümünü etiketle.

## V2 · Tang Nano 9K üzerinde optimizasyon

### IP10 · Paralel MAC deneyleri

- [ ] V1 darboğazlarını ölç. Parametrik MAC dizisi, ortak aktivasyon dağıtımı ve ağırlık belleği düzenini tasarla.
- [ ] 4 ve 8 MAC yapılandırmalarını dene. 16 MAC’i yalnızca kaynak ve zamanlama elverirse değerlendir.
- [ ] Her değişiklikte aynı model ve referans görüntülerle bit düzeyinde doğrulamayı tekrarla.
- [ ] En az iki yapılandırmada gerçek kaynak kullanımını, gecikmeyi, işlem hızını ve MAC kullanım oranını karşılaştırmayı hedefle. Başarısız denemeleri belgele ve çalışan V1’i koru.

### IP11 · Dokümantasyon ve sürüm teslimi

- [ ] Mimari, doğrulama, eğitim, dışa aktarma, simülasyon ve kartta çalıştırma adımlarını güncelle. Komutları yeniden çalıştırarak doğrula.
- [ ] V1 ve V2 ölçümlerini karşılaştırmalı raporla. Proje takip tablosunu güncelle, V1 etiketini kontrol et ve V2’yi etiketle.

## İsteğe bağlı ve gelecek çalışmalar

- [ ] **IP12 / V3** — Tang Primer 25K edinilirse pinleri, PLL’i, bellekleri ve zamanlamayı yeniden doğrula. Sentez, yerleştirme-yönlendirme ve fiziksel testleri tekrarla.
- [ ] **V4** — Su altı görüntü iyileştirme entegrasyonu için model, veri kümesi ve arayüz gereksinimlerini ayrı planla.
