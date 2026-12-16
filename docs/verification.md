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
