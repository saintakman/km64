---
tags: [km64, oynanis]
---
# Vardiya Döngüsü

Bir vardiya yaklaşık **10–15 dakika**. Peron (soğuk, devlet) ile vagon (sıcak, sığınak) arasında gidip gelir.

| Aşama | Süre | Odak | His |
| :-- | :-- | :-- | :-- |
| 1. Genelge | ~1 dk | Kurallar ve örtbas maddesi | Gerginlik |
| 2. Kalkış peronu | ~3–4 dk | Kapı masasında kontrol | Soğuk, devlet |
| 3. İlk nefes + 1. etap | ~3–4 dk | Kapı kapanır, çay, sohbet, sürüş, defter | **Sığınak** |
| 4. Ara durak | ~2–3 dk | Uyandırma, iniş, biniş | Soğuk tekrar |
| 5. 2. etap | ~3–4 dk | Km 64 makası, isteğe bağlı duraklar | Sığınak + tekinsizlik |
| 6. Son durak ve rapor | ~1–2 dk | Gazete, maaş, ceza, şüphe, yükseltme | Sonuçlar |

Bazı vardiyalar gri bir gündüzde geçer, bkz. [[Kampanya Haftaları]].

## Gün sonu
`DKCampaignState.end_day()` günlük bayrakları döndürür ve art arda 3 temiz günde şüpheyi 1 azaltır. Gazete yalnızca bu bayraklarla çağrılır.

## Ara durak sırası
1. Inecekleri kapıya vurarak uyandır
2. İnişleri bitir
3. Kartları manifesto panosundan çek
4. Sonra binişler

Bağlantılar: [[Kapı Masası]] · [[Sürüş]] · [[Seyir Defteri]] · [[Oynanış]]
