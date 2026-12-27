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

**İnsanlar:** 23 çeşit: madenci, oduncu, avcı, taşçı, demirci, balıkçı, hemşire, öğrenci, öğretmen, şoför, terzi, doktor, memur, ihtiyar, anne ve çocuk da var. Meslekler gara göre dağılır; kazma, balta, olta, baston, kitap, sepet ya da lamba taşırlar. Bazıları ikili, üçlü durur.

Gece peronda siviller ve satıcılar azalır, askerler azalmaz.

**Dolaşma:** Herkesin bir işi vardır, kimse kimsenin içinden geçmez (`scripts/station_map.gd`). Trenden inenler hep bir kapıdan çıkar: Korvan'da şehre yürür, öteki garlarda "ŞEHİR" kapısından geçer. Süpürücüler altı ayrı insandan seçilir.

## Gar salonları
Yedi garın hepsine kapıdan yürünür, sahne değişmez. Gişe, bekleme sıraları, büfe, saat, tarife, afişler; gişe memuru, büfeci, oturan, okuyan ve gezinen insanlar.

| Gar | İçeride yalnızca orada olan |
| :-- | :-- |
| Korvan | Avizeli büyük salon, kırmızı halı, Başkanın büstü, bütün hattı gösteren pano, kasabaya açılan arka kapı |
| Temra-2 | Ahşap salon, 1 numaralı türbin, ampullerden "BARAJ IŞIKTIR" yazısı, baraj balıklarının akvaryumu |
| Sevrak-6 | Turnikeler, kart saati, gaz maskesi dolapları, içerinin ve dışarının hava saatleri |
| Tayga-9 | Kütük salon, yanan taş ocak, geyik boynuzları, testereler, uzun ortak masa, kesilmiş gövde |
| Krasna-7 | Lambahane, tavana çekilmiş işçi giysileri, kömürlü vagonet, kafeste kanarya |
| Gorny-3 | Yarım kalmış dev taş baş, tarih ve numara yazılı taş örnekleri, taş kantarı |
| Sektör-9 | Numaralı kapalı odalar, emanet kafesi, sıra sandalyeler ve kürsü, durmuş saat |

Ayar: `station_life.json` içinde `hall` (`parts`, `pictures`, `exhibits`). Kod: `scripts/station_hall.gd`, eşyalar `scripts/hall_pieces.gd`.

## Korvan kasabası
Korvan salonunun arka kapısından **Gar Meydanı**'na çıkılır, sahne değişmez. Ortada feneri yanan Hat İşçisi Anıtı, çevresinde Tarife Dairesi, Yıldız Sineması, dükkânlar, tramvay ve durağı, tezgâhlar, ilan tahtası, telefon kulübesi, arkada iki avlu. Anıtın kaidesine çıkılır. Yaklaşık 40 kişi yaşar. Yedi dükkânın içine girilir → [[Yaşam Sistemi]]. **Gar lojmanı** gece kapı vurulana kadar kilitlidir → [[Sığınak ve Ses]]. Bakılan yerler tek cümle söyler, ipucu taşımaz.

## Öteki kasabalar
Her garın arka kapısı kendi yerleşkesine açılır.

| Kasaba | Yerleşim | Yalnızca orada |
| :-- | :-- | :-- |
| Korvan | Gar Meydanı | Sinema, kitapçı, kıraathane, dinlenme evi |
| Temra-2 · Baraj Mahallesi | Ahşap evler, pazar, donmuş göl, ufukta baraj | Kahvehane, balık tezgâhı, buzda balıkçılar, 1 No'lu çark |
| Sevrak-6 · İşçi Bloğu 3 | Beton bloklar, borular, vardiya otobüsü | İşçi lokantası, kültür köşesinde kâğıt, avluda karaborsa, sansürlü posta |
| Tayga-9 · Tomruk Kampı | Kütük evler, büyük ateş, tomruk yığınları | Pansiyon, av tezgâhı, çam votkası |
| Krasna-7 · Madenci Sırası | Tuğla sıra evler, kuyu kulesi, vagonet yolu | İşçi Kulübü'nün arka salonu, Birahane 84, madenci duvarı |
| Gorny-3 · Taş Sokağı | Taş evler, ocak basamakları, bitmemiş dev baş | Dört masalı lokanta, taş oyuncak tezgâhı |
| Sektör-9 · Kapalı Yerleşim | Çift tel, projektör, barakalar, tören alanı | Dağıtım penceresi, sessiz yemekhane; çocuk yok |

Peronda ve salonda insan uğultusu yok: rüzgâr, uzak ayak sesi, saat, yankı (`tools/gar_sesleri.py`).

## Yeni kasaba eklemek
1. `data/towns.json` içine garın koduyla yeni bir bölüm yaz: meydan, sokaklar, binalar, eşyalar, insanlar, sözler. KORVAN örnektir.
2. `station_life.json` içinde garın `hall` bölümüne `town_door` (arka kapının yeri) ekle.
3. Yeni bir eşya gerekiyorsa `scripts/town.gd` içine `_thing_<ad>` yaz.
4. İçine girilen dükkân: binaya `towns.json` içinde `shop` ver, odayı `rooms` altında tanımla, eşyasını `scripts/shop_rooms.gd` içine `_room_<ad>` olarak yaz. Tezgâhtaki satış `town_life.json` (Korvan: `life.json`) içinde aynı `shop` adıyla bağlanır.
5. Adları `translations.json` içine ekle, `route_test`, `clipping_test` ve `language_test` koş.

## Yeni gar parçası eklemek
`data/station_life.json` içinde garın `features`, `stalls` ve `people` alanları değiştirilir. Binanın yüzü `front` (duvar, pencere, çatı), perondaki eşya `clutter` (`village`, `work`, `army`), lamba rengi `lamp`, ufuk ışığı `glow`, kar tanesi `snow`. Modeller `tools/gar/parcalar.py`, dokular `tools/gar/dokular.py`, yerleşim `scripts/station_builder.gd` ve `station_kit.gd`, insanların davranışı `scripts/station.gd` içindedir.

Bağlantılar: [[Hat Haritası]] · [[Kapı Masası]] · [[Görsel Dil]] · [[Tasarım]]
