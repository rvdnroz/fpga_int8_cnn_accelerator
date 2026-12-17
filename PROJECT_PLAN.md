# Scalable and Resource-Efficient INT8 CNN Accelerator for Low-Cost FPGAs

**Repository:** `fpga_int8_cnn_accelerator`  
**Belge sürümü:** 1.0 — başlangıç planı  
**Tarih:** 10 Aralık 2026  
**Durum:** Planlama tamamlandı; uygulama henüz başlamadı.

## 1. Proje amacı

Düşük kaynaklı FPGA üzerinde küçük CNN modellerinin çıkarımını (inference) gerçekleştiren, INT8 nicemleme kullanan, modüler ve parametrik bir donanım hızlandırıcısı geliştirmek. Hazır CNN accelerator IP kullanılmayacak; hesaplama veri yolu, bellek organizasyonu ve kontrol mantığı Verilog ile geliştirilecektir. Eğitim bilgisayarda, çıkarım FPGA üzerinde gerçekleştirilecektir.

Bu çalışma bir mühendislik ve portföy projesidir; makale veya bildiri hazırlamak zorunlu değildir. Önceki `underwater_fpga_enhancement` projesinden UART, bit-exact doğrulama, bellek optimizasyonu ve donanım test yaklaşımı yeniden kullanılabilir; önceki proje bu çalışmanın zorunlu bağımlılığı değildir.

## 2. Kapsam ve sürümler

| Sürüm | Platform | Hedef | Zorunluluk |
|---|---|---|---|
| V1 | Tang Nano 9K | TinyCNN, tek MAC, tam donanım çıkarımı | Zorunlu |
| V2 | Tang Nano 9K | Parametrik paralellik, bellek ve performans optimizasyonu | Zorunlu; paralellik seviyesi ölçümlere bağlı |
| V3 | Tang Primer 25K | Aynı çekirdeğin taşınması, daha geniş kaynak bütçesi | Opsiyonel; kart edinilirse |
| V4 | Uygun FPGA | Su altı görüntü iyileştirme ile CNN entegrasyonu | Gelecek çalışma |

V1/V2 kapsamında büyük ölçekli YOLO/ResNet, FPGA üzerinde eğitim, kamera, HDMI, harici RAM kontrolcüsü ve gerçek zamanlı nesne tespiti zorunlu değildir. V4 için ayrıca model, veri kümesi ve arayüz tasarımı gerekecektir; MNIST sınıflandırıcısı doğrudan nesne tespit sistemi değildir.

## 3. Donanım ve geliştirme ortamı

- Birincil kart: Sipeed Tang Nano 9K, GW1NR-LV9QN88PC6/I5; mevcut kart.
- Başlangıç saat hedefi: 27 MHz; timing closure ile doğrulanacak.
- Başlangıç kaynak varsayımları: 8.640 LUT4, 6.480 FF, 468 Kbit BSRAM, 20 adet 18×18 çarpıcı. Kesin kaynak bütçesi seçilen cihaz ve Gowin raporu üzerinden doğrulanacak.
- Tang Primer 25K: gelecekteki hedef; şu anda mevcut değil. Satın alma veya V3 desteği V1/V2 için ön koşul değildir.
- RTL: sentezlenebilir Verilog-2001; testbench için gerekirse SystemVerilog.
- Simülasyon: Vivado XSim veya Icarus Verilog; fiziksel gerçekleştirim: Gowin EDA ve Gowin Programmer.
- Python: 3.11/3.12, NumPy, PyTorch, torchvision, pytest, pyserial; sürümler çalışan ortamda sabitlenecek.
- UART başlangıcı: 115200 baud, 8N1; daha yüksek hızlar ayrıca doğrulanabilir.
- Git ile sürüm kontrolü; üretilen büyük dosyalar ve yerel IDE çıktıları repoya eklenmeyecek.

## 4. İlk CNN modeli — TinyCNN v1

MNIST, 28×28 tek kanallı görüntüler, 10 sınıf. Model seçimi donanım doğrulamasını kolaylaştırmak içindir. Convolution: 3×3, stride 1, padding 0; pooling: 2×2, stride 2, floor davranışı. PyTorch Conv2d çapraz korelasyon gerçekleştirir; kernel ters çevrilmez.

| Katman | Çıkış (H×W×C) | Ağırlık | Bias | MAC |
|---|---|---:|---:|---:|
| Input | 28×28×1 | 0 | 0 | 0 |
| Conv1 + ReLU | 26×26×4 | 36 | 4 | 24.336 |
| MaxPool1 | 13×13×4 | 0 | 0 | 0 |
| Conv2 + ReLU | 11×11×8 | 288 | 8 | 34.848 |
| MaxPool2 | 5×5×8 | 0 | 0 | 0 |
| Flatten + Dense | 10 | 2.000 | 10 | 2.000 |
| Argmax | 1 sınıf | 0 | 0 | 0 |
| Toplam | | 2.324 | 22 | 61.184 |

Ağırlıklar 2.324 byte, INT32 bias 88 byte. Quantization metadata ayrıca saklanır. Softmax donanımda gerekli değildir; aynı ölçekli logits üzerinde argmax yeterlidir. Eşitlikte en küçük sınıf indeksi seçilir.

### 4.1 Eğitim ve değerlendirme

- MNIST resmi eğitim/test ayrımı korunur. Eğitim kümesinden sabit seed ile validation ayrılır; test kümesi model ayarlamak için kullanılmaz.
- FP32 eğitimde cross-entropy ve Adam başlangıç tercihleridir; seed, öğrenme oranı, epoch, batch size ve checkpoint kaydedilir.
- Normalize edilmemiş piksel [0,1] dönüşümü başlangıç tercihi; host ve Python referansı aynı dönüşümü uygulamalı.
- FP32 test accuracy hedefi ≥ %95; INT8 kaybı ≤ 2 yüzde puanı hedeflenir. FP32 ve INT8 sonuçları takip tablosunda kayıtlıdır.
- PTQ ilk yöntemdir. Hedef sağlanamazsa kalibrasyon, model eğitimi veya QAT değerlendirilebilir. Test kümesine göre kalibrasyon yapılmaz.

## 5. Matematiksel ve sayısal sözleşme

### 5.1 Convolution ve MAC

```text
acc[oc,y,x] = bias_q[oc] + sum(w_q[oc,ic,ky,kx] * a_q[ic,y+ky,x+kx])
```

- Giriş ve ağırlıklar signed INT8; simetrik nicemleme, zero-point = 0.
- Aktivasyon ve ağırlık aralığı [-127,127]; RTL, -128 için de taşma yaratmadan çalışmalı; dış veri formatı -128'i normal model verisi olarak üretmez.
- Çarpım signed INT16, accumulator signed INT32. Bias accumulator ölçeğindedir.
- TinyCNN en uzun dot product uzunluğu 200; 200 × 127² = 3.225.800. Bias dahil üst sınır exporter tarafından kontrol edilir. Gelecekteki modellerde accumulator sınırı yeniden hesaplanır.

### 5.2 Quantization

Başlangıçta aktivasyon ve ağırlıklar katman başına tek pozitif ölçek (per-tensor) kullanır. Ağırlık per-channel desteği V2 için opsiyoneldir.

```text
q = clip(round_away_from_zero(real / scale), -127, 127)
scale = max_abs / 127                 # max_abs=0 ise pozitif güvenli ölçek, ör. 1
bias_q = round_away_from_zero(bias_fp32 / (s_input * s_weight))
real_acc ≈ acc * s_input * s_weight
ratio = s_input * s_weight / s_output
```

Kalibrasyon yalnızca eğitim/validation verisiyle yapılır. Her katmanın aktivasyon ölçeği, ilgili tensor dağılımına göre belirlenir; ReLU sonrası aktivasyon 0..127 aralığındadır. Pooling ölçeği değiştirmez.

### 5.3 Requantization — tek kesin referans

Gerçek sayı ölçek oranını `M / 2^S` ile yaklaştır. Exporter pozitif signed INT32 `M` ve `S` (0..62) seçer; geçerli aralık ve yaklaşım hatası kaydedilir. INT32 accumulator ile INT32 multiplier çarpımı signed INT64 hesaplanır.

```text
p = int64(acc) * int64(M)
if S == 0: r = p
else:      r = sign(p) * ((abs(p) + 2^(S-1)) >> S)
out = clip(r, -127, 127)
relu_out = max(0, out)
```

S=0, negatif sayılar, yarım değerler ve saturasyon test edilecek. Python `round()` veya NumPy `rint()` doğrudan kullanılmayacak; tie-to-even davranışı sözleşmeden farklıdır. RTL'de signed genişlikler açıkça tanımlanacak. `M,S` üretimi doğrulanmadan optimizasyon yapılmayacak; gerekirse 64 bit requantization birimi zaman paylaşımlı çok çevrimli tasarlanacak.

Dense çıkışında ortak INT32 logits kullanılabilir (tek ağırlık ve aktivasyon ölçeği); argmax öncesinde INT8'e sıkıştırarak bilgi kaybetmek gereksizdir. Per-channel dense kullanılırsa önce ortak ölçeğe dönüştürmek gerekir.

### 5.4 Tensor ve dosya düzeni

- Dahili aktivasyon CHW; indeks `(c*H+y)*W+x`.
- Ağırlık OIHW; indeks `((oc*Cin+ic)*Kh+ky)*Kw+kx`.
- Flatten sırası CHW, Dense ağırlık sırası `[out][in]`.
- INT8 dosyalar two's complement; INT32 ve metadata çok byte'lı alanları little-endian.
- Export manifest: model sürümü, tensor boyutları, dtype, scale, M/S, offset, checksum, dosya uzunlukları.
- Simülasyon için `$readmemh` dosyaları; FPGA ROM/BSRAM initialization akışı Gowin üzerinde ayrı doğrulanır.

## 6. Donanım mimarisi

```mermaid
flowchart TD
  PC[Python Host] --> RX[UART RX / Frame Parser]
  RX --> CTRL[Inference Controller]
  RX --> A[Activation Bank A]
  W[Weight / Bias / Quant ROM] --> MAC[Parametric MAC Engine]
  A --> MAC
  B[Activation Bank B] --> MAC
  CTRL --> MAC
  MAC --> Q[Bias / Requantization / ReLU]
  Q --> P[Max Pooling / Writeback]
  P --> A
  P --> B
  MAC --> D[Dense / Argmax]
  D --> TX[UART TX / Response]
  TX --> PC
```

Şema mantıksal veri akışıdır; gerçek bellek portları, mux ve zamanlama FSM tasarımıyla belirlenecek. Bias yalnızca bir kez, dot product başlatılırken veya tamamlanırken uygulanır.

### 6.1 RTL modülleri

| Modül | Görev |
|---|---|
| `mac_unit` | Signed çarpım, accumulator, clear/enable |
| `mac_array` | Parametrik paralel MAC lane'leri |
| `conv_engine` | Katman adresleri, kernel dolaşımı, MAC kontrolü |
| `requantize` | M/S ölçekleme, rounding ve saturation |
| `relu` | Negatif aktivasyonları sıfırlama |
| `maxpool_engine` | 2×2 max pooling, sınır davranışı |
| `dense_engine` | Aynı MAC kaynaklarıyla Dense hesaplama |
| `argmax` | INT32 logits karşılaştırması |
| `activation_mem` | Senkron okuma/yazma, bank yönetimi |
| `weight_rom` | Sabit ağırlık ve bias erişimi |
| `inference_ctrl` | Katman FSM, buffer ve engine yönetimi |
| `cnn_accelerator` | Üreticiden bağımsız çekirdek |
| `uart_rx`, `uart_tx` | Seri haberleşme |
| `frame_parser` | Paket doğrulama ve komut yönetimi |
| `board_top` | Karta özgü saat/reset, pin ve çevre birimleri |

Çekirdek arayüzünde `start`, `busy`, `done`, `error` ve veri aktarımı için `valid/ready` kullanılacak. Transfer yalnızca valid ve ready aynı çevrimde 1 iken gerçekleşir; stall sırasında veri sabit kalır. Senkron reset yaklaşımı çekirdek içinde tutarlı uygulanacak; kart reseti gerekiyorsa senkronize edilecek. `done` darbesi ve `start` kabul koşulları test edilecek. İlk tasarım tek saat alanlıdır.

### 6.2 Bellek bütçesi (V1, mantıksal)

| Veri | Byte |
|---|---:|
| INT8 ağırlık | 2.324 |
| INT32 bias | 88 |
| Activation Bank A (en büyük tensor) | 2.704 |
| Activation Bank B | 2.704 |
| INT32 logits | 40 |
| Toplam (metadata/FIFO hariç) | 7.860 |

Bank A/B arasında ping-pong uygulanır; giriş görüntüsü de bu banklardan birinde saklanabilir. Ayrı ara katman tamponları zorunlu değildir. BSRAM fiziksel blok yuvarlaması, port sayısı ve banking nedeniyle gerçek kullanım daha yüksek olabilir. RAM inference için senkron okuma ve uygun yazma şablonu kullanılmalı; bütün belleği resetleyen döngülerden kaçınılmalı. V1 harici SDRAM/PSRAM gerektirmeyecek şekilde hedeflenir.

### 6.3 Paralellik ve optimizasyon

- V1: `NUM_MAC=1`, basit sıralı adresleme ve güvenilir FSM.
- V2: 4 ve 8 MAC; 16 MAC yalnızca kaynak ve timing elverirse.
- İlk paralel yaklaşım: aynı giriş aktivasyonunu birden fazla output channel lane'ine broadcast etmek; her lane farklı ağırlık ve accumulator kullanır. Ağırlık ROM banking/bandwidth ihtiyacı planlanır.
- 4/8 kanalın üzerinde paralellik için uzamsal veya input-channel paralelliği ayrı tasarım gerektirir. TinyCNN'de lane sayısı arttıkça kullanım oranı düşebilir; 16 lane için daha geniş model veya farklı mapping değerlendirilir.
- Parametre değişikliği tek başına ölçeklenme garantisi değildir; bellek portları ve scheduling doğrulanmalıdır.
- Önce darboğazı ölç, sonra pipeline/banking/line buffer değişikliğini yap. Her değişiklikte bit-exact regresyon tekrarlanır.

## 7. UART ve host protokolü (V1, ayrıntılar docs/uart_protocol.md)

```text
MAGIC[2] = A5 5A | VERSION[1] | CMD[1] | SEQ[2] | LEN[2] | PAYLOAD[LEN] | CRC16[2]
```

Çok byte'lı alanlar little-endian. CRC-16/CCITT-FALSE: poly 0x1021, init 0xFFFF, refin=false, refout=false, xorout=0; VERSION ile payload sonu arasında hesaplanır. `SEQ` yanıtla eşleştirilir. Maksimum payload başlangıçta 1024 byte; parser taşma, yanlış uzunluk ve timeout durumunda güvenli şekilde başlangıç durumuna döner.

| Komut | İşlev |
|---|---|
| `0x01` | PING / sürüm sorgusu |
| `0x02` | RUN_INFERENCE: 784 byte CHW INT8 giriş |
| `0x81` | PONG |
| `0x82` | RESULT: sınıf (u8), 10 logits (i32), core cycle count (u32) |
| `0xFF` | ERROR: hata kodu (u8) |

Model ağırlıkları V1'de FPGA yapılandırmasıyla yüklenir; UART üzerinden dinamik ağırlık yükleme opsiyoneldir. Busy sırasında yeni inference kabul edilmez; hatalı paket çıkarımı tetiklemez. Host timeout ve tekrar deneme stratejisi tanımlanır; aynı SEQ ile otomatik tekrar, idempotency sağlanmadıkça yeni çıkarım başlatabilir. Core latency, UART aktarım süresinden bağımsız sayılır. 115200 baud ve 8N1 ile yalnızca 784 byte girişin teorik aktarımı yaklaşık 68 ms'dir; framing ve yanıt ek süre getirir.

## 8. Performans ve başarı kriterleri

Teorik peak = `NUM_MAC × f_clk` MAC/s. 1 MAC = iki aritmetik işlem olarak raporlanıyorsa GOPS = 2×MAC/s / 1e9.

| MAC lane | 27 MHz peak MMAC/s | 61.184 MAC için ideal alt sınır |
|---:|---:|---:|
| 1 | 27 | 2,266 ms |
| 4 | 108 | 0,567 ms |
| 8 | 216 | 0,283 ms |
| 16 | 432 | 0,142 ms |

Bu süreler gerçekleşmiş benchmark değildir; bellek, scheduling, requantization, pooling ve kontrol maliyetlerini dışarıda bırakır. Lane doluluk oranı nedeniyle gerçek süre daha uzun olabilir.

Zorunlu kabul kriterleri:

- FP32 ve INT8 model test accuracy raporlanır; hedeflerden sapma gerekçelendirilir.
- Python INT8 ve RTL logits/ara tensor karşılaştırmalarında sıfır mismatch; argmax eşleşmesi tek başına yeterli değildir.
- En az 100 sabit, mümkünse sınıf dengeli test görüntüsüyle RTL uçtan uca doğrulama; daha küçük smoke suite günlük testte kullanılabilir.
- Fiziksel 9K üzerinde en az 100 test görüntüsünde Python INT8 logits ve sınıf ile %100 eşleşme; UART hataları ayrıca sayılır.
- Gowin sentez ve P&R başarıyla tamamlanır; seçili saat kısıtı için setup/hold timing ihlali olmamalı.
- V2'de en az iki MAC konfigürasyonu için gerçek kaynak ve performans ölçümü hedeflenir. 4/8 lane timing veya kaynak açısından mümkün değilse başarısız deneyler belgelenir; 1 lane çalışan sürüm korunur.
- LUT, FF, BSRAM, DSP, Fmax (araç tahmini), hedef saat, cycle, latency, throughput ve UART round-trip ayrı ayrı kaydedilir.
- Güç tüketimi ölçüm donanımı yoksa ölçülmüş güç/enerji iddiası yapılmaz.

```text
core_latency_ms = cycles / clock_hz * 1000
speedup = baseline_cycles / optimized_cycles  # aynı frekansta
lane_utilization = useful_MACs / (NUM_MAC * core_cycles)
```

Farklı frekanslar kullanılırsa speedup gerçek core latency üzerinden hesaplanır. Throughput ardışık inference testinde ölçülür; tek inference latency'nin tersi yalnızca seri çalışma varsayımıyla kullanılır.

## 9. Repo klasör yapısı

```text
fpga_int8_cnn_accelerator/
├── PROJECT_PLAN.md
├── README.md
├── .gitignore
├── requirements.txt
├── configs/
│   ├── tinycnn_v1.json
│   └── tang_nano_9k.json
├── rtl/
│   ├── core/
│   ├── memory/
│   ├── control/
│   └── interfaces/
├── boards/
│   ├── tang_nano_9k/       # top, CST, SDC, Gowin build scripts
│   └── tang_primer_25k/    # yalnızca gelecekteki destek notu
├── python/
│   ├── models/
│   ├── quantization/
│   ├── reference/
│   ├── export/
│   └── hardware/
├── model_artifacts/        # küçük, sürümlü export ve manifest
├── testbench/
├── tests/
│   ├── python/
│   ├── vectors/
│   └── integration/
├── scripts/
├── benchmarks/
├── results/
│   ├── accuracy/
│   ├── simulation/
│   ├── synthesis/
│   └── hardware/
└── docs/
    ├── architecture.md
    ├── numeric_contract.md
    ├── uart_protocol.md
    ├── verification.md
    └── development_log.md
```

`.gitignore`: `.venv`, Python cache, dataset downloads, büyük checkpoint'ler, Vivado/Gowin geçici çıktıları ve yerel ayarlar. Küçük export dosyaları, test vektörleri, kısıtlar, yeniden üretim betikleri ve özet raporlar izlenebilir. Veri kümesi lisansı ve kaynak bilgisi README'de belirtilir.

## 10. Geliştirme iş paketleri

Her iş paketinin sonunda test sonucu, değişen dosyalar, kararlar ve açık sorunlar `docs/development_log.md` içine kaydedilir. Önceki kabul kriteri sağlanmadan sonraki donanım entegrasyonuna geçilmez.

| IP | İş | Teslimat / geçiş kriteri | Durum |
|---|---|---|---|
| IP0 | Repo, ortam, teknik sözleşmeler | Repo iskeleti, README, config, ortam smoke test | Tamamlandı |
| IP1 | FP32 TinyCNN | Eğitim, checkpoint, validation/test metrikleri, seed | Tamamlandı |
| IP2 | INT8 PTQ ve integer referans | Katman bazlı golden output, manifest, accuracy farkı | Tamamlandı |
| IP3 | MAC ve requantization | Signed, rounding, saturation, reset/stall testleri | Tamamlandı |
| IP4 | Conv engine | 1 ve çok kanallı convolution, adres ve sınır testleri | Tamamlandı |
| IP5 | ReLU, Pooling, bellek | Odd dimension, BSRAM davranışı, bank testleri | Tamamlandı |
| IP6 | Dense ve argmax | Logits doğrulama, eşitlik testi | Tamamlandı |
| IP7 | Çekirdek FSM entegrasyonu | Uçtan uca RTL inference, 100 görüntü regresyonu | Tamamlandı |
| IP8 | Gowin ve UART entegrasyonu | CST/SDC doğrulama, P&R, ping ve paket testleri | Tamamlandı |
| IP9 | Fiziksel V1 doğrulama | 100 görüntü, bit-exact logits ve sınıf, benchmark | Tamamlandı |
| IP10 | V2 paralel MAC ve optimizasyon | Aynı model/vektörlerle kaynak ve latency karşılaştırması | Tamamlandı |
| IP11 | Dokümantasyon ve release | Tekrarlanabilir komutlar, raporlar, V1/V2 tag'leri | Bekliyor |
| IP12 | Primer 25K portu | Yalnızca kart edinilirse CST/SDC, P&R, fiziksel test | Opsiyonel |

### IP0 — hemen yapılacaklar

- [x] GitHub repository oluştur veya yerel repoyu başlat.
- [x] Bu dosyayı kök dizine `PROJECT_PLAN.md` olarak koy.
- [x] Klasör iskeletini, README ve `.gitignore` dosyasını oluştur.
- [x] Python sanal ortamını ve bağımlılıkları kur; import smoke test yap.
- [x] Kullanılan Python, PyTorch, Gowin ve simülatör sürümlerini kaydet.
- [x] TinyCNN katman boyutlarını config ve otomatik shape testi ile doğrula.
- [x] Numeric contract ve UART taslağını ayrı dokümanlara geçir; burada belirtilen davranışlarla çelişme.
- [x] Basit RTL simülasyon smoke testi yap (mevcut kurulum doğrulanmışsa tekrar kapsamı küçük tutulabilir).
- [x] IP0 teslimatlarını commit et; IP1'e geçmeden önce sonucu gözden geçir.

## 11. Test stratejisi

| Seviye | Test kapsamı |
|---|---|
| Python unit | Quantization, ties, saturation, zero tensor, shape, export/import |
| RTL unit | MAC signed uç değerler, accumulator clear, requant, pool, argmax |
| RTL integration | Katmanlar arası tensor, adres sırası, RAM latency, reset/stall |
| End-to-end sim | Aynı checkpoint ve input ile logits, sınıf, cycle count |
| Protocol | CRC, eksik/bozuk paket, yanlış LEN, busy, timeout, tekrar |
| Hardware | UART loopback/ping, model checksum, 100 inference, kaynak/timing |
| Regression | Her paralellik seviyesi için aynı golden vektörler |

Rastgele testler sabit seed ile yeniden üretilebilir olmalı. Küçük elle hesaplanmış örnekler (ör. 3×3 kernel, negatif bias, rounding sınırı) Python ve RTL'in aynı yanlışlığı paylaşmasını önler. Gerçek donanım sonuçları simülasyon sonuçlarından ayrı raporlanır. Hatalarda ilk farklı katman/indeks, beklenen ve alınan değer kaydedilir.

## 12. Riskler ve karar noktaları

| Risk | Önlem |
|---|---|
| BSRAM inference yerine FF/LUT kullanılması | Senkron RAM şablonu, sentez raporu kontrolü |
| DSP yerine LUT çarpıcı oluşması | Signed bit genişlikleri ve DSP mapping kontrolü |
| Requantization timing/kaynak maliyeti | Paylaşımlı çok çevrimli uygulama; rounding sözleşmesi korunur |
| Paralel lane'lerin beslenememesi | Banking, broadcast, scheduling, ölçüm |
| Accuracy kaybı | Kalibrasyon, ölçek analizi, gerekirse QAT |
| Python–RTL mismatch | Katman bazlı golden vektör ve kesin veri formatı |
| UART darboğazı | Core cycle sayacı, host round-trip ayrı rapor |
| Kart kaynak sınırı | Önce 1 MAC sürümü, sonra küçük artışlar |
| Primer 25K edinilememesi | V1/V2 tamamen bağımsız tamamlanır |

25K satın alma kararı ancak 9K'daki somut kaynak veya performans darboğazları ölçüldükten sonra değerlendirilecek. 25K portunda pin kısıtları, PLL, bellek IP ve timing yeniden doğrulanır; aynı RTL'nin değişmeden fiziksel olarak çalışacağı varsayılmaz.

## 13. Codex ile çalışma kuralları

1. Önce `PROJECT_PLAN.md` ve mevcut repo durumunu oku. Tamamlanmış dosyaları sebepsiz yeniden yazma.
2. Yalnızca istenen iş paketinde çalış; sonraki iş paketlerine kendiliğinden geçme.
3. Koddan önce ilgili arayüz ve sayısal davranışı tanımla; belirsizlikleri karar kaydına ekle.
4. Her modül için test yaz; test çalıştırılmadıysa PASS iddia etme.
5. Sentezlenebilir RTL ile simulation-only kodu ayır; üreticiye özel kodu `boards/` veya wrapper içinde tut.
6. Python referansını RTL'e uydurmak için sessizce değiştirme. Sözleşme değişirse iki tarafı ve golden veriyi sürümleyerek güncelle.
7. Yapılan değişiklikleri, çalıştırılan komutları, gerçek çıktıları ve açık sorunları özetle. Kart bağlı değilse donanım doğrulamasını yapılmadı olarak bırak.
8. Her iş paketi sonunda küçük ve anlamlı commit öner; kullanıcı istemedikçe uzak repoya push yapma.
9. Test geçmeden performans optimizasyonu yapma; çalışan baseline korunmalı.

### Codex'e ilk görev metni

> PROJECT_PLAN.md dosyasını projenin ana teknik referansı olarak oku. Şimdilik yalnızca IP0 iş paketini gerçekleştir. Repo durumunu incele, belirtilen klasör yapısını ve başlangıç dokümantasyonunu oluştur, Python ortamı için requirements ve smoke test hazırla, TinyCNN config ve shape doğrulamasını ekle. Tang Nano 9K birincil platformdur; Primer 25K için yalnızca gelecekteki destek notu bırak. Henüz CNN eğitimi, quantization implementasyonu veya accelerator RTL tasarımı yapma. Mevcut dosyaları koru. Çalıştırabildiğin testleri gerçekten çalıştır, sonuçları development_log.md içinde kaydet ve IP0 kabul durumunu raporla. Kullanıcı onayı olmadan IP1'e geçme veya uzak repoya push yapma.

## 14. Proje takip tablosu

| Alan | Mevcut durum |
|---|---|
| Son tamamlanan IP | IP10 |
| Aktif IP | IP11 bekliyor |
| Son doğrulanan platform | Tang Nano 9K, V1 ve V2 (4/8 MAC) |
| FP32 accuracy | %97,92 (MNIST test) |
| INT8 accuracy | %97,93 (MNIST test) |
| RTL mismatch | IP3 0 / 77.079, IP4 INT32 çıktılarında 0 / 3.672, IP5 ReLU ve havuzlama 0 / 4.548, IP6 logit 0 / 1.000 ve sınıf 0 / 100, IP7 tam ağ 0 / 822.000 ara değer, 0 / 1.000 logit, 0 / 100 sınıf |
| Fiziksel mismatch | 0 / 1.000 logit, 0 / 100 sınıf |
| LUT / FF / BSRAM / DSP | V1 1.599 / 1.067 / 7 / 5,5 · V2 [karşılaştırma](docs/ip10.md) |
| Core latency / throughput | 8 MAC 21.389 çevrim, 27 MHz ile 0,792 ms, UART dahil 13,09 görüntü/s |
| V3 kart durumu | Mevcut değil |

## 15. Tamamlanma tanımı

V1, TinyCNN'in fiziksel Tang Nano 9K üzerinde doğrulanmış INT8 inference yapması, logits eşleşmesi, timing closure ve tekrarlanabilir dokümantasyon ile tamamlanır. V2, ölçülmüş paralellik/optimizasyon deneyleri ve baseline karşılaştırmasıyla tamamlanır. V3/V4, V1/V2'nin tamamlanmış sayılması için zorunlu değildir.

Bu plandaki model, quantization yöntemi, UART çerçevesi, kaynak bütçesi ve performans hedefleri başlangıç mühendislik kararlarıdır; henüz deneysel olarak doğrulanmamıştır. Değişiklikler gerekçesi ve etkileriyle kaydedilecektir.
