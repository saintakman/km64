---
tags: [km64, oynanis, yasam]
---
# Yaşam Sistemi

GDD v4.3. Oyuncu yalnızca bir treni işletmemeli; o trenin içinde kendisine ait bir hayat kurmalıdır.

## Bir gün
| Parça | Ne olur | Süre |
| :-- | :-- | :-- |
| Sabah | Uyanma, mektup, görev kâğıdı, çay | istediği kadar |
| Vardiya | Belge, sürüş, yolcular → [[Vardiya Döngüsü]] | 12–18 dk |
| Akşam | Maaş, kasaba, alışveriş, aileye para | istediği kadar |
| Gece | Kabin, okuma, radyo, uyku | istediği kadar |

- Gün, oyuncu uyuyunca biter. Saat 00.00'da durur.
- Hiçbir şey yapmadan geçirilen akşam da geçerlidir.
- Gazete gün sonunda gelir ve o günün kararını yazar. O gün ihbar varsa manşet odur.
- İhbar primi (yolcu başına 15 R) maaş kartında ayrı satırdır; gün sonu notu bunu hatırlatır. Bkz. [[Kapı Masası]].
- Gün mesai kartıyla kapanır.

## Gün 1 (oynanıyor)
07:10 uyanma, Vera'nın mektubu → 08:00 Korvan'dan kalkış → 09:00 Temra-2, yolcular iner → görev kâğıdına imza (yat ya da gece seferini kendin sür) → Korvan, maaş → akşam şehirde → yatak → gazete → mesai kartı.

Uyuyunca Gün 2 başlar; 35 günün hepsi oynanır. Bkz. [[35 Gün]].

| Yer | Ne var |
| :-- | :-- |
| Postane | Köye 10, 20 ya da 30 R (soba borusu 30 R) |
| Çay evi | Çay 2 R, çorba 6 R |
| Ekmekçi | Lahanalı çörek 3 R |
| Kitapçı | Roman 14 R, kartpostal 4 R |
| Yüncü tezgâhı | Örgü battaniye 26 R |
| Yıldız Sineması | Bilet 8 R |
| Birahane | Bira 4 R, votka 6 R, sosisli lahana 7 R |
| Kıraathane, arka masa | Bir el kâğıt 5 R, çay 2 R |
| Dinlenme Evi No. 4 | Votka 7 R, perdenin ardı 25 R (ekran kararır) |

Postane, çay evi, ekmekçi, kitapçı, birahane, kıraathane ve dinlenme evinin **içine girilir**, alışveriş tezgâhta yapılır.

## Gece seferi (isteğe bağlı)
Temra-2'de imzadan sonra iki yol var:
- **Yat:** Yedek makinist sürer, akşam Korvan'da uyanırsın.
- **Kendin sür:** 19:20, üç yolcu, +18 R prim. Yolda istediğin an yatabilirsin.

| Yer | Ne olur | Karar |
| :-- | :-- | :-- |
| Km 43 | Merkez: "Km 22'de fener görülmüş, durmayın" | yok |
| Km 36 | Arka kompartımandan tıkırtı: belgesiz genç adam | sakla, para al, ihbar et |
| Km 22 | Hat boyunda fener sallayan hemşire | dur ya da geç, al ya da bırak |
| sonra | Merkez neden durduğunu sorar | yalan, doğru, sus |

Kod: `scripts/return_trip.gd`, `scripts/encounters.gd`; sözler: `data/encounters.json`; test: `tests/evening_test.gd`.

Battaniye, roman ve kartpostal kabinde görünür. Kaynak: `data/life.json`, kod: `scripts/life_day.gd`, test: `tests/life_test.gd`.

## Gün sonu
1. **Kuzeyin Sesi:** klasik devlet gazetesi. Tek satır manşet, noktalı baskılı fotoğraf, düzeltme kutusu, küçük haberler, altta slogan. Metin: `data/newspapers.json` ve `data/life.json` (`newspaper`). Kod: `scripts/newspaper_sheet.gd`. Fotoğraf: `tools/gazete_fotografi.py`.
2. **Mesai kartı:** günün kararları ve parası. Oyuncu kartı basar, 35 kutudan bugünkü delinir, kırmızı "GÜN 1 KAPANDI" damgası iner. Kod: `scripts/shift_card.gd`.

## Aile
Eş Vera, çocuk Misha ve anne köyde. Her mektup para istemez, çoğu sıradan haberdir. Gönderilen ve gönderilmeyen paranın sonucu sonraki mektuplarda görünür, kimse suçlamaz.

## Kasabalar
| Kasaba | Yerleşim | Yalnızca orada |
| :-- | :-- | :-- |
| Korvan | Gar Meydanı | Sinema, kitapçı, kıraathane, dinlenme evi |
| Temra-2 · Baraj Mahallesi | Ahşap evler, pazar, donmuş göl, ufukta baraj | Kahvehane, balık tezgâhı, buzda balıkçılar, 1 No'lu çark |
| Sevrak-6 · İşçi Bloğu 3 | Beton bloklar, borular, vardiya otobüsü | İşçi lokantası, kültür köşesinde kâğıt, avluda karaborsa, sansürlü posta |
| Tayga-9 · Tomruk Kampı | Kütük evler, büyük ateş, tomruk yığınları | Pansiyon, av tezgâhı, çam votkası |
| Krasna-7 · Madenci Sırası | Tuğla sıra evler, kuyu kulesi, vagonet yolu | İşçi Kulübü'nün arka salonu, Birahane 84, madenci duvarı |
| Gorny-3 · Taş Sokağı | Taş evler, ocak basamakları, bitmemiş dev baş | Dört masalı lokanta, taş oyuncak tezgâhı |
| Sektör-9 · Kapalı Yerleşim | Çift tel, projektör, barakalar, tören alanı | Dağıtım penceresi, sessiz yemekhane; çocuk yok |

Akşam ve serbest saatte gezilir. Gün 2'den sonra vardiyada da: tren garda durdukça dükkânlar açık, harcanan dakika şimdilik rötar payından (45 dk) düşer (kalkacak, bkz. [[Yeni Şehir]]). Mallar döneme göre değişir (8–26 yabancı mal, 27'den sonra darlık). Kaynak: `data/town_life.json`.

## Sınırlar
- **Kumar:** bahsi oyuncu koyar, ihtimal yazar, bir gecede en çok 20 R kaybedilir, borç en çok 60 R.
- **Gece hayatı:** küfür ve alkol serbest, devlet propagandası bol. Herkes yetişkindir; çıplaklık ve cinsel sahne yok, ekran kararır. Zorunlu değildir, güç vermez.
- Trene gelen kadın (Lena, 31) geri çevrilebilir, çay da içirilebilir.
- İkisi de yaş sınırını yükseltir.

## On kural
1. Oyuncu bir trenin değil, bir hayatın sahibidir.
2. Kabin evdir.
3. Gün uykuyla biter, saatle değil.
4. Boş akşam da bir akşamdır.
5. Para hiçbir gün her şeye yetmez, ama oyuncuyu ezmez.
6. Her harcama bir seçimdir.
7. Aile bir sayaç değil, insandır.
8. Her kasaba başka bir yerdir.
9. Sosyal hayat ödül makinesi değildir.
10. Ana olay sabit, gerisi kaçırılabilir.

## Fazlar
Zaman → ekonomi → kişisel yaşam → kasabalar → sosyal → kampanya. En büyük risk kapsam.

Bağlantılar: [[Ekonomi ve Yükseltmeler]] · [[Vardiya Döngüsü]] · [[Garlar]] · [[Oynanış]]
