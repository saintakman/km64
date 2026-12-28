---
tags: [km64, hikaye, karakter]
---
# Yuri Demski

1914 doğumlu yaşlı yolcu. İkamet Karnesindeki kayıtlı yer `KM64-YRL`, Kayıt Fihristi'nde olmayan bir kod. Yaklaşık dört günde bir biner. Yuri güveni (`yuri_trust`) artık bir finali açmaz, yalnızca sohbetleri etkiler. 1977'de Yeni Şehir'e götürülenlerden geriye kalan adamdır; bunu söylemez.

## Ziyaretler
| Gün | Biniş | Ne olur |
| :-- | :-- | :-- |
| 5 | Temra-2 | Tanışma. *"Sevrak'a... Sevrak-6'ya, pardon."* Km 64'te yavaşlamanı ister, makas durağında pencereden okulu anlatır. Km 64'te yavaşlarsan `CLUE_YURI_VILLAGE_NAME`. |
| 10 | Korvan | Seni tanır. *"Bacası hâlâ sarı mı tütüyor?"* |
| 14 | Temra-2 | 1977'de bir gece karın sarı yağdığını anlatır. Semaver, o gün çay servisi ya da Yuri güveni ≥ 2 gerekir. `CLUE_YELLOW_SNOW_STORY`. |
| 18 | Temra-2 | Ceket astarından yeşil damlı okulun fotoğrafı. Kabine asmanı ister. `KEEPSAKE_VILLAGE_PHOTO`. |
| **21** | Temra-2 | Bileti Krasna-7'ye. *"Krasna-7. Artık Sevrak'ta durmuyorsunuz ya."* **Kırılım: Geçersiz Karne.** Sorgu kartı otomatik açılmaz, sen açarsın. Km 64'te camdaki afişe bakar: *"Bir bavul. Hâlâ bir bavul mu diyorlar?"* (4. iz) |
| 25 | Temra-2 | Bileti Krasna-7'ye. Ranzasında tahliye emri kopyası kalır. Güven şartı yoktur. `CLUE_EVAC_ORDER_COPY`. |
| 30 | Temra-2 | Sıkıyönetim. Askerlerin önünden geçirip yerleştirmen gerekir. |
| **32** | fişsiz | Koridorda, 77'den kalma bavuluyla. *"Beni eve götürür müsün?"* Km 64'te iner, dönüp bakmaz. Bir daha gelmez, fotoğrafı kabinde kalır. |

## Gün 21 seçimleri
| Seçim | Sonuç |
| :-- | :-- |
| Bindir | +1 şüphe, +2 Yuri güveni |
| Reddet | +1 devlet güveni, −2 Yuri güveni, Gün 30'a kadar gelmez |
| İhbar et | +30 R, +2 devlet güveni, Yuri güveni −99, `yuri_reported`. İplik kapanır. |

## Gün 30 seçimleri
- **Kabinde sakla:** +1 şüphe, +1 Yuri güveni
- **Normal yerleştir:** Asker karne isteyebilir (%40)

## Notlar
- Yuri yalnız değildir: aynı koda sahip başka bir kadın da belgede görünür.
- Bölüm 3 seferi Sevrak-6'da durmaz, bu yüzden Gün 21 ve 25'te Krasna-7'de iner. Km 64'ten yine geçer. Bkz. [[Kampanya Haftaları]].

Bağlantılar: [[Yeni Şehir]] · [[Km 64 Köyü]] · [[Finaller]] · [[İpuçları]] · [[Örtbas Maddeleri]]
