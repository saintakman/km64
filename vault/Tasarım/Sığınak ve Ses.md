---
tags: [km64, tasarim, ses, siginak]
---
# Sığınak ve Ses

Oyunun duygusal ekseni: tren bir sığınaktır.

## İlk nefes
Kalkış istasyonunda kapı kapanınca:
1. Rüzgâr sesi aniden boğulur (`Wind` low-pass filtresi)
2. Kalorifer tıkırdar
3. Telsizde alçak sesli müzik başlar (`RadioMusic` seviyesi yükselir)
4. Kamera gevşer (FOV +2), titreme durur

Bu an her gece tekrarlanır ve oyunun küçük ödülüdür. Faz 0'da ilk test edilecek şeydir.

## Peron / vagon karşıtlığı
| Peron (devletin) | Vagon (senin) |
| :-- | :-- |
| Keskin rüzgâr, muhafız silüetleri, sodyum lambası | Boğuk rüzgâr, kalorifer tıkırtısı, turuncu lamba |
| Sorgu tonu, kuyruk, kalkış saati baskısı | Çay, telsizde alçak sesli müzik, kabin hatıraları |
| Yolcular tek kelime eder | Yolcular açılır: işini, karısını, korkusunu anlatır |

## Ses veri yolları (`AudioBus`)
`Wind`, `RailLoop`, `Diesel`, `Heating`, `RadioMusic`, `Foley`.

## Konfor kaynakları
Telsiz müziği (Gün 25'te kaybolur), çay kahve köşesi ve semaver, kalorifer, kabin hatıraları (Gün 33'te tehdit altında), yolcu sohbetleri (Gün 29'dan sonra fısıltı). Bkz. [[Aşınma Takvimi]].

## Makinistin eşyaları
- **Kupa:** emaye, "Uyanık vatandaş uyumaz" ve hiç kapanmayan göz; yazısı uzaktan da okunur. El kulpundan tutar. Çay ya da kahve demliğinden dolar, altı yudum.
- **Sigara:** paketten al, çakmakla yak, sağ tıkla çek, küllükte söndür ya da Q ile yere at. Kendi kendine de yanar.
- **Yer değiştirme:** küllük, paket ve çakmak sağ tıkla konsolda başka yere konur, yerleri bilgisayarda saklanır.
- **Tuvalet:** içtikçe ihtiyaç artar, oyun yalnızca hatırlatır. Cezası yok.
- Hiçbiri puan ya da güç vermez. Ayar: `days_config.train.comforts`. Kod: `scripts/comforts.gd`, `scripts/hand_items.gd`.

## Memurun ailesi
Komodinin üstünde üç kişilik aile fotoğrafı durur, ele alınıp incelenir, her bakışta başka bir cümle okunur. Saat, oyuncak tren, kitaplar, Misha'nın resmi ve duvardaki bütün afiş ve tablolar da incelenir (`data/inspectables.json`). Kabini eve benzeten köşe budur → [[MV-761]].

## Kabini kişiselleştirme
Kasabadan alınan eşya kabinde görünür. Şimdilik battaniye, roman ve kartpostal; sırada yastık, lamba, saat, perde, semaver. Bazılarının tek işi duygusaldır. Gün 33'teki eşya yasağı bunları da kapsar.

## Kabin radyosu
| kHz | İstasyon | Parça |
| :-- | :-- | :-- |
| 648 | Başkent Radyosu | Satie, Gymnopedie No. 1 (kısaltılmış düzenleme) |
| 819 | Halk Konser Saati | Bach, Do majör prelüd |
| 1035 | Kuzey Bölge Radyosu | Kuzey Vardiyası, vals (özgün) |
| 1242 | Demiryolu Gece Bandı | Gece Sevkiyatı (özgün) |
| 1476 | Adı verilmeyen istasyon | Boş Peron, atmosfer (özgün) |

Arada bir yayın kısa süre zayıflar. Gün 25'ten itibaren müzik yok, yalnızca cızırtı. Kayıtların hepsi `tools/radyo_muzikleri.py` ile bizde üretildi: Satie ve Bach'ın telif süresi doldu, ötekiler bu oyun için yazıldı. Ayar: `days_config.train.cab_radio`. Kod: `scripts/cab_radio.gd`.

## Menü ve film müziği
İki özgün parça: `menu.ogg` (yavaş, karanlık; Sovyet sahne müziğini andıran tınılar) ve `sinematik.ogg` (açılış filminin devlet bölümü; evde Satie çalar). ElevenLabs Music ile üretildi, var olan bir parça örnek verilmedi.

## Trenin ve peronun sesi
Ayak sesi tahtada ve karda ayrıdır. Ray takırtısı hızla sıklaşır, rüzgâr kapı kapanınca boğulur, gövde ara sıra gıcırdar. Garda hoparlör konuşur. Hepsi `tools/tren_sesleri.py` ile perdeli tınılardan üretilir, düz gürültü yoktur. Kod: `scripts/atmosphere.gd`.

## Tedirginlik
Her olayın dünyada bir açıklaması vardır, oyunda söylenmez. [[Belirsiz Anlar]] sayısına eklenmez.
- **Peronda izleyen adam:** kalabalıktan ayrı durur, oyuncuya bakar, yanına gelinince gider. *Açıklama:* sivil polis; önceki makinistin yerine geleni izliyor.
- **Kompartıman kapısı:** içeride mırıltı vardır, yaklaşınca kesilir. Kapıda kıpırdamadan beklenirse bir söz duyulur.
- **Akşam vurulan kapı:** rüzgâr kapıyı kapatır, kapı vurulur, açınca kimse yoktur, karda gara giden tek sıra iz vardır. *Açıklama:* önceki makinistin arkadaşı makasçı; onun hâlâ trende olup olmadığına bakmaya geldi, yeni memuru görünce çekindi. İz takip edilirse **gar lojmanında** bulunur, önceki makinisti anlatır ve defterini verir → [[İpuçları]]. İzi sürmek isteğe bağlıdır.
- Ayar ve sözler: `data/atmosphere.json`.

## Korna
Üç sesli bir akor, kodla üretilir. Açık arazide yankısı döner.

## Televizyon karlanması ve kapı
Karlanma süzülmüş, yumuşak ve kısadır; kapı üç kez vurulur. İkisi de kodla üretilir.

## Geçici sesler
Kodla üretilir (`scripts/placeholder_sounds.gd`). Sıvı sesleri düz gürültüden değil, perdesi yükselen baloncuklardan kurulur. Faz 1'de gerçek kayıtlarla değişir.

## Vagon sohbeti bir kanaldır
Peronda kimse açılmaz. İpuçlarının bir kısmı yalnızca vagonda konuşulur. Bkz. [[İpuçları]].

Bağlantılar: [[Görsel Dil]] · [[Kapı Masası]] · [[Tasarım]]
