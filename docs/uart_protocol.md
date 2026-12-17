## Bağlantı
115200 baud, 8N1.

## 7. UART ve host protokolü (V1)

```text
MAGIC[2] = A5 5A | VERSION[1] | CMD[1] | SEQ[2] | LEN[2] | PAYLOAD[LEN] | CRC16[2]
```

Çok byte'lı alanlar little-endian. CRC-16/CCITT-FALSE: poly 0x1021, init 0xFFFF, refin=false, refout=false, xorout=0; VERSION ile payload sonu arasında hesaplanır. `SEQ` yanıtla eşleştirilir. VERSION=1. SEQ yanıtta korunur. Alıcı yalnızca aşağıdaki komut uzunluklarını kabul eder.

| Komut | İşlev |
|---|---|
| `0x01` | PING, 0 byte |
| `0x02` | RUN_INFERENCE: 784 byte CHW INT8 giriş |
| `0x81` | PONG, 4 byte model kimliği (u32) |
| `0x82` | RESULT: sınıf (u8), 10 logits (i32), core cycle count (u32) |
| `0xFF` | ERROR: hata kodu (u8) |

### İstek ve yanıt kuralları

Bir seferde tek istek gönderilir. RUN verisi 784 adet önceden nicemlenmiş
INT8 bayttır. Alıcı veriyi doğrudan giriş bankasına yazar. CRC geçmeden
start üretilmez. Hata halinde çekirdek sıfırlanır. Hesaplama ve yanıt
sırasında alınan baytlar atılır. Yeni istek için yanıtın bitmesini bekleyin.

PONG, model_artifacts/int8/manifest.json dosyasının SHA-256 özetinin ilk
sekiz onaltılık hanesini little-endian u32 olarak taşır. Bu değer derleme
sırasında sabitlenir. ROM içeriğini çalışma anında yeniden hesaplamaz.
RESULT uzunluğu 45 bayttır. Logit sırası 0–9, çevrim sayısı UART hariçtir.

| Hata | Neden |
|---|---|
| 1 | Sürüm veya komut geçersiz |
| 2 | Komut uzunluğu yanlış |
| 3 | CRC uyuşmuyor |
| 4 | Eksik çerçeve, 10 ms bayt aralığı aşımı veya stop biti hatası |
| 5 | Çekirdek giriş veya başlatma hatası |

Geçersiz başlıkta alıcı hemen hata gönderir. Eksik SEQ alanının alınmamış
baytları sıfırdır. Hatayı izleyen yeni istekte çerçeveyi baştan gönderin.
Python istemcisi yanıt için 500 ms bekler. Zaman aşımında 25 ms sonra yeni
SEQ ile bir kez tekrarlar. Aynı görüntü ikinci kez hesaplanabilir.
Açık FPGA hatası otomatik tekrarlanmaz.

### Çalıştırma

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/ip8.ps1 -Build
.\.venv\Scripts\python.exe -m python.hardware.uart COM5
.\.venv\Scripts\python.exe -m python.hardware.uart COM5 --input image.int8
```

COM5 örnek port adıdır. İlk komut XSim ve Gowin çalıştırır, karta yazmaz.
Son iki komut programlanmış kart gerektirir. CLI önce PONG kimliğini
kontrol eder. Giriş dosyası başlıksız, 784 baytlık model girdisidir.
