---
tags: [km64, oynanis, belge]
---
# Belgeler ve Hatalar

## Belgeler
| Anahtar | Belge | Görünüm | Aktif |
| :-- | :-- | :-- | :-- |
| `travel_slip` | Yol Fişi (Form Y-7) | Dar, yeşilimsi kâğıt, perforeli koçan kenarı, seri `KV-07/0418` | Hafta 1+ |
| `residence_card` | İkamet Karnesi | Katlanır karton, iç sayfada vesikalık ve kayıtlı yer damgası | Hafta 1+ |
| `ministry_pass` | Bakanlık Muafiyet Kartı | Kalın, kabartmalı, köşesi kesik kart | Hafta 1+ |
| `duty_permit` | Görev Sevk Kâğıdı | Daktilo yazılı A5 form, tesis kodu kutusu | Hafta 2+ |

Seri biçimi `KV-07/0418` (1980 öncesi: `KVR-102004`). Yol Fişi kısa adları Latinize edilir (`BRODEK O.`).

## 9 hata türü (`error_excuses.json`)
1. Tarih
2. İsim
3. Yanlış sefer (759/763)
4. Süresi dolmuş sevk kâğıdı (`min_day` 8)
5. Tesis uyuşmazlığı
6. Sahte mühür (**yalnızca UV Lamba varsa** üretilir)
7. Fotoğraf (`portrait_matches == false`)
8. Sözlü varış
9. **Geldiği yer** (`ERR_ORIGIN_CLAIM`), bkz. [[Seyir Defteri]]

## Üretici kuralları
- Hedef belge o hafta aktif değilse (`days_config.weeks[].active_docs`) o belge oluşturulmaz ve ona hata eklenmez.
- Hata oranları: Hafta 1 %40, 2 %50, 3 %55, 4 %65. Bkz. [[Kampanya Haftaları]].
- Ücret rastgele değil, güzergâha göre `fare_table` ile belirlenir.
- Yolcu ID'si sayaçla verilir.

Bağlantılar: [[Kapı Masası]] · [[Ekonomi ve Yükseltmeler]] · [[Teknik Mimari]]
