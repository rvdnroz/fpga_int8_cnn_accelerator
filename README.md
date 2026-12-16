# FPGA üzerinde INT8 TinyCNN

Hedef, MNIST rakamlarını Tang Nano 9K üzerinde sınıflandırmak. IP0 kurulumu
Python ortamını, ağ boyutlarını ve RTL simülatörünü sınar.

## Windows PowerShell ile kurulum

Python 3.12 ile depo kökünde çalıştırın. Mevcut ortamda ilk iki adımı atlayabilirsiniz.

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m pip check
.\.venv\Scripts\python.exe -m pytest -q
.\scripts\smoke.ps1
```

Etkileşimli kullanım için `.\.venv\Scripts\Activate.ps1` ile ortamı etkinleştirin.
Simülasyon Vivado 2025.1 kullanır. Farklı bir kurulumda betiğe
`-Bin 'D:\Vivado\bin'` ile araç dizinini verin. Başarı çıktısı `SMOKE_PASS`.

## FP32 TinyCNN

Seçilen [ağırlıkları](model_artifacts/tinycnn_v1_fp32.pt) yeniden üretmek için
depo kökünde `.\.venv\Scripts\python.exe -m python.train_fp32` çalıştırın.
İlk çalıştırma MNIST'i indirir. Komut mevcut ağırlıkları ve
[eğitim raporunu](results/accuracy/tinycnn_v1_fp32.json) günceller.

Giriş biçimi N×1×28×28, piksel dönüşümü FP32(x)/255 ve çıkış 10 logittir.
55.000 eğitim ve 5.000 doğrulama örneğiyle en yüksek doğrulama doğruluğunu
veren ilk tur seçilir. 8. turda doğrulama %97,72 ve resmî test %97,92 oldu.

## INT8 referansı

Depo kökünde `.\.venv\Scripts\python.exe -m python.ptq` çalıştırın.
Komut 5.000 doğrulama görüntüsüyle kalibrasyon yapar ve [modeli](model_artifacts/int8/manifest.json),
[ölçümleri](results/accuracy/tinycnn_v1_int8.json) ve [vektörleri](tests/vectors/mnist100.npz)
yeniden yazar. Test doğruluğu %97,93 oldu.

model.bin katman sırasıyla her katmanın ağırlıklarını ve ardından bias değerlerini içerir.
Manifestteki offset ve uzunluklar bayt cinsindendir. Her .mem satırı bir ağırlık
veya bir bias sözcüğüdür. Ölçekler ve M/S değerleri manifesttedir.
INT32 logitler ortak ölçektedir. Eşitlikte ilk sınıf seçilir.

NPZ dosyası her rakamın ilk 10 resmî test örneğini içerir. index ve label
kaynak indeksini ve etiketi, input nicemlenmiş girdiyi, conv1_acc ve conv2_acc
bias eklenmiş toplamları, conv1 ve conv2 ReLU çıkışlarını, pool1 ve pool2
havuzlama sonuçlarını, logits ve prediction son çıktıları tutar.
Görüntüler aşağıdaki MNIST kaynağından dönüştürülmüştür ve aynı CC BY-SA 3.0
lisansı ile paylaşılır.

## MNIST

[MNIST](http://yann.lecun.com/exdb/mnist/) özgün NIST verilerinden türetilmiştir.
[Keras veri kümesi kaydına](https://keras.io/api/datasets/mnist/) göre telif
Yann LeCun ve Corinna Cortes'e aittir. Lisansı
[CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) olup atıf ve
aynı lisansla paylaşım gerektirir. Tam veri kümesi depoya dahil değildir.
Eğitim aşamasında torchvision için yerel veri dizini olarak `data/` kullanın.

[Plan](PROJECT_PLAN.md) · [Görevler](TODO.md) · [Geliştirme günlüğü](docs/development_log.md)
