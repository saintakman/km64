---
tags: [km64, hikaye, final]
---
# Finaller

## Üç kırılım
- **Gün 16 — Geçersiz Karne** ([[Yuri Demski]])
- **Gün 24 — Sıkıyönetim Mührü:** Askerler vagonda. Sektör-9 emri ile Kuzey Hattı'nın talebi çatışır.
- **Gün 30 — Son Makas:** Tipide makas kolu fiziksel olarak çevrilir: `main_line` / `side_line` / `rusted_line`.

## Final tablosu
Yüksek öncelikli koşul önce değerlendirilir (`DKCampaignState.resolve_ending()`).

| Öncelik | Final | Koşul |
| :-- | :-- | :-- |
| 100 | **Soruşturma** | şüphe ≥ 7 (kampanya ortasında da) |
| 90 | **Eve Dönüş** (gizli) | ipucu ≥ 5, Yuri güveni ≥ 3, `rusted_line` |
| 80 | Açık Vagon | Kuzey Hattı güveni ≥ 5, `side_line` |
| 70 | Altın Bilet | para ≥ 1200, rüşvet ≥ 4 |
| 60 | Ters Tepen Merhamet | onaylanan sabotajcı ≥ 2 |
| 50 | Liyakat | devlet güveni ≥ 12, şüphe ≤ 1, `main_line` |
| 10 | Sonsuz Vardiya | varsayılan |

## Eve Dönüş
Paslı hat çamların arasından geçer. Temel taşlarının ortasında tek bir kulübe var, sobası sıcak, kimse yok. Yuri iner ve kar üstünde yürüyüp gider. Kabinde onun fotoğrafı asılı kalır. Ertesi sabahki gazete: *"SEFER 761 KM 64'TE HATTAN ÇIKTI — Kurtarma ekipleri aracın boş olduğunu bildirdi."*

## Not
Km 64 makası her haftanın seferinde var, ama Eve Dönüş için Gün 30 seferi Hafta 4 rotasında olmalı. Bkz. [[Kampanya Haftaları]].

Bağlantılar: [[İpuçları]] · [[Belirsiz Anlar]] · [[Şüphe ve İstatistikler]]
