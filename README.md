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

## MNIST

[MNIST](http://yann.lecun.com/exdb/mnist/) özgün NIST verilerinden türetilmiştir.
[Keras veri kümesi kaydına](https://keras.io/api/datasets/mnist/) göre telif
Yann LeCun ve Corinna Cortes'e aittir. Lisansı
[CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) olup atıf ve
aynı lisansla paylaşım gerektirir. Veri depoya dahil değildir.
Eğitim aşamasında torchvision için yerel veri dizini olarak `data/` kullanın.

[Plan](PROJECT_PLAN.md) · [Görevler](TODO.md) · [Geliştirme günlüğü](docs/development_log.md)
