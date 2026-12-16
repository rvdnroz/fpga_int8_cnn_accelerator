## Bağlantı
115200 baud, 8N1.

## 7. UART ve host protokolü (taslak, V1 başında dondurulacak)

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
