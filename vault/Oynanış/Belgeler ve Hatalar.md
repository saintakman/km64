---
tags: [km64, oynanis, belge]
---
# Belgeler ve Hatalar

## Belgeler
| Anahtar | Belge | Görünüm | Aktif |
| :-- | :-- | :-- | :-- |
| `travel_slip` | Yol Fişi (Form Y-7) | Dar, yeşilimsi kâğıt, perforeli koçan kenarı, seri `KV-07/0418` | Bölüm 1+ |
| `residence_card` | İkamet Karnesi | Katlanır karton, iç sayfada vesikalık ve kayıtlı yer damgası | Bölüm 1+ |
| `ministry_pass` | Bakanlık Muafiyet Kartı | Kalın, kabartmalı, köşesi kesik kart | Gün 4+ |
| `duty_permit` | Görev Sevk Kâğıdı | Daktilo yazılı A5 form, tesis kodu kutusu | Bölüm 2+ |

Seri biçimi `KV-07/0418` (1980 öncesi: `KVR-102004`). Yol Fişi kısa adları Latinize edilir (`BRODEK O.`).

## 9 hata türü (`error_excuses.json`)
1. Tarih (Gün 2+)
2. İsim (Gün 3+)
3. Yanlış sefer (759/763, Gün 7+)
4. Süresi dolmuş sevk kâğıdı (Gün 13+)
5. Tesis uyuşmazlığı (Gün 13+)
6. Sahte mühür (**yalnızca UV Lamba varsa** üretilir, Gün 11+)
7. Fotoğraf (`portrait_matches == false`, Gün 9+)
8. Sözlü varış (Gün 8+)
9. **Geldiği yer** (`ERR_ORIGIN_CLAIM`, Gün 8+), bkz. [[Seyir Defteri]]

## Üretici kuralları
- Hedef belge o hafta aktif değilse (`days_config.weeks[].active_docs`) o belge oluşturulmaz ve ona hata eklenmez.
- Öğrenme günlerinde rastgele hata Gün 1 ve 2'de %0, Gün 3'te %25. İlk 3 gün yalnızca işçi ve sıradan vatandaş biner, Gün 6'dan önce rüşvet teklif edilmez (`days_config.day_overrides`).
- Hata oranları: Bölüm 1 %40, 2 %50, 3 %55, 4 %65. Bkz. [[Kampanya Haftaları]].
- Ücret rastgele değil, güzergâha göre `fare_table` ile belirlenir.
- Yolcu ID'si sayaçla verilir.

Bağlantılar: [[Kapı Masası]] · [[Ekonomi ve Yükseltmeler]] · [[Teknik Mimari]]
