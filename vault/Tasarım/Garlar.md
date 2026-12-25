---
tags: [km64, tasarim, gar]
---
# Garlar

Her gar kendi görünümü ve kalabalığıyla kurulur (`data/station_life.json`). Askerler nöbet tutar ve devriye gezer, yakından geçerken başlarıyla seni izler. Satıcılar tezgâhından seslenir, yolcular bekler, oturur, gezinir. Bakıp tıklayınca tek cümle söylerler. Peronda kimse açılmaz, bu sözler ipucu taşımaz.

| Gar | Görünüm |
| :-- | :-- |
| Korvan | Başkent: saat kuleli büyük gar, sundurma, gazete ve çay tezgâhı, apartman blokları, kör hatta yük vagonları |
| Temra-2 | Kasaba: yeşil ahşap gar, oymalı pencereler, pişi, balık, yün ve çay tezgâhları, atlı kızak, su kulesi, pencereleri yanan kütük evler, ufukta baraj |
| Sevrak-6 | Kapalı şehir: beton gar, beyaz soğuk lambalar, dikenli tel, kontrol kapısı ve bariyer, gözetleme kulesi, vardiya kuyruğu, kızıl ufukta izabe bacaları |
| Tayga-9 | Orman: kütük gar, hattın iki yanında çamlar, istiflenmiş tomruk, iki ev, en yoğun kar |
| Krasna-7 | Maden: tuğla gar, isli peron, kömür yığınları, kuyu kulesi, yük vagonları, kontrol kapısı |
| Gorny-3 | Taşocağı: taş gar, taş yığınları ve elek, kontrol kapısı, gözetleme kulesi |
| Sektör-9 | Askerî son durak: koyu beton gar, beyaz lambalar, askerî kamyonlar, sandıklar, dikenli tel, gözetleme kulesi, fabrika bacaları |

Bütün garlar aynı parça takımıyla kurulur: Blender'da kodla üretilen modeller ve kendi dokularımız (`tools/gar/`). Kar tutan çatı ve saçaklar, buzlar, ışığı görünen lambalar, ateş yanan variller, sis, yağan kar, ufukta her garın kendi ışığı.

Gece peronda siviller ve satıcılar azalır, askerler azalmaz.

## Gar salonları
Korvan ve Temra-2'nin içine kapıdan yürünür, sahne değişmez. Gişe, bekleme sıraları, büfe, saat, tarife, afişler; gişe memuru, büfeci, oturan, okuyan ve gezinen insanlar. Öteki garların salonu kapalı. Ayar: `station_life.json` içinde `hall`. Kod: `scripts/station_hall.gd`.

Peronda ve salonda insan uğultusu yok: rüzgâr, uzak ayak sesi, saat, yankı (`tools/gar_sesleri.py`).

## Yeni gar parçası eklemek
`data/station_life.json` içinde garın `features`, `stalls` ve `people` alanları değiştirilir. Binanın yüzü `front` (duvar, pencere, çatı), perondaki eşya `clutter` (`village`, `work`, `army`), lamba rengi `lamp`, ufuk ışığı `glow`, kar tanesi `snow`. Modeller `tools/gar/parcalar.py`, dokular `tools/gar/dokular.py`, yerleşim `scripts/station_builder.gd` ve `station_kit.gd`, insanların davranışı `scripts/station.gd` içindedir.

Bağlantılar: [[Hat Haritası]] · [[Kapı Masası]] · [[Görsel Dil]] · [[Tasarım]]
