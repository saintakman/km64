---
tags: [km64, tasarim, ses, siginak]
---
# Sığınak ve Ses

Oyunun duygusal ekseni: tren bir sığınaktır.

## İlk nefes
Kalkış istasyonunda kapı kapanınca:
1. Rüzgâr sesi aniden boğulur (`Wind` low-pass filtresi)
2. Kalorifer tıkırdar
3. Telsizde alçak sesli müzik başlar (`RadioMusic` seviyesi yükselir)
4. Kamera gevşer (FOV +2), titreme durur

Bu an her gece tekrarlanır ve oyunun küçük ödülüdür. Faz 0'da ilk test edilecek şeydir.

## Peron / vagon karşıtlığı
| Peron (devletin) | Vagon (senin) |
| :-- | :-- |
| Keskin rüzgâr, muhafız silüetleri, sodyum lambası | Boğuk rüzgâr, kalorifer tıkırtısı, turuncu lamba |
| Sorgu tonu, kuyruk, kalkış saati baskısı | Çay, telsizde alçak sesli müzik, kabin hatıraları |
| Yolcular tek kelime eder | Yolcular açılır: işini, karısını, korkusunu anlatır |

## Ses veri yolları (`AudioBus`)
`Wind`, `RailLoop`, `Diesel`, `Heating`, `RadioMusic`, `Foley`.

## Konfor kaynakları
Telsiz müziği (Gün 25'te kaybolur), çay kahve köşesi ve semaver, kalorifer, kabin hatıraları (Gün 33'te tehdit altında), yolcu sohbetleri (Gün 29'dan sonra fısıltı). Bkz. [[Aşınma Takvimi]].

## Makinistin eşyaları
- **Propaganda bardağı:** emaye, "Uyanık vatandaş uyumaz" ve hiç kapanmayan göz. Çay ya da kahve demliğinden dolar, altı yudum.
- **Sigara:** paketten al, çakmakla yak, sağ tıkla çek, küllükte söndür. Kendi kendine de yanar.
- **Tuvalet:** içtikçe ihtiyaç artar, oyun yalnızca hatırlatır. Cezası yok.
- Hiçbiri puan ya da güç vermez. Ayar: `days_config.train.comforts`. Kod: `scripts/comforts.gd`, `scripts/hand_items.gd`.

## Geçici sesler
Kodla üretilir (`scripts/placeholder_sounds.gd`). Sıvı sesleri düz gürültüden değil, perdesi yükselen baloncuklardan kurulur. Faz 1'de gerçek kayıtlarla değişir.

## Vagon sohbeti bir kanaldır
Peronda kimse açılmaz. İpuçlarının bir kısmı yalnızca vagonda konuşulur. Bkz. [[İpuçları]].

Bağlantılar: [[Görsel Dil]] · [[Kapı Masası]] · [[Tasarım]]
