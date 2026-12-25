---
tags: [km64, tasarim, gar]
---
# Garlar

Her gar kendi görünümü ve kalabalığıyla kurulur (`data/station_life.json`). Askerler nöbet tutar ve devriye gezer, yakından geçerken başlarıyla seni izler. Satıcılar tezgâhından seslenir, yolcular bekler, oturur, gezinir. Bakıp tıklayınca tek cümle söylerler. Peronda kimse açılmaz, bu sözler ipucu taşımaz.

| Gar | Görünüm |
| :-- | :-- |
| Korvan | Başkent: saat kuleli büyük gar, sundurma, gazete ve çay tezgâhı, apartman blokları, kör hatta yük vagonları |
| Temra-2 | Kasaba: küçük ahşap gar, pişi, balık, yün ve çay tezgâhları, atlı kızak, su kulesi, ufukta baraj |
| Sevrak-6 | Kapalı şehir: dikenli tel, kontrol kapısı, gözetleme kulesi, vardiya kuyruğu, tüten izabe bacaları |
| Tayga-9, Krasna-7, Gorny-3, Sektör-9 | İlk taslak: tomruk, kömür, taşocağı, askerî son durak |

Gece peronda siviller ve satıcılar azalır, askerler azalmaz.

## Gar salonları
Korvan ve Temra-2'nin içine kapıdan yürünür, sahne değişmez. Gişe, bekleme sıraları, büfe, saat, tarife, afişler; gişe memuru, büfeci, oturan, okuyan ve gezinen insanlar. Öteki garların salonu kapalı. Ayar: `station_life.json` içinde `hall`. Kod: `scripts/station_hall.gd`.

Peronda ve salonda insan uğultusu yok: rüzgâr, uzak ayak sesi, saat, yankı (`tools/gar_sesleri.py`).

## Yeni gar parçası eklemek
`data/station_life.json` içinde garın `features`, `stalls` ve `people` alanları değiştirilir. Parçaların modeli `scripts/station_builder.gd`, insanların davranışı `scripts/station.gd`, kutu insanlar `scripts/figure.gd` içindedir. Modeller geçicidir, Faz 1'de değişir.

Bağlantılar: [[Hat Haritası]] · [[Kapı Masası]] · [[Görsel Dil]] · [[Tasarım]]
