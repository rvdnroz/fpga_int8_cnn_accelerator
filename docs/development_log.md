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
