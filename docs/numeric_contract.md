## 5. Matematiksel ve sayısal sözleşme

### IP3 çevrim sözleşmesi

`mac_unit` yükselen kenarda sırasıyla senkron aktif yüksek reset,
clear, enable önceliğini kullanır. Reset toplamı sıfırlar. Her nokta
çarpımından önce clear bir çevrim bias yükler ve o kenarda çarpım alınmaz.
Sonraki enable darbeleri birer çarpım ekler. Diğer çevrimlerde toplam korunur.
INT32 taşmasını model dışa aktarımı önler.

`requantize` birleşimsel çalışır. acc, multiplier ve shift girişleri
geçerliyken signed INT8 q ve ReLU uygulanmış relu_q birlikte geçerlidir.
Girişleri sabit tutma sorumluluğu çağıran denetleyicidedir.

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

### IP7 çekirdek arayüzü

- Senkron aktif yüksek reset işlemi iptal eder. Yeni görüntü baştan yüklenir.
- 784 adet önceden nicemlenmiş INT8 piksel CHW sırasında in_valid ve in_ready
  birlikte yüksekken kabul edilir. Son pikselden sonraki çevrimde veya daha
  sonra start bir çevrim sürülür. Eksik girişte veya busy sırasında start
  bir çevrim error üretir. Mevcut giriş veya işlem korunur.
- cycles kabul kenarında sıfırlanır. Sonucun hazır olduğu done kenarına
  kadar geçen çevrimleri sayar. Giriş ve çıkış beklemeleri hariçtir.
- done bir çevrim sürer. out_valid ve out_ready aynı kenarda yüksek olana
  kadar busy ve out_valid yüksek kalır, prediction, logits ve cycles korunur.
  Sınıf k için işaretli INT32 logit, logits[32*k +: 32] alanındadır.
