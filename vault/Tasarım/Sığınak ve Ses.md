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
Telsiz müziği (Gün 25'te kaybolur), termos ya da semaver, kalorifer, kabin hatıraları (Gün 33'te tehdit altında), yolcu sohbetleri (Gün 29'dan sonra fısıltı). Bkz. [[Aşınma Takvimi]].

## Vagon sohbeti bir kanaldır
Peronda kimse açılmaz. İpuçlarının bir kısmı yalnızca vagonda konuşulur. Bkz. [[İpuçları]].

Bağlantılar: [[Görsel Dil]] · [[Kapı Masası]] · [[Tasarım]]
