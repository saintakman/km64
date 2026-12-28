---
tags: [km64, oynanis, sistem]
---
# Şüphe ve İstatistikler

## Şüphe eşikleri
| Şüphe | Sonuç |
| :-- | :-- |
| 2 | İhtar |
| 4 | Müfettiş biner ve seyir defterini okur |

Art arda **3 temiz günde** şüphe 1 azalır (`end_day()`).

Merkez günde **tek rapor** yazar: aynı gün kaçan belge hataları şüpheyi en çok 1 artırır (`campaign.json`, `mistakes.per_day`).

## İstatistikler (`DKCampaignState`)
- `money`: para (R)
- `suspicion`: şüphe
- `state_trust`: devlet güveni
- `yuri_trust`: Yuri güveni
- Kuzey Hattı güveni
- `bribes_taken`: alınan rüşvet
- onaylanan sabotajcı sayısı
- ipucu listesi (`grants_clue`, `revoke_clue`; aynı ipucu iki kez sayılmaz)
- bayraklar: günlük (`news_flag`, `end_day()` ile döner) ve kalıcı

## `apply_outcome`
Seçimlerin sonucu bir sözlükle verilir:
```gdscript
state.apply_outcome({"money": 150, "suspicion": 1, "bribes_taken": 1, "news_flag": "mila_passed"})
state.apply_outcome({"yuri_trust": 1, "grants_clue": "CLUE_YURI_VILLAGE_NAME"})
```

## Tutuklanma yok
Şüphe yalnızca baskıyı artırır; oyuncu her durumda finali görür. `upgrades_and_events.json` içindeki `arrest` eşiği erişilmez bir sayıdır (9999), kod değişmedi.

## Finalle bağ
Tek final var ve koşulu yok. Bkz. [[Finaller]].

Bağlantılar: [[Örtbas Maddeleri]] · [[Teknik Mimari]] · [[Oynanış]]
