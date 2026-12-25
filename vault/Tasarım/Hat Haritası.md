---
tags: [km64, tasarim, harita]
---
# Hat Haritası

Tek hat, **362 km**, Korvan'dan kuzeye. Kilometre direkleri Korvan garından sayılır. Kaynak: `route_map.json`, `docs/KM64_hat_semasi.svg`.

## İstasyonlar
| İstasyon | Km | Biyom | Not |
| :-- | :-- | :-- | :-- |
| Korvan | 0 | Bozkır | Başkent bağlantısı, büyük peron |
| Temra-2 | 50 | Bozkır | Hidroelektrik kasabası, Yuri hep buradan biner (Gün 10 hariç) |
| **Km 64** | 64 | Bozkır | Donmuş Makas #12, kulübe, doğuya 6 km paslı yan hat |
| Sevrak-6 | 108 | Bozkır | Kapalı şehir, izabe tesisi (1980 öncesi adı Sevrak) |
| Tayga-9 | 176 | Tayga | |
| Krasna-7 | 231 | Tayga | Kapalı bölge, kömür ocağı |
| Gorny-3 | 305 | Dağ | Viyadük ve tünel sonrası |
| Sektör-9 | 362 | Kapalı bölge | Hattın sonu |

## Hat kenarı köyler (durulmaz, deftere yazılabilir)
Varnitsa 14 · Lomka 41 · Sedovo 57 · Kedrovka 131 · Ust-Belo 152 · Zarechye 198 · Kamenets 252 · Vysoka 296 · Baraka-3 322 · Kolonya 11 349

`ERR_ORIGIN_CLAIM` kaynağı. Bkz. [[Seyir Defteri]].

## İsteğe bağlı duraklar (camdan fark edilir, haritada yok)
Posta Kutusu 22 · Mavi Lamba 38 · Bozkır Çıkıntısı 86 · Gözlem Kulübesi 160 · Makas Odası 190 · Telefon Kulübesi 268 · Viyadük Başı 286 · Donmuş Bekleme Odası 330 · Ray Kulübesi 341

## Yol boyu
Garların arası da kuruludur (`scripts/line_scenery.gd`). Köyler bölgeye göre değişir: bozkırda ve taygada kütük evler, sanayi bölgesinde barakalar. Aralarda 17 çeşit küçük yer: kar siperi, hemzemin geçit, donmuş göl ve balıkçı, terk edilmiş vagon, korkuluk, yol kenarı ikonu, çığ siperi, boru hattı. Km 277,5–284,5 kemerli taş viyadük, Km 298–301 tünel; ikisinde de trenden inilmez. Dokuz isteğe bağlı durakta ve Km 276'daki sinyal kulübesinde inip bakılacak bir şey var.

## Yavaşlama bölgeleri
Km 64 makası (62–65, 30 km/s) ve viyadük (274–288, 40 km/s). Bkz. [[Sürüş]].

## Haritalar
**Resmî harita** (kabinde) paslı yan hattı ve Km 64 Yerleşkesi'ni göstermez. **Tasarımcı haritası** gösterir. Aradaki fark bir ipucudur. Bkz. [[Km 64 Köyü]].

## Oyundaki harita
Dört sıraya bölünmüş ferah tablo: bölge adları sıraların arasında, işaret araçları altta. M tuşu ya da idare odasındaki duvar haritası açar. **Resmî haritadır:** canlı konum, garlar, köyler ve yavaşlama bölgeleri var; paslı yan hat, Km 64 Yerleşkesi ve isteğe bağlı duraklar yok. Oyuncu çarpı, daire, soru ve ünlem koyup siler, işaretler duvardaki haritayla ortaktır. İşaretler oyunla birlikte kaydedilir. Kod: `scripts/route_chart.gd`, `map_menu.gd`, `route_marks.gd`.

Gara tıklamak **ışınlar**: tren o garda durur, kapı açılır, oyuncu perondadır; saat ilerlemez, otomatik kayıt yazılmaz. Garları denetlemek içindir.

## Teknik
`DKDataLoader.settlements_between(from_km, to_km)` o geceki köyleri, `station_km(code)` istasyon km'sini verir. `WorldScroller` chunk'ları km'ye göre yerleştirir.

Bağlantılar: [[Garlar]] · [[Kampanya Haftaları]] · [[Tasarım]]
