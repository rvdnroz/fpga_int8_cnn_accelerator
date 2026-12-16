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
