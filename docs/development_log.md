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
