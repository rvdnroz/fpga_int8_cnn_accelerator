# Geliştirme günlüğü

## 2026-12-16 · IP0

Mevcut Git deposuna planın 9. bölümündeki dizinler, README, .gitignore,
configs altındaki iki JSON ve docs altındaki teknik belgeler eklendi.
TinyCNN testi yalnızca boyutları ve işlem sayılarını denetler.

- Python 3.12.4 ile `python -m venv .venv` çalıştırıldı.
  Kesilen kurulum aynı ortamda `python -m pip install numpy torch torchvision pytest pyserial`
  ile tamamlandı. PyTorch 2.15.0 ve diğer sürümler `python -m pip freeze`
  ile requirements.txt içinde sabitlendi.
- `python -m pip check` sonucu `No broken requirements found.`
- İlk pytest çalışmasında geçici önbellek dizini erişim hatası verdi.
  Önbellek dizini oluşturuldu ve pytest.ini ile arama tests altında sınırlandı.
  `python -m pytest -q` ile beş içe aktarma testi ve TinyCNN testi geçti.
  2.324 ağırlık, 22 bias ve 61.184 MAC doğrulandı.
- `scripts/smoke.ps1` ile testbench/smoke.v çalıştırıldı.
  XSim 2025.1 build 6140274, 40 ns sonunda SMOKE_PASS verdi.
- Gowin V1.9.11.03 Education x64 sürümü kurulum dizininden okundu.
  Sentez ve fiziksel kart doğrulaması yapılmadı. IP1 onay bekliyor.

## 2026-12-16 · IP1

- python/models/tinycnn.py ve python/train_fp32.py eklendi. README,
  .gitignore ve takip belgeleri güncellendi. Seçilen küçük FP32 ağırlıkları
  için Git istisnası eklendi.
- .venv içinde `python -m python.train_fp32` çalıştırıldı. CPU, tohum 42,
  Adam, öğrenme oranı 0,003, çapraz entropi, grup boyutu 256 ve 8 tur
  kullanıldı. 55.000 örnekle eğitim yapıldı. Piksel değerleri 255'e bölündü.
- Doğrulamada en iyi tur 8 (4.886/5.000). model_artifacts/tinycnn_v1_fp32.pt
  yeniden yüklenerek resmî testte 9.792/10.000 (%97,92) ölçüldü.
  %95 hedefi aşıldı. Tur geçmişi ve SHA-256 değeri
  results/accuracy/tinycnn_v1_fp32.json içinde kayıtlıdır.
- `python -m pytest -q` sonucu 8 passed. tests/python/test_fp32.py
  veri ayrımını, seçim ölçütünü, dosya bütünlüğünü ve çıkışı sınar.
  IP1 için açık sorun yok. INT8 doğruluğu henüz ölçülmedi.

## 2026-12-16 · IP2

- python/ptq.py, python/export/int8.py ve python/reference/int8.py eklendi.
  README, takip belgeleri ve sağlama toplamlarını koruyan .gitattributes güncellendi.
- .venv içinde `python -m python.ptq` ile yalnızca 5.000 doğrulama görüntüsünde
  simetrik katman bazlı kalibrasyon yapıldı. ReLU sonrası maksimum değer
  havuzlamadan sonra ölçüldü. M için INT32 sınırına uyan en büyük S seçildi.
- model_artifacts/int8 altında 2.412 bayt parametre, manifest ve altı .mem
  dosyası geri okundu. results/accuracy/tinycnn_v1_int8.json içinde resmî test
  sonucu 9.793/10.000 (%97,93). FP32 farkı +0,01 yüzde puanı.
- İkinci çalışmada sonuç ve tests/vectors/mnist100.npz SHA-256 değeri aynı.
  tests/python/test_int8.py dahil `python -m pytest -q` sonucu 11 passed.
  100 örnekte bağımsız PyTorch hesabıyla ara değerler ve logitler eşleşti.
  IP2 hedefi sağlandı. RTL ve kart karşılaştırmaları henüz yapılmadı.
- Önerilen commit metni: IP2 INT8 referansını, model dosyalarını ve test vektörlerini ekle.

## 2026-12-16 · IP3

- rtl/core/mac_unit.v ve requantize.v için arayüzler docs/numeric_contract.md
  içinde tanımlandı. Bias başlangıçta yüklenir. Yeniden nicemleme birleşimseldir.
- python/ip3_vectors.py ve testbench/ip3_tb.v ile XSim 2025.1 üzerinde
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip3.ps1`
  çalıştırıldı. Çıktı `MAC=67551 RQ=9528 mismatches=0` ve `IP3_PASS`.
- Tüm INT8 çiftleri, reset, clear, bekleme, bias, 0–62 kaydırma, yuvarlama,
  doyum ve ReLU sınandı. İlk MNIST vektöründen 10 dense toplamı ve iki
  evrişim katmanının ara toplamları ilgili birimlere ayrı ayrı uygulandı.
- Tam ağ, Gowin sentezi ve 27 MHz zamanlama uygunluğu henüz doğrulanmadı.
  Özellikle birleşimsel INT64 yolunun gecikmesi sentezde kontrol edilmeli.
- Önerilen commit mesajı `IP3 MAC ve yeniden nicemleme birimlerini XSim ile doğrula`.

## 2026-12-17 · IP4

- `rtl/core/conv_engine.v` iki katman için tek mac_unit kullanır. Boştayken
  start ile layer2 örneklenir (0 Conv1, 1 Conv2). Bias ve operand adresleri
  katmana göredir. Okuma gecikmesi bir çevrimdir. İlk operand isteğinde bias
  yüklenir. INT32 sonuç CHW sırasında valid/ready ile aktarılır.
  Son aktarımın ardından done bir çevrim sürer.
- `python/ip4_vectors.py` ilk sabit MNIST örneğinden bellekleri ve NumPy
  pencerelerinden adresleri üretir. `testbench/ip4_tb.v` katmanları ayrı
  sınar. Conv2 girişini Python pool1 çıktısı sağlar.
- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip4.ps1`
  XSim 2025.1 üzerinde IP4_PASS verdi. Conv1 için 24.336 adres çifti ve
  2.704 sonuç, Conv2 için 34.848 adres çifti ve 968 sonuç birebir eşleşti.
  Çıkış beklemeleri dahil sırasıyla 37.851 ve 38.397 çevrim ölçüldü.
  Reset, meşgulken start ve çıkış bekletme testleri geçti.
- TODO.md ve PROJECT_PLAN.md güncellendi. IP5 kapsamında gerçek bellek
  bağlantıları ve BSRAM eşlemesi doğrulanacak. Adres hesabının kaynak
  kullanımı ve zamanlaması henüz ölçülmedi.
- Önerilen commit mesajı `IP4 Tek MAC ile iki evrişim katmanını doğrula`.

## 2026-12-17 · IP5

- `rtl/core/maxpool_engine.v` CHW sırasında 2×2 pencereleri okur. ReLU için
  mevcut requantize.relu_q kullanıldı. Her pencere dört okuma, son yanıtı
  işleme ve valid/ready aktarımı gerektirir.
- `rtl/memory/activation_mem.v` içinde src=0 A bankasını okur ve B’ye yazar.
  src=1 yönü tersine çevirir. Okuma yanıtı bir çevrim gecikmelidir.
  `rtl/memory/weight_rom.v` için Conv1/Conv2/FC ağırlık başlangıçları
  0/36/324, bias başlangıçları 0/4/12. `python/ip5_vectors.py` doğrulanmış
  model dosyalarından birleşik ROM dosyalarını build/ip5 altında üretir.
- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip5.ps1 -Synthesis`
  XSim 2025.1 üzerinde IP5_PASS verdi. `testbench/ip5_tb.v` ilk sabit MNIST
  örneğinin Python INT32 toplamlarıyla 3.672 ReLU ve 676 + 200 havuzlama
  sonucunu doğruladı. 11×11 → 5×5 için son satır ve sütun atlandı.
  Tüm 3.504 pencere okuması, banka geçişleri, bekletme, geri okuma,
  2.324 ağırlık ve 22 bias eşleşti.
- `scripts/ip5_syn.tcl` ve `testbench/ip5_mem_top.v` ile GW1NR-9C üzerinde
  yalnız bellekler sentezlendi. Gowin 1.9.11.03 Education raporunda RAM
  4, ROM 3 BSRAM kullandı. Kullanıcı önbelleğindeki sh.log açılamadı.
  Proje günlüğü ve kaynak raporu oluşturuldu. Kartta ROM başlangıcı,
  tam tasarım kaynakları ve zamanlama henüz doğrulanmadı.
- TODO.md ve PROJECT_PLAN.md güncellendi. Önerilen commit mesajı
  `IP5 ReLU ve havuzlamayı doğrula, aktivasyon bankalarını ve ROM’u ekle`.

## 2026-12-17 · IP6

- `rtl/core/conv_engine.v` başlatma anında dense seçimini kaydeder.
  `rtl/core/dense_engine.v` CHW sırasındaki 200 girdi ve sınıf başına
  ardışık ağırlıklar için adres üretir. Evrişim ve Dense aynı FSM ve tek
  mac_unit kullanır. Katmana göre ağırlık adresi 11, bias adresi 4 bit
  oldu. Dense için ROM tabanları 324 ve 12 olarak eklenecek.
- `rtl/core/argmax.v` kabul edilen 0–9 indeksli işaretli INT32 sonuçlarda
  ilk skorla başlar ve yalnız daha büyük skorda indeksi değiştirir.
  Son kabulü izleyen çevrimde done ile sınıf geçerlidir.
- `python/ip6_vectors.py` ROM üretimini `python/ip5_vectors.py` ile paylaşır.
  `testbench/ip6_tb.v` 100 kayıtlı Python Pool2 tensörünü aktivasyon
  belleğine yazar. XSim 2025.1 üzerinde 200.000 adres çifti, 1.000 logit
  ve 100 tahmin eşleşti. Çıkış beklemeleri ve dört ek Argmax testi
  (INT32 alt ve üst sınırları, negatif eşitlik, son sınıf) geçti.
- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip6.ps1`
  IP6_PASS verdi. Aynı komutla scripts/ip4.ps1 ve scripts/ip5.ps1 de geçti.
  Yeni arayüz için testbench/ip4_tb.v ve scripts/ip4.ps1 güncellendi.
- TODO.md ve PROJECT_PLAN.md güncellendi. Uçtan uca RTL doğrulaması IP7'de.
  Önerilen commit mesajı `IP6 Tek MAC ile Dense ve Argmax işlemlerini doğrula`.

## 2026-12-17 · IP7

- `rtl/control/inference_ctrl.v` tek MAC, iki aktivasyon bankası ve ROM ile
  Conv1 → Pool1 → Conv2 → Pool2 → Dense → Argmax sırasını yönetir.
  Her evrişim sonucuna yeniden nicemleme ve ReLU uygulanır.
- `python/ip7_vectors.py` modelden weights.mem, biases.mem ve quant_params.vh
  dosyalarını build/ip7 içinde üretir. Derleme sırasında bu dizin kullanılır.
  Python INT8 referansı yeniden hesaplandı ve kayıtlı tensörlerle karşılaştırıldı.
- `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip7.ps1`
  XSim 2025.1 üzerinde IP7_PASS verdi. `testbench/ip7_tb.v` 100 sabit
  görüntüde 367.200 INT32 toplam, 367.200 ReLU değeri, 87.600 havuzlama
  değeri, 1.000 logit ve 100 sınıfı sıfır farkla doğruladı. Giriş boşlukları,
  eksik veriyle ve meşgulken start, işlem ortasında reset, done darbesi ve
  sonucu üç çevrim bekletme sınandı.
- Başlatma kabulünden done darbesine 77.496 çevrim. Conv1 32.448, Pool1
  4.056, Conv2 37.752, Pool2 1.200, Dense 2.030 ve denetim 10 çevrim.
  61.184 MAC ile kullanım %78,95. 27 MHz sağlanırsa çekirdek süresi yaklaşık
  2,87 ms olur. UART, kart zamanlaması ve fiziksel hız IP8–IP9 kapsamında.
- TODO.md, PROJECT_PLAN.md ve docs/numeric_contract.md güncellendi.
  Önerilen commit mesajı `IP7 Tek MAC çekirdeğini birleştir ve 100 görüntüyle doğrula`.

## 2026-12-17 · IP8

- rtl/interfaces/uart.v ve boards/tang_nano_9k/tang_top.v ile V1 seri
  bağlantısı eklendi. tang.cst ve tang.sdc 27 MHz saat (52), RX (18),
  TX (17), aktif düşük reset (3) kullanır. [Pin kaynağı](https://learn.lushaylabs.com/tang-nano-9k-debugging/).
  Gowin CT1136 sonrası reset bankası LVCMOS18 olarak düzeltildi.
- python/ip8_vectors.py, testbench/ip8_tb.v ve scripts/ip8.tcl için
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip8.ps1 -Build`
  çalıştırıldı. XSim IP8_PASS verdi. PING/PONG, yanlış uzunluk, yarım
  paket zaman aşımı, bozuk RUN CRC, geçerli RUN sırasında ikinci PING
  ve yeniden PING sınandı. Bir çıkarım başladı. ROM dosyaları manifest
  doğrulamasından geçti. Seri RESULT referans sınıf, 10 logit ve 77.496
  çevrimle eşleşti. PONG model kimliği 7695ea6f.
- python/hardware/uart.py için `.\.venv\Scripts\python.exe -m pytest tests/python/test_uart.py -q`
  üç testi geçti. Protokol docs/uart_protocol.md içinde tanımlandı.
- Gowin Education 1.9.11.03 ile GW1NR-9C P&R tamamlandı. 1.599 LUT,
  143 ALU, 1.067 FF (3 I/O), 7/26 BSRAM, 5,5/10 DSP. 27 MHz için
  setup +13,698 ns, hold +0,708 ns, ihlal 0. Tahmini Fmax 42,846 MHz.
  Asenkron UART ve reset girişleri senkronize edilir. Rapor iç saat
  yolları içindir. build/ip8/impl/pnr/project.fs SHA-256 değeri
  39B4A57CEB62CC930508737C01299ABB392F19175F345AACCD0E53E585DD55DC.
- Gowin genel cache/sh.log dosyasını açamadı. Proje raporları oluştu.
  Altı EX3791 uyarısı evrişim, havuzlama ve Dense adres/sayaç
  ifadelerinin üst bitleriyle ilgili. Geçerli adresler hedef genişliklere
  sığıyor. Kartta ROM ve seri bağlantı doğrulaması IP9 kapsamında.
- TODO.md ve PROJECT_PLAN.md güncellendi. Önerilen commit mesajı
  `IP8 UART protokolünü ve Tang Nano 9K uygulamasını doğrula`.

## 2026-12-17 · IP9 — V1 tek MAC

### Yeniden üretim

Proje kökünde IP7 ve IP8 için yukarıda kaydedilen komutlar simülasyon ve
bitstream üretimini kapsar. Bağlı tek JTAG hedefi GW1NR-9C (1100481B),
UART portu COM8. Aşağıdaki komutlar bu kartta çalıştırıldı.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip9.ps1 -Port COM8 -Program
.\.venv\Scripts\python.exe -m pytest tests/python/test_uart.py -q
```

Programmer CLI mutlak dosya yolu ister. İlk göreli yol denemesi ve
programlama öncesi PING başarısız oldu. Standart SRAM doğrulaması
(4) 2,5 ve 1,1 MHz'de Verify Failed verdi. JTAG 1149 SRAM Program,Verify
(17) 2,5 MHz ile hatasız tamamlandı. Flash değiştirilmedi. Güç kesilirse
yeniden yükleyin. Programlanmış kartta -Program olmadan test tekrarlanır.
Betik sonuçları build/ip9.json içine yazar.

### Karşılaştırma

- XSim IP7 100 görüntüde 822.000 ara değeri, 1.000 logiti ve 100 sınıfı
  doğruladı. IP8 P&R 1.599 LUT, 1.067 FF, 7 BSRAM, 5,5 DSP ve tahmini
  42,846 MHz Fmax verdi. Kartta nominal saat 27 MHz.
- Fiziksel kartta PONG 7695ea6f yerel manifest özetiyle eşleşti.
  Bu derleme kimliğidir. ROM'un bağımsız çalışma zamanı özeti yoktur.
  results/hardware/v1.json ilk tam ölçümü ve görüntü bazlı sonuçları tutar.
  100/100 sınıf ve 1.000/1.000 INT32 logit Python INT8 ile aynı.
  Tekrar kapalı, UART ve CRC hatası sıfır. Her sonuç 77.496 çevrim,
  nominal saatte 2,870 ms. PING hariç 100 ardışık istek 7,877 s,
  ortalama UART gidiş dönüş 78,751 ms, uçtan uca 12,695 görüntü/s.
  Yeniden yükleme sonrası ikinci test de sıfır farkla geçti (12,744 görüntü/s).
- python/hardware/verify_v1.py ve scripts/ip9.ps1 eklendi.
  python/hardware/uart.py CRC hatalarını sayar. Üç istemci testi geçti.
  TODO.md ve PROJECT_PLAN.md güncellendi. Yerel sürüm etiketi v1-single-mac.

## 2026-12-17 · IP10

- rtl/core/parallel_engine.v, rtl/control/inference_ctrl.v, python/ip7_vectors.py,
  python/ip10_vectors.py ve testbench/ip7_tb.v ile ortak aktivasyon ve paralel
  ROM okuma eklendi. scripts/ip10.ps1 ile 4 ve 8 MAC için XSim ve P&R,
  scripts/ip9.ps1 ve python/hardware/verify_v1.py ile SRAM ve COM8 testleri geçti.
- [Ölçümler, komutlar ve zamanlama denemesi](ip10.md). results/hardware/v2_mac4.json
  ve v2_mac8.json içindeki tüm logitler ayrıca V1 kaydıyla karşılaştırıldı.
  IP7 tek MAC regresyonu ve `.\.venv\Scripts\python.exe -m pytest tests/python -q`
  geçti (14 test). Gowin adres sayaçlarında genişlik uyarıları verdi.
  Geçerli adresler ayrılan bitlere sığıyor. Genel cache/sh.log erişim uyarısı
  sürüyor. P&R raporları ve bitstream dosyaları oluşturuldu.
- PROJECT_PLAN.md ve TODO.md güncellendi. Önerilen commit mesajı
  `IP10 Paralel MAC dizisini ve 4/8 MAC kart ölçümlerini ekle`.
