# Tang Nano 9K üzerinde INT8 CNN hızlandırıcısı

Bu proje, el yazısı rakamları sınıflandıran bir sinir ağını Verilog ile FPGA üzerinde çalıştırır. Bilgisayar 28 × 28 piksellik görüntüyü UART üzerinden gönderir. Tang Nano 9K, evrişimden sınıf seçimine kadar bütün hesaplamaları yapar ve tahmin ettiği rakamı, 10 sınıf skorunu ve işlem süresini çevrim cinsinden geri gönderir.

**Aynı modeli 1, 4 ve 8 paralel MAC birimiyle çalıştırdım.** 8 MAC ile çekirdek süresi 2,870 ms’den 0,792 ms’ye düştü. Bilgisayardan ölçülen hız ise 12,69’dan 13,09 görüntü/s’ye çıktı. Bu farkın nedeni, sürenin büyük bölümünün seri iletişimde geçmesi.

[Ölçümler](#performans) · [Mimari](#mimari) · [Kurulum](#kurulum) · [Kart testi](#kart-testi) · [Dosyalar](#dosyalar)

[Akademik sunum için düzenlenebilir PowerPoint şekilleri](docs/figures/TinyCNN.pptx) · Özellik haritaları, RTL veri yolu ve performans karşılaştırması

## Bir rakam nasıl tanınır?

Aşağıdaki örnekte giriş, MNIST test kümesinin ilk görüntüsü. Dört filtre, rakamın farklı bölgelerine tepki veriyor. Açık renkler daha yüksek etkinliği gösteriyor. Her havuzlama adımı, 2 × 2 bölgelerdeki en yüksek değerleri tutarak görüntüyü küçültüyor. Son katman kalan 200 değerden 10 skor hesaplıyor. En yüksek skor **20.903** ile **7** sınıfına ait.

![El yazısı 7 için giriş, iki evrişim ve havuzlama katmanının özellik haritaları ile on sınıfın skorları](docs/figures/features.png)

Özellik haritaları [Python INT8 referansından](tests/vectors/mnist100.npz), skorlar [8 MAC kart kaydından](results/hardware/v2_mac8.json) alındı. Skorlar işaretli 32 bit tamsayılardır. Eşitlik durumunda en küçük sınıf indeksi seçilir.

## Performans

| Tang Nano 9K · 27 MHz | 1 MAC | 4 MAC | 8 MAC |
|---|---:|---:|---:|
| Görüntü başına çevrim | 77.496 | 26.186 | 21.389 |
| Çekirdek süresi | 2,870 ms | 0,970 ms | **0,792 ms** |
| Çekirdek hızlanması | 1,00× | 2,96× | **3,62×** |
| MAC kullanım oranı | %78,95 | %58,41 | %35,76 |
| UART dahil ortalama süre | 78,751 ms | 76,698 ms | 76,371 ms |
| Uçtan uca görüntü/s | 12,69 | 13,03 | 13,09 |
| DSP kullanımı | %55 | %60 | %100 |
| Kart ölçümleri | [V1](results/hardware/v1.json) | [V2 · 4 MAC](results/hardware/v2_mac4.json) | [V2 · 8 MAC](results/hardware/v2_mac8.json) |

Çekirdek süresi kartın bildirdiği çevrim sayısı ve nominal 27 MHz saat kullanılarak hesaplandı. Uçtan uca hız bilgisayardan gönderilen 100 ardışık istekle ölçüldü. 115200 baud, 8N1 bağlantıda 794 bayt istek ve 55 bayt yanıtın yalnızca hat üzerinde iletimi yaklaşık 73,70 ms sürüyor.

![Paralel MAC sayısının çekirdek süresine, DSP kullanımına ve UART dahil gecikmeye etkisi](docs/figures/performance.png)

4 MAC sürümü, DSP’lerin %60’ını kullanarak yaklaşık üç kat çekirdek hızlanması sağlıyor. 8 MAC sürümü en düşük gecikmeye ulaşıyor ve karttaki tüm DSP bloklarını kullanıyor. [Kaynak tüketimi, zamanlama payları ve deney yöntemi](docs/ip10.md)

### Doğrulama

| Test | Kapsam | Sonuç |
|---|---|---|
| Model doğruluğu | 10.000 resmî MNIST test görüntüsü, gerçek etiketlerle karşılaştırma | [FP32 %97,92](results/accuracy/tinycnn_v1_fp32.json) · [INT8 %97,93](results/accuracy/tinycnn_v1_int8.json) |
| RTL simülasyonu | Her yapılandırmada 100 görüntü ve 822.000 ara değer | Python INT8 ile sıfır fark |
| Fiziksel FPGA | Her yapılandırmada aynı 100 görüntü, 1.000 skor ve 100 sınıf seçimi | Python INT8 ile sıfır fark, sıfır UART ve CRC hatası |

Kart testi, FPGA’nın Python modeliyle aynı hesaplamayı yaptığını kontrol eder. Modelin rakamları ne sıklıkta doğru tanıdığını ilk satırdaki test ölçer.

## Mimari

TinyCNN, görüntü başına **61.184 çarpma-toplama işlemi** yapar. Modelde 2.324 ağırlık ve 22 bias değeri bulunur.

| Aşama | Çıkış boyutu (kanal × yükseklik × genişlik) |
|---|---|
| INT8 giriş | 1 × 28 × 28 |
| 3 × 3 evrişim ve ReLU | 4 × 26 × 26 |
| 2 × 2 maksimum havuzlama | 4 × 13 × 13 |
| 3 × 3 evrişim ve ReLU | 8 × 11 × 11 |
| 2 × 2 maksimum havuzlama | 8 × 5 × 5 |
| Tam bağlantılı katman ve Argmax | 10 INT32 skor ve 1 sınıf indeksi |

![UART, bellek bankaları, ağırlık ROM’u, MAC dizisi ve sınıf seçimi arasındaki veri akışı](docs/figures/rtl.png)

- **Hesaplama.** Her MAC birimi bir INT8 giriş değerini bir INT8 ağırlıkla çarpar ve sonucu INT32 toplamına ekler. Evrişim ve tam bağlantılı katman aynı birimleri kullanır.
- **Paralellik.** Bir giriş değeri aynı anda birden fazla MAC’e iletilir. Her birim farklı bir çıkış kanalı için kendi ağırlığını okur. İlk katmanda dört çıkış kanalı bulunduğu için 8 MAC sürümünde bu aşamada yalnızca dört birim aktiftir.
- **Bellek.** A bankası girişi ve havuzlama sonuçlarını, B bankası evrişim sonuçlarını tutar. Ağırlıklar ve bias değerleri FPGA yapılandırmasıyla ROM’a yüklenir.

[Sayısal kurallar](docs/numeric_contract.md) · [UART paket biçimi](docs/uart_protocol.md) · [Model parametreleri](model_artifacts/int8/manifest.json)

## Kurulum

Aşağıdaki komutlar Windows PowerShell ve Python 3.12 içindir. Depoda eğitilmiş model ve sabit test görüntüleri bulunur. Python testleri için FPGA kartı veya tam MNIST veri kümesi gerekmez.

```powershell
git clone https://github.com/rvdnroz/fpga_int8_cnn_accelerator.git
Set-Location fpga_int8_cnn_accelerator
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m pip check
.\.venv\Scripts\python.exe -m pytest -q
```

### RTL simülasyonu

Vivado 2025.1 içindeki XSim ile 100 sabit görüntü üzerinde ara değerleri, skorları ve tahminleri kontrol edin. Betikler depo kökünden çalışır. Vivado farklı bir dizindeyse `-Bin` ile araç dizinini belirtin.

```powershell
# V1 · 1 MAC
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip7.ps1

# V2 · 4 veya 8 MAC
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip10.ps1 -Lanes 8
```

İki betik de aynı test düzeneğini kullanır. Başarılı simülasyon sonunda `IP7_PASS` yazılır.

## Kart testi

Doğrulanan kart **Sipeed Tang Nano 9K** (GW1NR-LV9QN88PC6/I5). Derleme için XSim ve Gowin EDA Education 1.9.11.03, SRAM yüklemesi için Gowin Programmer gerekir. Betiklerdeki varsayılan yollar kurulumunuza uymuyorsa `-Bin`, `-Gowin` ve `-Programmer` seçeneklerini kullanın.

**1. Simülasyonu, sentezi ve yerleştirme-yönlendirmeyi çalıştırın.** Aşağıdaki örnek 8 MAC için `build/mac8/impl/pnr/project.fs` dosyasını üretir.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip10.ps1 -Lanes 8 -Build
.\.venv\Scripts\python.exe -m serial.tools.list_ports -v
```

**2. Kartı programlayın ve doğrulayın.** Bağlı tek JTAG hedefinin Tang Nano 9K olduğunu kontrol edin. `COM8` yerine kartın UART portunu yazın. `-Program` kartın SRAM’indeki çalışan tasarımı değiştirir. Flash içeriği korunur. Güç kesildiğinde SRAM yüklemesi kaybolur.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip9.ps1 -Lanes 8 -Port COM8 -Program
```

Test, model kimliğini kontrol eder ve 100 görüntünün sonuçlarını `build/mac8/board.json` dosyasına kaydeder. Başarı çıktısı `IP10_PASS` olur. Aynı tasarım yüklüyken testi tekrarlamak için `-Program` seçeneğini çıkarın.

- **4 MAC** için derleme ve kart testi komutlarında `-Lanes 4` kullanın.
- **1 MAC** için `scripts/ip8.ps1 -Build` ile derleyin ve kart testinde `-Lanes 1` kullanın. Doğrulanan V1 sürümünün yerel Git etiketi `v1-single-mac` adını taşır.

## Dosyalar

| Dizin | İçerik |
|---|---|
| [rtl/](rtl/) | Verilog hesaplama birimleri, denetleyici, bellek ve UART |
| [boards/tang_nano_9k/](boards/tang_nano_9k/) | Kart üst modülü, pin ve saat kısıtları |
| [python/](python/) | Eğitim, nicemleme, tamsayı referansı ve seri port istemcisi |
| [model_artifacts/](model_artifacts/) | FP32 ağırlıkları ve dışa aktarılan INT8 modeli |
| [testbench/](testbench/) · [tests/](tests/) | RTL test düzenekleri, Python testleri ve sabit görüntüler |
| [scripts/](scripts/) | XSim, Gowin ve kart doğrulama betikleri |
| [results/](results/) | Model doğruluğu ve görüntü bazında fiziksel ölçümler |

<details>
<summary>Modeli yeniden eğitme, INT8 dönüşümü ve görsel üretimi</summary>

Eğitim ilk çalıştırmada MNIST’i `data/` dizinine indirir. Eğitim için 55.000, doğrulama ve kalibrasyon için 5.000 görüntü ayrılır. Aşağıdaki komutlar model dosyalarını, doğruluk raporlarını ve test vektörlerini günceller. Model değişirse FPGA tasarımını yeniden derleyip kart testlerini tekrarlayın.

```powershell
.\.venv\Scripts\python.exe -m python.train_fp32
.\.venv\Scripts\python.exe -m python.ptq
```

[Model manifesti](model_artifacts/int8/manifest.json) katman ölçeklerini, M/S değerlerini, dosya konumlarını ve sağlama toplamlarını içerir. [Test vektörleri](tests/vectors/mnist100.npz) her rakamın ilk 10 test görüntüsünü, ara tensörleri, skorları ve sınıf tahminlerini saklar.

Depodaki referans verileri ve kart ölçümleriyle PNG ve SVG görsellerini yeniden üretmek için Windows’ta Segoe UI yazı tipiyle şu komutu çalıştırın.

```powershell
.\.venv\Scripts\python.exe -m python.figures
```

PowerPoint dosyasını yeniden üretmek için isteğe bağlı `python-pptx` paketini kurun. Aşağıdaki komut mevcut `docs/figures/TinyCNN.pptx` dosyasının üzerine yazar.

```powershell
./.venv/Scripts/python.exe -m pip install python-pptx==1.0.2
./.venv/Scripts/python.exe -m python.paper_figures
```

</details>

## Veri kaynağı ve lisans

[MNIST](http://yann.lecun.com/exdb/mnist/) özgün NIST verilerinden türetilmiştir. [Keras veri kümesi kaydına](https://keras.io/api/datasets/mnist/) göre telif Yann LeCun ve Corinna Cortes’e aittir. Depodaki MNIST görüntüleri, dönüştürülmüş test örnekleri ve bunlardan türetilen özellik haritaları [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) kapsamında paylaşılır. Tam veri kümesi depoya dahil değildir.

[Proje planı](PROJECT_PLAN.md) · [İş paketleri](TODO.md) · [Geliştirme günlüğü](docs/development_log.md)
