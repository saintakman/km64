# Km 64 — Ana Oyun Tasarım Dokümanı (GDD v4.5)

**Belge sürümü:** v4.5 (v4.4 + "Yeni Şehir" hikâyesi). Bu numara belgeye aittir, oyunun sürümü değişmedi. Dosya adı bağlantılar bozulmasın diye aynı kaldı.
**Çalışma başlığı:** *Km 64*
**Tür:** Birinci şahıs belge inceleme ve yaşam simülasyonu · tek kişilik tren seferi · distopik atmosfer
**Platform:** PC (Steam) · **Motor:** Godot 4.x
**Kampanya:** 35 günlük "Kış Tarifesi" (4 bölüm / 4 biyom; A ve B kapsam katmanları)
**Tahmini süre:** yalnızca vardiyalar 7–10 saat; akşamlar oyuncunun seçimine göre eklenir

> **Tanıtım:** *Peronda devletin kuralları var. Kapıyı kapattığında ise yalnızca kalorifer, çay ve telsizden gelen alçak sesli bir şarkı. Otuz beş gece boyunca devlet bu küçük sıcak yere yavaş yavaş girecek.*

---

## 0. v4.0 – v4.5'te Ne Değişti?

- **v4.5 — Yeni Şehir:** Ana hikâye değişti (§4F). Memurluk devletin iş ve konut kurasından çıkar. Kurayı kazanan aileler trenin arkasına bağlanan 761-K ile Yeni Şehir'e gider, damgayı oyuncu basar. Yedi iz, beş kura vagonu.
- **v4.5 — Tek final:** Yedi final kalktı. Son kura seferinde Vera ile Misha haber vermeden gelir, oyun damga havadayken biter (§11).
- **v4.5 — Tutuklanma yok:** Şüphe yalnızca ihtar ve müfettiş getirir (§9).
- **v4.5 — Aile hattın üstünde değil:** Varnitsa güneyde, ayrı bir hatta, iki günlük yoldadır. Km 14'teki köyün adı Berezna oldu (§5E, §14).
- **v4.5 — Süre baskısı kalkıyor (kod bekliyor):** Kalkış sayacı, rötar ve bekleme cezası kalkacak; olayları gün değil yer başlatacak (§4F).

- **v4.4 — 35 günün hepsi oynanır:** Gün sınırı kalktı. Her günün genelgesi, telsizi, yolcuları, sahnesi, gazetesi ve gün sonu notu var (§5C, §12). (Yedi final v4.5'te teke indi.)
- **v4.4 — Dünya atlası:** Bayrak, arma, Devlet Konseyi Başkanı Pavel Makarov, dört komşu ülke, aile köyü Varnitsa ve 35 günlük siyasi akış (§9).
- **v4.4 — Yedi kasaba:** Her garın arkasında girilen dükkânları olan bir yerleşke (§5D).
- **v4.4 — Yol:** On köyün her biri kendi düzeninde; 35 çeşit yol kenarı sahnesi ve durulup konuşulan 17 rastgele karşılaşma (§14).
- **v4.4 — Denge:** Aynı gün kaçan belge hataları şüpheyi en çok 1 artırır; (§9).

- **v4.3 — Yaşam:** Oyuncu yalnızca tren işletmez, trenin içinde yaşar. Gün dört parçadır: sabah, vardiya, akşam, gece. Gün, oyuncu uyuyunca biter (§5).
- **v4.3 — Ekonomi:** Para dört yere gider: kendine, ailene, trene, kasabaya (§10). Aile mektup yazar (§5E).
- **v4.3 — Kasabalar:** Yedi kasabanın her biri ayrı bir yer. Önce Korvan ve Temra-2 (§5D).
- **v4.3 — İlk tam gün:** Gün 1 baştan sona oynanır, gazeteyle biter (§12).
- **v4.3 — Giriş:** Yeni açılış filmi: bizim memur, yoksul evi, görev emri, sonra devletin güneşli filmi (§2E).
- **v4.3 — Ferah tren:** Koridor, tavan ve ön cam büyüdü (§2A).

- **v4.2 — 35 gün:** Kampanya 30 günden 35 güne çıktı. Eski Gün 3 ve sonrasındaki bütün olaylar 5 gün ileri kaydı.
- **v4.2 — Öğrenme günleri:** İlk 3 gün yalnızca mekanikleri öğretir. Viktor Gün 4, Yuri Gün 5, Mila Gün 6'da gelir (§12).
- **v4.2 — 4. Kompartıman açık:** Kilitli değil, normal bir yolcu kompartımanı. Devlet Gün 15'ten itibaren bazı geceler ona el koyar.
- **v4.2 — Oyunun girişi:** Ana menü, propaganda haber filmi, Korvan'a yanaşırken başlayan öğretici (§2E). Kapı masasına kural kitapçığı, sorular ve bavul arama geldi (§6C). İlk iki garın içine girilir (§2D).
- **v4.2 — Üç vagon:** Tren tek gövdeden üç vagona çıktı: önde idare vagonu, arkada dörder kompartımanlı iki yatak vagonu. Toplam 16 ranza. Tuvalet, çay kahve köşesi, sigara, bardak ve işaretlenebilir harita eklendi (§2A, §3B).
- **v4.2 — Kalkış süresi:** Yolcuların arketipe göre bekleme sabrı kalktı, yerine trenin kalkış saati geldi (§6).
- **v4.2 — Nöbet Devri:** Zaman atlama eğitim bitince, Gün 4'te açılır (§8).
- **v4.2 — Belge çeşitliliği:** 4 belge türü 6'ya çıktı. Yabancıların belgesi ayrı, iki belge sahteleri çıktığı için yenisiyle değişiyor (§6).
- **v4.2 — Bölüm:** Kampanyanın dört parçası artık "hafta" değil "bölüm" (12 + 7 + 8 + 8 gün). `data/` içinde `weeks` adıyla durur.

- **Doğaüstü öğeler çıktı.** "Hep boş 4. Kompartıman" ve yıllar geçtikçe fişi yenilenen Yolcu #0 kaldırıldı. Zorlamaydı: dünyanın içinde bir sebepleri yoktu.
- **Tekinsizlik artık devletin sildiği şeylerden doğuyor.** Merkezde haritadan silinen Km 64 köyü ve o köyden kalan yaşlı Yuri Demski var.
- **Tren bir sığınak.** Oyunun duygusal ekseni bu sığınağın 35 gün içinde elden gitmesi (§3).
- **4. Kompartıman** gizemli olmaktan çıktı, distopik oldu (v4.0'da kilitli "hizmet kompartımanı"ydı, v4.2'de açıldı).
- **Biniş ve seyir defteri** mekanikleri tanımlandı (§6, §7).
- **Yavaş sürmeye zorlamıyor.** Gündelik gözlemler normal hızda yapılıyor, her seferde bir tarife payı var, kritik anlar doğal yavaşlama bölgelerinde (§8).
- Oyunun adı *Km 64* oldu (önceki çalışma adları: HAT-803, Dördüncü Kompartıman, Gece Motoru).
- **v4.1:** Hattın coğrafyası sabitlendi (`route_map.json`, `docs/KM64_hat_semasi.svg`); Gün 1 tarifesi km'lerle tutarlı hâle getirildi (§14).

---

## 1. Yüksek Konsept ve Ton İlkeleri

1987 kışı, *Kuzey Birleşik İşçi Cumhuriyeti*. Personel kesintileri yüzünden Sefer 761'i tek bir memur işletiyor: sen. Ailen köyde; sen başkente memur olmaya geldin ve önceki makinistin yerine, devletin kurasıyla atandın. Tren aynı zamanda evin. Üç vagonlu MV-761 motorlu yataklı treni sürüyor, yolcuların belgelerini kapıda kontrol ediyor, onları ranzalarına yerleştirip inecekleri yerde uyandırıyorsun.

**Ton ilkeleri (`world_arc.json → meta.tone_rules`):**
1. **Doğaüstü bir şey olmaz.** Tekinsizlik, devletin yeniden adlandırdığı, sildiği ve susturduğu şeylerden doğar.
2. **En fazla üç belirsiz an.** Her birinin dünyanın içinde makul bir açıklaması vardır ve oyun hiçbirini doğrulamaz (§4C).
3. **Peron devletin, vagon senin.** Vagonun içindeki her yeni kısıtlama oyuncuya bir kayıp gibi hissettirmeli.
4. **Göster, anlatma.** Hikâye belgelerde, gazete küpürlerinde, telsiz cızırtısında ve vagon sohbetlerinde anlatılır. Kimse oturup 1977'yi tek bir metinle anlatmaz.
5. **Bürokrasi ve insan.** Kâğıttaki kural ile karşıdaki insan arasındaki gri alan oyunun asıl konusu.

---

## 2. Araç, Görsel Stil ve Kamera

### A. MV-761
- **Üç vagon**, aralarında körüklü geçit. Baştan sona yürünür.
  - *761-1, idare vagonu:* tek kişilik kabin, biniş girişi, tuvalet, çay kahve köşesi, idare odası (masa, dolap, duvarda hat haritası). Tuvalet çay köşesinin yanındadır; yerine yatak bölümü genişledi, kabinle arasına çekilen bir perde geldi.
  - *761-2 ve 761-3, yatak vagonları:* 1–4 ve 5–8. kompartımanlar. Her kompartımanda 2 ranza var.
- **Ölçüler:** Gövdenin içi 3,5 m geniş, tavan 2,55 m, koridor 1,6 m. Yanlardan ve tavandan basıklık hissi vermemeli. Ray açıklığı, dış gövde ve garların peron kenarı bu ölçüye uyar.
- **Ön cam:** Konsolun üstünden tavana yakın yere kadar açıktır; koltuktan ray görünür.
- **Konsol tek parçadır:** Düz masa, hafif eğimli tuş yüzü, arkasında dik gösterge yüzü. Hız, basınç, saat ve km sayacı bu yüze gömülüdür, rayın önünü kesmez. On iki tuş dört öbektedir (ışık, cam ve hava, fren ve ray, kapı ve merkez); her tuşun simgesi ve adı vardır. Hız kolu yarıklı bir tamburdan çıkar, kademeleri tamburun üstünde yazar. Radyo oturulan yerden uzanılacak mesafededir.
- **Memurun köşesi:** Gardırobun kapakları sürgülüdür. Kabin perdesi ve yatağın yanındaki pencerenin perdesi elle çekilir, kumaş yürüyünce ve tren sallanınca oynar.
- **Görev kâğıdı ve posta gözü:** Biniş kapısının karşısındaki duvarda. Mektup burada bulunur, vardiya burada imzayla biter.
- **Sekiz kompartıman da yolcular için: 16 ranza.**
- **Boş bölme yoktur:** bölmeler vagonları uçtan uca doldurur. Kabin, girişin yanından tuvalete kadar uzanır; orada makinistin yatağı, gardırobu, komodini, aile fotoğrafı, sobası ve askısı vardır. Tek boş yer trenin en sonundaki sahanlıktır.
- **Dış görünüş:** Sovyet **ER9** banliyö trenine benzer: yuvarlak burun, iki büyük ön cam ve köşe camları, çatıda tek büyük far, yeşil yivli gövde, turuncu kuşaklar, gri kar önlüğü, kubbeli gri çatı. Motoru dizeldir, pantografı yoktur. Gerçek trenin armaları ve seri yazıları kullanılmaz; üstünde yalnızca 761 yazar.
- **Kompartıman kapıları** koridor yüzündeki pirinç rayda asılıdır; açılınca duvarın önünde, görünür kalır.
- **Biniş kapısı** yalnızca idare vagonundadır. Katlanır masa kapalıyken içeride, kapının yanındaki duvarda asılı durur; kapı ağzına yalnızca masa açılınca gelir.
- **4. Kompartıman:** Kilidi yok, baştan beri sıradan bir yolcu kompartımanı. Gün 15'ten itibaren devlet bazı geceler ona el koyar ve muhafız eşliğinde birini taşır. O gece kapı yine kilitli değildir, ama sana yaklaşmaman söylenir ve ranza 14'e düşer. Gördüğün tek şey koridor aynasındaki görüntüdür.
- **Temel ekipman (Gün 1):**
  - *Sabit Hız Kolu:* Hızı korur, kırmızı sinyalde ve makas yaklaşımında kendiliğinden bırakır.
  - *Uyanıklık Zili:* Kabin boşken 90 sn'de bir çalar; 30 sn içinde susturulmazsa acil fren ve rötar.
  - *Kabin Koridor Aynası:* Gece kapıları dinleyen muhbiri, 4. Kompartımana girip çıkanları ve kompartımanından çıkmaması gereken yolcuyu bu aynadan görürsün.

### B. Görsel Dil
- PS1 low-poly, nearest-neighbor dokular, düşük iç çözünürlük, Bayer dithering.
- **İç mekân:** Krem-okra bakalit kabin, mavi-gri linolyum, pirinç kenar şeridi, turuncu okuma lambaları, laminat kaplama.
- **Dış mekân:** Kurşuni gece, sodyum-turuncu peron lambaları, şablon (stencil) yazılı tabelalar, siyah-beyaz km direkleri.
- **Gündüz seferleri:** Güneşsiz, düz gri gök, yoğun sis, sönük lambalar, soluk renkler. Gündüz de iç ısıtmaz: tek sıcak renk yine vagonun içidir.
- **Tuşlu konsol:** Hız kolunun solunda, sol panelin ortasında altı şalter ve altı düğme. Her birinin gerçek bir işi vardır (`data/train_systems.json`). Gri çelik ve pirinçtir (koyu yeşil konsol ve kırmızı acil düğme yasağı sürer).
- **Belgeler:** Her belgenin kendi kâğıdı var (§6B). Mühürler mor anilin mürekkebiyle basılı. Kuzey Hattı'nın işareti kırık makas.

| Tuş | Ne yapar |
| :-- | :-- |
| Ön far | Farı açar, kapatır |
| Vagon ışıkları | Bütün vagonları karartır; merkez fark eder |
| Cam ısıtma | Kapalıysa ön cam buz tutar |
| Kabin havalandırması | Vantilatör döner |
| Kompresör | Havayı doldurur. Basınç düşerse fren zayıflar, korna çalmaz |
| Kar küreyici | Trenin önündeki kar kanadı iner |
| Silecek | Ön camdaki karı siler |
| Kum püskürtme | Fren kısa süre daha iyi tutar |
| Kapı kilidi | Biniş kapısını kilitler |
| Zil ve lamba sınaması | Zil çalar, bütün lambalar yanar |
| Merkez çağrısı | Telsizden merkez cevap verir |

**Korna:** Kabindeki ipten ya da **H** ile çalınır, hava harcar. Garda biri karşılık verir, açık arazide yankısı döner.

**Yazılar:** Piksel fontlar kalktı. Menü, tabela ve kitapçık ve bütün ekran yazıları Barlow; mektup, karne, yol fişi, görev kâğıdı ve pusula daktilo gibi Courier Prime, el yazıları Caveat, gazete Old Standard. Yazı ve menüler pencerenin kendi çözünürlüğünde çizilir, iri piksel yalnızca üç boyutlu görüntüdedir (`scripts/retro_screen.gd`, `scripts/type_face.gd`).

**Ekran arayüzü (Sessiz):** Kutu ve çerçeve yok, sahnenin üstünde ince beyaz yazı var. Ekranda sürekli yalnızca saat durur. **Tab** günü, görevi, parayı ve tuşları açar; görev ya da para değişince kendiliğinden kısa süre görünür. Sürerken hız, kol ve sıradaki garın çizgisi eklenir. Konuşma, üstünde konuşanın adıyla altyazı gibi çıkar. Esc ekranı, ana menü, kayıtlar ve sürüş göstergesi **hat çizgisi** kullanır: her seçenek bir durak, seçim oraya kayan kırmızı trendir; ilerlemeyi silebilen seçenekler kesik raydadır, boş yuva soluk duraktır. Konuşma ve kapı masasında hat çizgisi kullanılmaz; seçili satırın altı çizilir. Kâğıtlar (mektup, görev kâğıdı, pusula) gerçek kâğıt gibi durur. Kod: `scripts/quiet_hud.gd`, `scripts/quiet_button.gd`, `scripts/line_track.gd`, `scripts/menu_style.gd`.

**Açılış ekranı ve ikon:** Gündüz, sisin içinde karlı çamlar ve aralarından gelen tren; üstte ince **Km 64**, altında "Sefer 761, 1987 kışı". Menü altta tek sıradır. Üstüne kar yağar. Resim oyunun içinden çekilir, dışarıdan görsel kullanılmaz. Resmin üstünde ana menü durur (§2E). İkon aynı burnun piksel çizimidir.

**Tablolar ve afişler:** Trende, gar cephelerinde ve gar salonlarında devletin afişleri, manzara tabloları ve genelgeler asılıdır. Hepsi bizim çizimimizdir (`tools/afisler.py`), gerçek afiş ya da amblem kopyalanmaz. 22 afiş ve 5 tablo var; trende aynı afiş iki kez asılmaz.

**Asma kuralı:** Hiçbir tablo ya da tabela duvara, pervaza, direğe girmez, önünü sabit bir şey kapatmaz. `tests/clipping_test.gd` bütün garlarda ve trende hepsini tek tek ölçer.

### C. Kamera
Bakış açısı 80° (ayarlardan 65–100 arası değişir). Birinci şahıs. Shift basılıyken koşulur (4,2 m/s, yürüme 1,9 m/s), yorulma yoktur. Ctrl basılıyken eğilinir (1,0 m/s); üstünde tavan varken doğrulunmaz. Trene dışarıdan bakış (V) yalnızca oyuncu trenin içindeyken açılır; kamera trenin gövdesine girmez, yanına dayanır. Peronda kamera hafif titrer ve omuzlar kalkık durur. Kapı kapanınca kamera gevşer (FOV +2) ve titreme durur. Bu, sığınak hissinin bedensel karşılığı.

### D. Garlar ve Peron Hayatı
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

**Dolaşma:** Herkesin bir işi vardır: tarifeye bakar, sıraya girer, ateşte ısınır, birini uğurlar. İnsanlar birbirinin ve eşyanın içinden geçmez; oyuncu da insanların, tezgâhların ve çitlerin içinden geçemez. Yolcuların bir kısmı kompartımanına girince kapısını kapatır. Konuşmada sıradaki söz bir saniye, oda kapıları yarım saniye bekletir. Kalabalık garın karakterine göre azaltıldı. Trenden inenler hep bir kapıdan çıkar: Korvan'da şehre yürür, öteki garlarda salonun ya da çitin "ŞEHİR" kapısından geçer. Süpürücüler altı ayrı insandan seçilir.

**İnsanlar:** 23 çeşit: madenci, oduncu, avcı, taşçı, demirci, balıkçı, hemşire, öğrenci, öğretmen, şoför, terzi, doktor, memur, ihtiyar, anne ve çocuk da var. Meslekler gara göre dağılır; kazma, balta, olta, baston, kitap, sepet ya da lamba taşırlar. Bazıları ikili, üçlü durur.

**Gar salonları:** Yedi garın hepsine kapıdan yürüyerek girilir, sahne değişmez. İçeride gişe, bekleme sıraları, büfe, saat, tarife ve afişler var. Gişe memuru, büfeci, oturan, okuyan ve gezinen insanlar yaşar, bakıp tıklayınca tek cümle söylerler.

| Gar | İçeride yalnızca orada olan |
| :-- | :-- |
| Korvan | Avizeli büyük salon, kırmızı halı, Başkanın büstü, bütün hattı gösteren pano, kasabaya açılan arka kapı |
| Temra-2 | Ahşap salon, 1 numaralı türbin, ampullerden "BARAJ IŞIKTIR" yazısı, baraj balıklarının akvaryumu |
| Sevrak-6 | Turnikeler, kart saati, gaz maskesi dolapları, içerinin ve dışarının hava saatleri |
| Tayga-9 | Kütük salon, yanan taş ocak, geyik boynuzları, testereler, uzun ortak masa, kesilmiş gövde |
| Krasna-7 | Lambahane, tavana çekilmiş işçi giysileri, kömürlü vagonet, kafeste kanarya |
| Gorny-3 | Yarım kalmış dev taş baş, tarih ve numara yazılı taş örnekleri, taş kantarı |
| Sektör-9 | Numaralı kapalı odalar, emanet kafesi, sıra sandalyeler ve kürsü, durmuş saat |

**Kasaba:** Korvan salonunun arka kapısından **Gar Meydanı**'na çıkılır, sahne değişmez. Ortada feneri yanan Hat İşçisi Anıtı, çevresinde Tarife Dairesi, Yıldız Sineması, dükkânlar, tramvay ve durağı, tezgâhlar, ilan tahtası, telefon kulübesi, arkada iki avlu. Anıtın kaidesine çıkılır. Yaklaşık 40 kişi yaşar. Postane, çay evi, ekmekçi, kitapçı, birahane, kıraathane ve Dinlenme Evi No. 4'ün içine girilir: tezgâh, raflar, esnaf ve müşteri vardır, alışveriş tezgâhta yapılır. Gar lojmanı da buradadır (§6C2). Bakılan yerler tek cümle söyler, ipucu taşımaz.

**Öteki kasabalar:** Her garın arka kapısı kendi yerleşkesine açılır (§5D).

**Sesler:** Peronda ve salonda insan sesi yoktur: rüzgâr, uzak ayak sesleri, saat ve salonun yankısı duyulur.

### E. Oyunun Girişi
1. **Ana menü:** Devam et (en son kayıt), Yeni oyun, Kayıtlı oyunlar, Ayarlar, Emeği geçenler, Çıkış. Ayarlar: ses, müzik, fare hızı, bakış açısı, tam ekran, dil (Türkçe, İngilizce, Almanca). Menünün kendi müziği var: ağır, marş gibi, özgün.
2. **Açılış filmi (~103 sn, Boşluk geçer):** `data/newsreel.json`
   - *Karlanma, 2–3 sn:* Tüplü televizyon açılır. Ses yumuşak ve kısadır.
   - *Ev:* Korvan'ın kenar mahallesinde derme çatma bir oda. Memur yedi aydır iş arıyor, köydeki ailesine para yollayamıyor, altı dilekçesi reddedilmiş. Yedincisi kura kâğıdıdır; radyodaki çekilişte en son tek numara okunur: "Demiryolları, bir memur." Yüzü görünür.
   - *Kapı:* Devlet görevlisi görev emrini getirir. Önceki makinist "vatana olan sevgisinin azlığı" yüzünden alınmıştır, hakkında soru sorulmaz. Yerine kurayla biz geçeriz, tren konutumuz olur. Emrin sonunda: "Kefiliniz: ailenizdir."
   - *Güneşin Hattı:* Devletin renkli filmi. Güneş, çiçekli tren, saray gibi gar, "Yeni Şehir" diye gösterilen pırıl pırıl kasaba (mavi panjur, kırmızı saksı), gülen insanlar. **Bu güzellik oyunun hiçbir yerinde yoktur.**
   - *Kesilme:* Görüntü kopar. "Korvan Garı. Aynı sabah." Gri, karlı, gerçek gar.
3. **İlk sabah:** Oyun Gün 1, 07:10'da, trendeki yatağın yanında başlar. Tren Korvan'da durur.
4. **Öğretici:** 17 kısa adım: etrafına bak, mektup, kapı, masa, belgeler, kitapçık, soru, damga, geri verme, kalkış, harita, fren, iniş, görev kâğıdı, akşam. Adım yapılınca geçer, T gizler. Kâğıt küçüktür, uzun metin ok tuşlarıyla kayar. Enter adımı, Backspace öğreticinin tümünü geçer. Metin: `data/tutorial.json`.

**Kayıt:** Bir otomatik, üç elle kayıt yuvası var. Tren farklı bir gara girince oyun kendiliğinden kaydeder. Bunun dışında oyuncu kabinin arkasındaki **yatağına** gidip bir yuva seçer (akşam yatak uyumayı da sorar); dolu yuvanın üstüne yazmak ikinci tık ister. Tren yoldayken de kaydedilir. Yükleme ana menüden ya da Esc menüsünden. Yeni oyun otomatik kaydın üstüne yazar ve önce sorar.

Diller: menüler, ekran yazıları, öğretici ve film çevrilidir. Belgeler, tabelalar ve insanların sözleri şimdilik Türkçedir.

---

## 3. Sığınak: Oyunun Duygusal Ekseni

### A. Karşıtlık
| Peron (devletin) | Vagon (senin) |
| :--- | :--- |
| Keskin rüzgâr, muhafız silüetleri, sodyum lambası | Boğuk rüzgâr, kalorifer tıkırtısı, turuncu lamba |
| Sorgu tonu, kuyruk, kalkış saati baskısı | Çay, telsizde alçak sesli müzik, kabindeki hatıralar |
| Yolcular tek kelime eder | Yolcular açılır: işini, karısını, korkusunu anlatır |

**İlk nefes:** Kalkış istasyonunda kapı kapanınca rüzgâr sesi aniden boğulur, kalorifer tıkırdar, telsizde müzik başlar, kamera gevşer. Bu an her gece tekrarlanır ve oyunun küçük ödülüdür.

**Vagon sohbeti bir kanaldır:** Peronda kimse açılmaz. İpuçlarının bir kısmı yalnızca vagonda, çay eşliğinde ya da sakin bir anda konuşulur. Böylece sığınak hem bir his hem de bir oyun aracıdır.

### B. Konfor Kaynakları
Telsiz müziği (Gün 25'te kaybolur), çay kahve köşesi ve semaver, kalorifer, kabin hatıraları (Gün 33'te tehdit altında) ve yolcu sohbetleri (Gün 29'dan sonra fısıltıya döner).

**Makinistin eşyaları (Gün 1, `days_config.train.comforts`):**
- *Sandalye:* Kabinde oturarak sürersin. Kol, kupa ve sigara oturduğun yerden uzanılacak mesafededir.
- *Kupa:* Emaye, bir yüzünde **"Uyanık vatandaş uyumaz"**, öbür yüzünde hiç kapanmayan bir göz. Kabindeki bardaklıkta durur. Çay ya da kahve demliğinden doldurulur, altı yudumda biter.
- *Sigara:* Kırmızı SEFER paketi, sarı filtreli sigara, kapaklı benzinli çakmak, küllük. Paketten al, yak, çek, küllükte söndür ya da **Q** ile yere at.
- *Çekmece ve tabanca:* Kabindeki çekmecede altı mermili dolu bir tabanca ve yanında iki doldurmalık yedek mermi durur. Alınır, ateş eder, doldurulur, yerine konur. Şimdilik kimseye etkisi yoktur, işlevi sonra yazılacak.
- *Yer değiştirme:* Küllük, paket ve çakmak sağ tıkla alınıp konsolun üstünde istenen boş yere konur; yerleri saklanır. Bardaklığın yeri sabittir ve tektir.
- *Radyo:* Kabindedir. Sol tık istasyon arar: ibre kayar, kısa bir cızırtıdan sonra müzik açılır. Sağ tık kapatır. Beş istasyon: Satie, Bach ve üç özgün parça. Gün 25'ten itibaren yalnızca cızırtı. (`days_config.train.cab_radio`)
- *Kupa tutuşu:* El kupayı kulpundan tutar.
- *Tuvalet:* İçtikçe ihtiyaç artar. Oyun yalnızca hatırlatır, cezası yoktur.

Bu eşyalar puan ya da güç vermez. Amaç vagonu oyuncunun evi yapmaktır.

**Kabini kişiselleştirme (v4.3):** Kasabadan alınan eşya kabinde görünür: battaniye, yastık, lamba, kitap, fotoğraf, saat, kupa, radyo, perde, semaver, dolap. Bazılarının tek işi duygusaldır. İlk günde üçü var: örgü battaniye, roman, kartpostal. Gün 33'teki kişisel eşya yasağında eşyalar listeye yazılır ama kabinden kaldırılmaz: insanlardan kalanlar finale kadar yerinde durur (§4F).

### C. Aşınma Takvimi (`world_arc.json → safe_zone.erosion`)
| Gün | Olay |
| :--- | :--- |
| 8 | Koridora genelge panosu asılır. Her geceki genelge oraya da iğnelenir. |
| 12 | Merkez her gece bir kez sesli yoklama yapar; müzik kesilir, sonra geri gelir. |
| 15 | İki muhafız, başı örtülü bir kişiyle ilk kez 4. Kompartımana yerleşir. Kapı kilitli değildir ama yaklaşmak yasaktır. |
| 19 | Telsize mühürlü kayıt modülü takılır. Yolcular kabin kapısının yakınında konuşmaz olur. |
| 21 | KM64-YRL kayıtlı karneler geçersiz ilan edilir (Yuri). |
| 25 | Gece yayınlarında müzik kaldırılır. Telsizde yalnızca cızırtı ve resmî anons kalır. |
| 29 | Sıkıyönetim: 1. Kompartımana iki asker yerleşir, kullanılabilir ranza 14'e düşer. |
| 33 | Kişisel eşya yasağı. Eşyalar numaralanıp listeye yazılır; toplayacak araç hiç gelmez. |

Gazete bu günlerde propaganda dolgusu yerine aynı olayı "müjde" diliyle duyurur: *"Her vagona bir genelge panosu"*, *"Gece yayınlarında müzik kaldırıldı"*.

---

## 4. Km 64: Silinen Köy

### A. Olay (oyuncuya asla tek parça anlatılmaz)
1977 kışında Sevrak izabe tesisindeki bir sızıntının ardından Km 64'teki köy bir gecede tahliye edildi. 41 köylü Sefer 761'in özel seferiyle, "Yeni Şehir" sözüyle götürüldü: yanlarına bir bavul almaları yeterliydi. Köy yıkıldı, yerine çam dikildi, karneler sonradan geçersiz sayıldı. Sevrak 1980'de Sevrak-6 adını aldı. Oyuncu bu hikâyeyi parçalardan kendisi birleştirir.

### B. Yuri Demski
1914 doğumlu. İkamet Karnesindeki kayıtlı yer `KM64-YRL`, Kayıt Fihristi'nde olmayan bir kod. Yaklaşık dört günde bir trene biner.

| Gün | Ne olur |
| :--- | :--- |
| 5 | Tanışma. *"Sevrak'a... Sevrak-6'ya, pardon."* Km 64'te yavaşlamanı ister. Makas durağında pencereden okulu anlatır. |
| 10 | Seni tanır. *"Bacası hâlâ sarı mı tütüyor?"* |
| 14 | 1977'de bir gece karın sarı yağdığını anlatır (çay ya da güven gerekir). |
| 18 | Yeşil damlı okulun fotoğrafını kabinine asmanı ister. |
| **21** | Bilet Krasna-7'ye: *"Krasna-7. Artık Sevrak'ta durmuyorsunuz ya."* **Kırılım: Geçersiz Karne.** Km 64'te camdaki afişe bakar: *"Hâlâ bir bavul mu diyorlar?"* Bu sabahki genelgeyle karnesi geçersiz. Bindir (+1 şüphe, +2 güven) · reddet · ihbar et (iplik kapanır). |
| 25 | Bilet yine Krasna-7'ye. Ranzasında 1977 tahliye emrinin karbon kopyası kalır: 41 yolcu, varış Yeni Şehir, dönüş yok. Güven şartı yoktur. |
| 30 | Sıkıyönetim. Onu askerlerin önünden geçirip yerleştirmen gerekir; ya da kabinde saklarsın. |
| **32** | Fişsiz, elinde 77'den kalma bavulla. *"Beni eve götürür müsün?"* Km 64'te iner, çamlara yürür, dönüp bakmaz. Bir daha gelmez. |

### C. Belirsiz Anlar (en fazla 3, hiçbiri doğrulanmaz)
| An | Ne görülür | Olası açıklama |
| :--- | :--- | :--- |
| Şapkalı silüet | Arıza sırasında 30 m ötede treni izleyip şapkasını çıkaran bir karartı | Tahliyeden sonra ormanda kalmış bir köylü ya da orman bekçisi |
| 1977 hava durumu | Km 64 sonrası telsizde eski tarihli bir anons; kaset bandı sesiyle kesilir | Yetkisiz bir vericinin arşiv kasetlerini yayınlaması (gazete bunu ima eder) |
| Kulübedeki ışık | Kimsenin olmaması gereken Km 64 kulübesinde ışık | Köye gizlice dönmüş biri. Kim olduğu hiç söylenmez. |

### D. Örtbas Maddeleri (genelgeler bir şey saklar)
| Gün | Madde | Uy | Uyma |
| :--- | :--- | :--- | :--- |
| 5 | Km 64 kulübesindeki ışıklar deftere işlenmeyecek. | +1 devlet güveni | −1 devlet güveni |
| 10 | Eski yer adlarını kullananlar düzeltilecek. | +1 devlet güveni, −1 Yuri güveni | +1 Yuri güveni |
| 14 | Merkez dışı yayınlar kayda geçirilmeyecek. | +1 devlet güveni | +1 şüphe |
| 18 | Tarifede olmayan ışıklar rapor edilmeyecek. | +1 devlet güveni | +1 şüphe |
| 21 | KM64-YRL karneleri geçersiz; sahipleri ihbar edilecek. | Yuri kırılımı (§4B) | |
| 25 | Km 64 paslı yan hattı haritalardan kaldırıldı. | — | — |
| 33 | 1977 sefer kayıtları arşivden istenmeyecek. | +1 devlet güveni | +2 şüphe, ipucu |

### E. İpuçları
13 kaynak, 4 kanal: **belge**, **pencere/ayna**, **telsiz**, **vagon sohbeti**. İpuçları artık bir finali açmaz, Km 64'ün hikâyesini tamamlar. Yeni Şehir izleri ayrıdır (§4F). Her kanalın karşılığı:

- **Belge:** Önceki makinistin defteri (Gün 1 akşamı, `CLUE_DRIVER_NOTEBOOK`: Km 64'te otuz sınırı, haritada olmayan ikinci yol, aynı boyda dikilmiş çamlar), bir başka KM64-YRL'li kadın (Yuri yalnız değil), tahliye emri kopyası, 1977 seyir defterinden yırtık sayfa (*"Km 64 — özel sefer, 41 yolcu, 3 vagon"*).
- **Pencere/ayna:** Makas arızasında fener ışığında çamların arasındaki temel taşları, sinyal kulübesinde 1977 Şubat'ında kalmış takvim, telefon kulübesindeki tahliye formları.
- **Telsiz:** 1977 hava durumu, kırk bir isim okuyan ses (yirmi üçüncüde kesilir), orman bekçisinin arşiv kaseti, arşiv talebi.
- **Vagon sohbeti:** Yuri'nin köyün adını söylemesi, sarı kar hikâyesi, okulun fotoğrafı.

### F. Yeni Şehir: Ana Hikâye (`data/yeni_sehir.json`)

> **Oyuncunun kendine sorduğu soru:** *Ben sadece kâğıda bakıyorum, değil mi?*

**Olay:** Devletin kurası yoksul bir adamı tren memuru yapar. Aynı kurayı kazanan aileleri de o memur, kendi damgasıyla Yeni Şehir'e yollar. Gidenlerden haber çıkmayınca iz sürer. Her izde biraz daha sıkışır ve kimseyi durduramaz.

**Perde arkası (oyuncuya tek parça anlatılmaz):**
- Yeni Şehir diye oturulan bir yer yok. Sektör-9'un 18 km ötesinde şantiye, maden ve barakalar var; biten tek şey raya bakan boyalı cepheler.
- Gidenler öldürülmez, silinir: karneleri iptal edilir, numaraları başkasına verilir.
- İlk yolcular 1977'de Km 64'ten götürülen 41 kişiydi.
- Kura hilesiz görünsün diye her çekilişte bir kişiye gerçek iş verilir. Memurun köyü Varnitsa boşaltılacaklar listesindeydi: ailesi köyde kalan memur kaçmaz.

**Kura vagonları (761-K):** Kapıya her ailenin büyüğü iki kâğıtla gelir: Yol Fişi (dönüş: "gerekmez") ve Yerleşim Hak Belgesi.

| Vagon | Gün | Kişi | Toplam | Değişen |
| :-- | :-- | :-- | :-- | :-- |
| 1 | 4 | 38 | 38 | Bando, bayraklar, cebe konan iki şeker |
| 2 | 8 | 40 | 78 | Sorin ailesi, kapı kolu, şarkı |
| 3 | 17 | 39 | 117 | Bando küçülür |
| 4 | 24 | 40 | 157 | Hoparlörden bando sesi |
| 5 | 30 | 37 | 194 | Boyalı pencere, mühürlü kapı, Viktor yolcu |
| Son | 35 | 41 | yazılmaz | Gerçek bando geri gelir |

**Yedi iz ve ardından gelen baskı:**

| İz | Yer | Gün | Baskı |
| :-- | :-- | :-- | :-- |
| 1. Fotoğraf | Temra-2 bekleme salonu | 10 | Görev kâğıdında "görev alanı dışı" satırı |
| 2. Kartpostal | Temra-2 pazarı | 12 | Merkezin gece yoklaması |
| 3. Vagon | Tayga-9 makas sahası | 16 | "Boş ve temizdi" tutanağı, kayıt kutusu |
| 4. Bir bavul | Km 64 ve Yuri'nin ranzası | 21, 25 | Viktor mektupları gösterir: "Silmeyiz, kısaltırız." |
| 5. Numara | Kapı masası | 27 | Müfettiş defterin sayfasını keser, takdir belgesi gelir |
| 6. Boyalı şehir | Sektör-9 peronu | 31 | Aile adları yazılı gizlilik taahhüdü |
| 7. Kendi imzan | Sektör-9 bekleme salonu | 33 | Görev kâğıdında imza yeri dolu gelir |

**Kurallar:**
- Devlet memuru tutuklamaz, çünkü bilip de imzalayan memur işine yarar. Baskı bağırmaz, imzayla gelir.
- Replikler bağı açıklamaz; bağı oyuncu kurar.
- Direnişler (fısıldamak, mektubu okumak, numarayı Mila'ya, kartı Elin'e vermek, Yuri'yi indirmek) tek bir insan için bir şey değiştirir, sonu değiştirmez.
- Vicdan için çubuk yoktur. Gün sonu notundaki sayı, defterin kısalan cümleleri ve kabinde kalan eşyalar gösterir.
- **Kabin hatırlar:** iki şeker, kırmızı yün bağ, yarım mektup, Yuri'nin fotoğrafı, Viktor'un eldivenleri. Sayaç ve bildirim yoktur.
- **Vera'ya cevap (Gün 29):** "Sakın gelmeyin", "Her şey yolunda, bekleyin" ya da hiç yazmamak. Finaldeki cümleyi değiştirir.

**Olayları yer başlatır, saat değil (kod bekliyor):** Kalkış sayacı, rötar ve bekleme cezası kalkacak. Her iz yerinde bekleyecek, sonraki kura vagonu önündeki izler görülmeden gelmeyecek. Yukarıdaki günler o zamana kadar geçerli geçici yerlerdir.

**Şu an oyunda:** Hikâye baştan sona yazıyla oynanır. Vagonun kendisi, yeni belgeler, boyalı sokak, kabindeki eşyalar, ara sahneler ve final sahnesi henüz yok; liste `yeni_sehir.json → waiting_for_code`.

---

## 5. Temel Döngü ve Kampanya

### A. Bir Gün
| Parça | Ne olur | Süre |
| :--- | :--- | :--- |
| Sabah | Uyanma, mektup, görev kâğıdı, çay | istediği kadar |
| Vardiya | Belge, sürüş, yolcular | 12–18 dk |
| Akşam | Maaş, kasaba, alışveriş, aileye para | istediği kadar |
| Gece | Kabin, okuma, radyo, uyku | istediği kadar |

- **Gün, oyuncu uyuyunca biter.** Saat 00.00'da durur, kimse yatmaya zorlanmaz.
- **Hiçbir şey yapmadan geçirilen akşam da geçerlidir.** Ceza ya da kaçan ödül uyarısı yoktur.
- **Gazete gün sonunda gelir** ve o günün kararını yazar. Klasik bir devlet gazetesidir: tek satır manşet, noktalı baskılı fotoğraf, düzeltme kutusu, küçük haberler, altta slogan.
- **Gün mesai kartıyla kapanır:** resmî kartta günün kararları ve parası yazar. Oyuncu kartı basar, 35 kutudan bugünkü delinir, "GÜN 1 KAPANDI" damgası iner.
- **Hikâyenin gece vardiyaları durur** (§5C). O günlerde serbest zaman vardiyadan önceye alınır.

### B. Bir Vardiya (12–18 dk)
| Aşama | Süre | Odak | His |
| :--- | :--- | :--- | :--- |
| 1. Genelge | ~1 dk | Kurallar ve örtbas maddesi | Gerginlik |
| 2. Kalkış peronu | ~3–4 dk | Kapı masasında kontrol (§6) | Soğuk, devlet |
| 3. İlk nefes + 1. etap | ~3–4 dk | Kapı kapanır; çay, sohbet, sürüş, defter | **Sığınak** |
| 4. Ara durak | ~2–3 dk | Uyandırma, iniş, biniş | Soğuk tekrar |
| 5. 2. etap | ~3–4 dk | Km 64 makası, isteğe bağlı duraklar | Sığınak + tekinsizlik |
| 6. Son durak ve rapor | ~1–2 dk | Gazete, maaş, ceza, şüphe, yükseltme | Sonuçlar |

### C. 35 Gün
Kampanya art arda görevler değil, yaşanan bir dönemdir. Ana olaylar sabit günlerdedir; yan hikâyeler esnektir ve kaçırılabilir.

Gün 1 = 09.02.1987, Gün 35 = 15.03.1987. İlk 3 gün öğrenme günüdür (§12).

| Bölüm | Biyom | Yolcu/gün | Hata | Belgeler | Kapsam |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 1 (1–12) | Bozkır | 4–5 | %40 (Gün 1–2: %0, Gün 3: %25) | Fiş, Karne, Gün 4+ Bakanlık Kartı, Gün 9+ Yabancı İzni | A |
| 2 (13–19) | Tayga | 5–6 | %50 | + Görev Sevk Kâğıdı, Gün 17+ kırmızı cüzdan | A |
| 3 (20–27) | Dağ geçitleri | 5–6 | %55 | Gün 23+ yeni Yol Fişi (Y-9) | B |
| 4 (28–35) | Kapalı bölge | 4–5 | %65 | + Bölge Giriş İzni (Gün 29+ ranza 14) | B |

**Ülkenin gidişi:**

| Günler | Ülke | Trende ve kasabada |
| :-- | :-- | :-- |
| 1–7 | Kapalı, merkezî yönetim | Katı belge kuralları, az yabancı, karneli raf |
| 8–14 | Kontrollü açılma | Yabancı yolcu, kahve, portakal, viski |
| 15–21 | Hızlanan açılma | Çelişen genelgeler, Dostluk Treni |
| 22–26 | Sabotaj | Temra trafosu patlar; kim yaptı, üç ayrı cevap var, hiçbiri doğrulanmaz |
| 27–35 | Yeniden kapanma | İzinler iptal, sıkıyönetim, boş raflar, pahalı ekmek |

- **Gündüz seferleri:** Bütün seferler gece değil. Gün 1 vardiyası sabah 08:00'de. Gün 3, 7, 11, 16, 20, 24, 27, 31 kasvetli, gri bir gündüzde geçer (kalkış Bölüm 1–2'de 12:00, Bölüm 3'te 11:00, Bölüm 4'te 10:00). Hikâyenin gece geçen günleri gece kaldı. (`days_config.day_service`)

**Sefer türleri:** kuzey, güney, mekik, çok günlük bölge, özel görev. **Ana çizgi hep kuzeye, Km 64'e doğrudur.** Olağan dönüş yolu imzayla atlanır ya da isteyen oyuncu tarafından **gece seferi** olarak sürülür.

**Gece seferi (Gün 1, Temra-2 → Korvan, isteğe bağlı):** Yolcular inince görev kâğıdında iki seçenek çıkar. Yatarsan yedek makinist sürer, akşam Korvan'da uyanırsın. Kendin sürersen 19:20'de üç yolcuyla kalkılır ve 18 R prim alınır; yolda istediğin an yatabilirsin. Yolda küçük kararlar vardır: merkezin "durmayın" emri, arka kompartımandaki kaçak, Km 22'de fener sallayan hemşire, sonra telsizden gelen soru. Hiçbiri zorunlu değildir, hepsinin izi gün sonu notunda ya da garda görünür. (`data/life.json` → `return`, `data/encounters.json`)

### D. Kasabalar
| Kasaba | Yerleşim | Yalnızca orada |
| :-- | :-- | :-- |
| Korvan | Gar Meydanı | Sinema, kitapçı, kıraathane, dinlenme evi |
| Temra-2 · Baraj Mahallesi | Ahşap evler, pazar, donmuş göl, ufukta baraj | Kahvehane, balık tezgâhı, buzda balıkçılar, 1 No'lu çark |
| Sevrak-6 · İşçi Bloğu 3 | Beton bloklar, borular, vardiya otobüsü | İşçi lokantası, kültür köşesinde kâğıt, avluda karaborsa, sansürlü posta |
| Tayga-9 · Tomruk Kampı | Kütük evler, büyük ateş, tomruk yığınları | Pansiyon, av tezgâhı, çam votkası |
| Krasna-7 · Madenci Sırası | Tuğla sıra evler, kuyu kulesi, vagonet yolu | İşçi Kulübü'nün arka salonu, Birahane 84, madenci duvarı |
| Gorny-3 · Taş Sokağı | Taş evler, ocak basamakları, bitmemiş dev baş | Dört masalı lokanta, taş oyuncak tezgâhı |
| Sektör-9 · Kapalı Yerleşim | Çift tel, projektör, barakalar, tören alanı | Dağıtım penceresi, sessiz yemekhane; çocuk yok |

- **Ne zaman gezilir:** Akşam ve serbest saatte rahatça. Gün 2'den sonra vardiyada da, tren garda durduğu sürece; harcanan dakika şimdilik rötar payından (45 dk) düşer; bu ceza kalkacak (§4F).
- **Sosyal hayat:** çay evi, sinema, pazar, postane, kitapçı, birahane. Bakılan her yer küçük bir şey söyler, görev vermez.
- **Kumar:** Bahsi oyuncu koyar, ihtimal açıkça yazar. **Bir gecede en çok 20 R kaybedilir**, borç 60 R'de kesilir. Saat durduğu için bu sınır şarttır. Korvan'da kıraathanenin arka masasında oynanır: 5 R, üçte bir ihtimalle 10 R.
- **Birahane:** Bira, votka, yemek; içince bakış biraz sallanır. Masalarda önceki makinistin adı geçmeden sözü geçer.
- **Gece hayatı (+18 dil):** Dinlenme Evi No. 4 devletin işlettiği vasat altı bir genelevdir: fiş, karne, duvarda verimlilik afişleri. Korvan akşamlarında ve bazı gecelerde bir kadın trene gelip teklifte bulunur. Küfür ve alkol serbesttir. Bütün kişiler yetişkindir; çıplaklık ve cinsel sahne gösterilmez, ekran kararır. Zorunlu değildir, güç vermez.
- Kumar ve gece hayatı yaş sınırını yükseltir.

### E. Aile
Eş Vera, çocuk Misha ve anne Varnitsa'dadır: güneyde, ayrı bir hatta, iki günlük yol. Mektuplar posta gözüne gelir. Vera ile Misha'nın yüzü ilk kez finalde görülür. Mektupların tonu sona doğru korku değil umuttur; Vera hiçbir şeyden şüphelenmez.
- **Her mektup para istemez.** Çoğu sıradan haberdir: kar, okul, komşu.
- İhtiyaçlar: hastalık, onarım, yakacak, okul. Para postaneden gönderilir.
- Gönderilen ve gönderilmeyen paranın sonucu sonraki mektuplarda görünür. Kimse suçlamaz; suçu oyuncu kendi bulur.
- Aile yavaş yavaş tanınır, hepsi tek mektupta anlatılmaz.

### F. On Kural
1. Oyuncu bir trenin değil, bir hayatın sahibidir.
2. Kabin evdir.
3. Gün uykuyla biter, saatle değil.
4. Boş akşam da bir akşamdır.
5. Para hiçbir gün her şeye yetmez, ama oyuncuyu ezmez.
6. Her harcama bir seçimdir, hiçbiri zorunlu değildir.
7. Aile bir sayaç değil, insandır.
8. Her kasaba başka bir yerdir.
9. Sosyal hayat ödül makinesi değildir.
10. Hikâye bekler, hayat akar: ana olay sabit, gerisi kaçırılabilir.

> **Hedef:** Oyuncu yalnızca bir treni işletmemeli; o trenin içinde kendisine ait bir hayat kurmalıdır.

---

## 6. Biniş: Kapı Masası

1. **Yanaşma:** Peron dur işaretine göre frenlersin, kapıyı açarsın. Kapıya asılı katlanır masa açılır. Sen basamakta, yolcular karda sıradadır. Masa yalnızca **garda, tren dururken** kurulur. Gar dışında da kapı açılır, ama masa kurulmaz: açılır basamaktan karın üstüne inilir. Açık kapıda "masayı aç" deyince katlanır masa pervazdan iner ve kamera masa başına kayar: sahne değişmez, gar arkada yaşamaya devam eder. Masada belge varken kalkılmaz. Masa kapalıyken açık kapıdan perona inilebilir.
2. **Kontrol:** Yolcu kapıya varınca belgelerini masaya bırakır. Eline alıp okur, çevirir, UV lamban varsa altına tutarsın. En fazla iki belge yan yana tutulur, yolcunun yüzü üstlerinde görünür kalır. Şüpheli alanı kalemle daire içine alıp sorgu defterindeki karta sürüklersin.
3. **Zaman** (karar: süre baskısı kalkacak, kod bekliyor, §4F)**:** Hedef yolcu başına 40–60 sn. Yolcuların bekleme sabrı yoktur, sınır trenin kalkış saatidir. Her istasyonda peron saati kalkışa kalan süreyi gösterir. Süre kapıdaki yolcu sayısına göre belirlenir (başlangıç değeri: yolcu başına 60 sn). Süre dolunca yolcular gitmez, ama geçen her dakika tarife payından düşer. Pay bitince rötar başlar. (§8)
4. **Karar aletle verilir:**
   - Karar, son belge de geri verilince kesinleşir. Fişe tek damga basılır, geri alınamaz. Damgasız fiş geri verilemez.
   - Belgeyi eline alınca ekranın sağında iki halka belirir: **1 Onay**, **2 Red**. Seçtiğin kaşe eline gelir, bastıktan sonra yerine döner.
   - *Onay:* Yol Fişine yeşil ONAY damgasını basarsın.
   - *Red:* Yol Fişine kırmızı RED damgasını basarsın.
   - *İhbar:* Yasak eşyayı eline aldığın an seçenek çıkar, iki basışta kesinleşir. Yolcu bir cümle söyler, subay ve asker gelip onu götürür, bavulu karda kalır, sıradaki yolcu bunu görmüştür.
   - *Rüşvet:* Belgelerin arasında para görünür; alırsan cebine girer.
5. **Yerleştirme:** Yolcuya pirinç bir ranza fişi verir, numarasını Yol Fişine yazarsın. Koridordaki **manifesto panosunda** kompartıman yuvasına isim kartı takarsın.
6. **Kalkış:** Kapıyı kapat (ilk nefes), kabine dön, yeşil feneri göster.
7. **Ara durak sırası:** Önce inecekleri kapıya vurarak uyandır (1/2/3 vuruş = nazik/normal/sert; fener derin uyuyanlar için), inişleri bitir, kartları panodan çek, sonra binişler.

### Belgeler
| Anahtar | Belge | Kimde olur | Görünüm | Geçerli günler |
| :-- | :-- | :-- | :-- | :-- |
| `travel_slip` | Yol Fişi (Form Y-7, sonra Y-9) | Herkes | Y-7: dar, yeşilimsi kâğıt, perforeli koçan kenarı, seri `KV-07/0418`. Y-9: aynı boy, gri kâğıt, sağda kesik çizgili denetim şeridi | Y-7: Gün 1–22, Y-9: Gün 23+ |
| `residence_card` | İkamet Karnesi | Cumhuriyet vatandaşları | Katlanır karton, iç sayfada vesikalık ve kayıtlı yer damgası | Gün 1+ |
| `ministry_pass` | Bakanlık Muafiyet Kartı | Bakanlık görevlileri | Kalın, kabartmalı, köşesi kesik kart | Gün 4+ |
| `foreign_permit` | Yabancı Geçiş İzni (mavi), sonra Yabancı Kayıt Cüzdanı (kırmızı) | Yabancılar, karne yerine | Mavi: tek yaprak, fotoğrafsız. Kırmızı: kapaklı küçük defter, vesikalıklı. İkisinde de ülke, ad ve izinli istasyon | Mavi: Gün 9–16, kırmızı: Gün 17+ |
| `duty_permit` | Görev Sevk Kâğıdı | İşçiler | Daktilo yazılı A5 form, tesis kodu kutusu | Gün 13+ |
| `zone_permit` | Bölge Giriş İzni | Sektör-9'da inenler, Bakanlık Kartı taşıyanlar hariç | Sarı karton, tek gecelik büyük tarih damgası | Gün 28+ |

Kaynak: `data/documents.json`. Bir yolcu en fazla 4 belge taşır.

### Belge Takvimi
| Gün | Tür | Ne değişir |
| :-- | :-- | :-- |
| 9 | Ekleme | Yabancı yolcular başlar, mavi Yabancı Geçiş İzni |
| 13 | Ekleme | İşçilere Görev Sevk Kâğıdı |
| 17 | Değişim | Sahteleri çıktı: mavi izin geçersiz, yerine kırmızı Yabancı Kayıt Cüzdanı |
| 23 | Değişim | Sahteleri çıktı: Y-7 fişi geçersiz, yerine Y-9 |
| 28 | Ekleme | Sektör-9 yolcularına Bölge Giriş İzni |

- **Bıktırmama kuralı:** İki değişim arasında en az 4 gün olur, bir günde en fazla bir değişim olur. Öğrenme günlerinde ve Gün 28'den sonra değişim yoktur.
- **Haber verme:** Bir gece önceki gazete duyurur, o sabahki genelge kuralı yazar.
- **Geçiş geceleri:** Değişim gecesi ve sonraki iki gece bazı yolcular eski formla gelir. Çoğu masumdur, yenisini alamamıştır. Almak ya da almamak oyuncunun kararıdır.
- **Yabancılar:** Uygun yolcuların yaklaşık %20'si. Ülkeler kurgusaldır: Batı Kıyı Cumhuriyeti, Güney Limanları Birliği, Veyra Adaları. Gün 9 ve 17'de en az bir yabancı yolcu gelir.

**12 hata türü** (`error_excuses.json`): tarih, isim, yanlış sefer (759/763), süresi dolmuş sevk kâğıdı, tesis uyuşmazlığı, sahte mühür (yalnızca UV varsa), fotoğraf, sözlü varış, **geldiği yer** (`ERR_ORIGIN_CLAIM`, §7), eski form (`ERR_OBSOLETE_FORM`, Gün 17+), yabancının izinli istasyonu (`ERR_FOREIGN_STATION`, Gün 9+) ve Bölge Giriş İzni tarihi (`ERR_ZONE_DATE`, Gün 28+).


13. tür **yasak eşyadır** (`ERR_CONTRABAND`; Gün 1'de bir kez, rastgele Gün 3+), belgede değil bavuldadır (§6C).

### C. Kitapçık, Sorular ve Bavul (`inspection.json`)
- **Kural kitapçığı:** Masadaki kırmızı kitapçık ya da **K**. O gün geçerli belgeleri, neye bakılacağını ve yasak eşyaları yazar. Günler ilerledikçe sayfaları değişir.
- **Sorular:** Belgeler masadayken sorular yolcunun iki yanında durur, belge ele alınınca sola toplanır: nereye, nereden, neden, doğum yılı, bavul var mı, bavulu aç. Hatalı yolcunun cevabı hatasını ele verir.
- **Bavul:** Açtırınca gerçek bavul masaya gelir, kapağı kalkar, içinde üç boyutlu eşya durur (30 model). Üstte giysi serilidir; giysi kaldırılıp kenara konur, yasak eşya çoğu kez onun altında, bazen kapağın astarında çıkar. Yasaklar: el telsizi, yabancı para, boş mühür, işaretli hat haritası, basılı bildiri, fişek, etiketsiz ilaç, yasak roman. Bakanlık Muafiyet Kartı taşıyanın çantası aranmaz.
- **Ele alma:** Tıklanan şey ele alınır: arka plan flulaşır, sağında adı ve tek cümlesi yazar, sürükleyince döner. Yasak eşyada hemen **Bunu sor**, **Askerlere haber ver** ve **Yerine koy** çıkar. Bavul kapansa da iki soru listede kalır. İlk cevap kaçamak, ikincisi doğruya yakındır.
- **İlk bulgu:** Gün 1'de Korvan sırasında tam bir yolcu yasak roman, etiketsiz ilaç ya da yabancı para taşır; böylece bavul, soru ve ihbar ilk günden öğrenilir. Rastgele yasak eşya yine Gün 3'te başlar.
- **Adil ipucu:** Yasak eşya taşıyan yolcu bavul sorusunda her zaman tedirgin cevap verir. Bazı masum yolcular da tedirgindir.
- **Sonuç:** Yasak eşyalı yolcuyu onaylamak −50 R ve +1 şüphe, reddetmek +30 R. İhbar Gün 1 maaşına yolcu başına 15 R prim ekler (kampanya değeri +45 R). Bedeli paradan başka yerde görünür: gazete olayı yazar, gün sonu notu primi aileye söylemediğini hatırlatır, vagondaki yolcular korkar.
- **Yolcu tepkisi:** Yolcu karara söz ve hareketle karşılık verir: sevinir, korkar, yalvarır. Trende oturan yolcuyla konuşulur; o seferde biri götürüldüyse kompartımanlar korkuludur, yasak eşyasıyla alınan yolcu ise bunu unutmaz.

### C2. Bakmak ve Tedirginlik
- **Nişan:** Yarı saydam küçük bir noktadır, çevresinde halka yoktur. Eşyanın üstüne ya da çok yakınına gelince yanında adı ve yapılacak iş yazar.
- **İncele:** Aile fotoğrafı, çalar saat, oyuncak tren, kitaplar, Misha'nın resmi ve trendeki bütün afiş ve tablolar ele alınıp bakılır (`data/inspectables.json`).
- **Yumuşak hareket:** Yürüyüş yavaş başlar, kayarak durur; bakış fareye akarak yetişir; ray ekinde kamera hafifçe sallanır. Ayarlardan *Kamera sallanması* kapatılır.
- **Ses:** tahtada ve karda ayrı ayak sesi, ray takırtısı, dışarıda ve içeride değişen rüzgâr, gövde gıcırtısı, hoparlör anonsu, dolu kompartımandan gelen mırıltı. Kapıya yaklaşınca mırıltı kesilir; sessizce beklenirse bir söz duyulur.
- **Peronda izleyen:** Kalabalıktan ayrı duran bir adam oyuncuya bakar, yanına gelinince gider.
- **Akşam vurulan kapı:** Şehirden dönünce rüzgâr kapıyı kapatır, kapı vurulur, açınca kimse yoktur, yalnızca gara giden tek sıra iz vardır. İz takip edilirse gar lojmanına çıkar: kapıyı çalan makasçı oradadır, önceki makinisti anlatır ve defterini verir. İzlemeyen hiçbir şey kaçırdığını duymaz. Bir kez olur. Doğaüstü değildir (açıklaması vault, *Sığınak ve Ses*); üç belirsiz anın dışındadır. Ayar: `data/atmosphere.json`.

### D. Vagonda Yolcular
Binen yolcular oturur, kitap okur, yatar ya da pencereden bakar; durdukları yerde zaman zaman değiştirirler. Aynı kompartımanda duruşlar çakışmaz.

**Görünüş:** Herkes konsept görseldeki yolcular gibidir: gerçek insan oranları, ince uzun yüz, elle boyanmış kumaş dokusu, kalın palto, kasket ya da başörtüsü, valiz. Kadın ve erkek yolcular var; her garda binenlerin yarıya yakını kadındır. Belgedeki fotoğraf yolcunun kendi yüzüdür, sahte belgede başka biridir. İnsanlar modüler parçalardan kodla üretilir: gövde, palto, şapka, saç ve 21 farklı yüz (çocuk ve asker dahil). Yeni kişi yeni birleşimle eklenir, dışarıdan karakter alınmaz. Yalnızca kafanın temel ağı MakeHuman'dandır (CC0). (`tools/yolcular/`)

---

## 7. Seyir Defteri

Kabin panelinin üstünde, iplikle bağlı kalemiyle resmî bir defter. **Serbest yazı yok.**

1. **Fark etmek:** Bir şeye ~1 sn bakarsan hafif bir kalem cızırtısı duyulur ve defterin kenarına küçük bir not kâğıdı iliştirilir.
2. **Yazmak:** Kabinde nota tıklarsın, satır el yazısıyla kendiliğinden yazılır (oyun içinde ~20 sn): *"23:14 — Km 41, Lomka: pencerelerde ışık yok, bacalarda duman yok."* Telsiz anonsları da aynı şekilde not olur.
3. **Unutmak:** Yazılmayan notlar bir sonraki istasyonda silinir.
4. **Kullanmak:** Yolcunun sözünde defterdeki bir kayda değen kelime daire içine alınabilir hâle gelir ve ilgili soru kartı açılır. Kayıt yoksa kart da yoktur.
   - *Örnek (`ERR_ORIGIN_CLAIM`):* Gündüz seferinde pencere ışığı görünmez, köyün boş olduğu **tütmeyen bacadan** anlaşılır. Yolcular her zaman istasyonda biner. Bu hata biniş yeriyle ilgili değil, **istasyona gelmeden önce nerede olunduğuyla** ilgili. Hat kenarında istasyonu olmayan köyler var (`names_pool.trackside_settlements`). Lomka'yı karanlık görüp deftere yazdıysan, *"Lomka'dan kızakla geldim"* diyen yolcunun sözü çürür. Kayıt o geceden ya da önceki gecelerden olabilir.
   - *İlk sürüm (v0.01):* Karanlık köy (gece ve gündüz), Km 38'deki mavi fener (gece) ve tek sayılı günlerin gecesinde Km 64 kulübesindeki ışık fark edilir. Tren duvarı görüşü keser, cam kesmez. Yazılan köy, Gün 8'den itibaren yolcunun yalanında geçebilir; ışığı yanan köylerden dürüst yolcular da gelir. Sorgu kartları, müfettiş ve telsiz notları henüz yok.
5. **Bedeli:** Defter resmî bir belge. Müfettiş trene bindiğinde (şüphe 4) defteri okur ve örtbas maddesine aykırı her kayıt +1 şüphe getirir. Sayfayı yırtabilirsin, ama o sayfadan gelen ipuçlarını da kaybedersin.

---

## 8. Sürüş: Yavaş Gitmeye Zorlamamak

- **Normal seyir 70–80 km/s.** Gündelik gözlemler (karanlık köy, Km 38 lambası) bu hızda yapılır; yalnızca o yöne bakmak gerekir.
- **Zaman ölçeği:** Oyun saati 10 kat hızlı akar ve kilometre saatle ilerler: 50 km'lik etap 75 km/s ile yaklaşık 4 dakikadır. Manzara gerçek hızda akar, 1 km = 100 m manzara. (`days_config.driving.time_scale`)
- **Sabit Hız Kolu:** Kolun kademeleri: fren, boş, 30, 50, 70, 80. Kol, sınırı aşan bir hız tutuyorsa yavaşlama bölgesinden 3 km önce boşa düşer, frene oyuncu basar.
- **Tarife payı** (kalkacak, kod bekliyor, §4F)**:** Her seferde 6–8 dakika pay var. Oyuncu bu payı yavaşlamaya, isteğe bağlı durağa ya da peronda kalkış saatini aşan sorguya harcar. Pay bitince rötar başlar.
- **Kritik anlar doğal yavaşlama bölgelerinde:** Km 64 makası (her gece 30 km/s, arızada zaten duruyorsun), viyadük (40 km/s), tipi (50 km/s). Kurallara uyan oyuncu bu anları kendiliğinden görür.
- **Gara yanaşma:** Yaklaşırken ekranda kalan mesafe, sırası gelince "şimdi fren" uyarısı görünür. Peron boyunca durulan her yer kapıya denk gelir.
- **Kaçırmak ceza değil:** Kayıt yoksa ilgili hata üretilmez.
- **Aynı bilgiye başka yollar:** Brodek'in sohbeti, gazete, telsiz.
- **Nöbet Devri (Gün 4'ten itibaren):** Eğitim günlerinde (Gün 1–3) yoktur, Gün 4 başında açılır. Zaman atlama ücretsiz, ama atlanan yoldaki gözlemler deftere girmez.
- **Kabin Dürbünü:** Yavaşlama bölgelerinde fark etme süresini yarıya indirir.

---

## 9. Dünya, Örgütler, Gazete

- **Hat:** Korvan → Temra-2 → Sevrak-6 (1980 öncesi adı: Sevrak), ardından Tayga-9, Krasna-7, Gorny-3, Sektör-9. Silinmiş: Km 64 Yerleşkesi. Ayrıntı ve km'ler için §14.
- **Devlet:** Kuzey Birleşik İşçi Cumhuriyeti. Başkan Pavel Makarov, demiryolcu çocuğu; karikatür değil, kendi düzenini zorunlu gören biri. Slogan: "Birlikte üretir, birlikte yaşarız." Halk: "Birlikte susarız." Kurumların çekişmesi oyuncuya birbirini boşa düşüren genelgelerle ulaşır.
- **Bayrak ve arma:** Tuğla kırmızısı, kirli krem ve çelik mavisi; sekiz köşeli yıldız, dişli ve raylar. Haritada, garlarda, vagonlarda ve evraklarda görünür.
- **Komşular:** Batı Kıyı Cumhuriyeti, Güney Limanları Birliği, Drazna Federal Cumhuriyeti, Veyra Adaları. Hiçbiri mutlak iyi ya da kötü değildir.
- **Kuzey Hattı:** Fiş arkasında kırık makas işaretiyle tanınır. Yerinden edilmiş insanların akrabalarını bulmalarına ve geri dönmelerine yardım eder. Kurye geçirmek, paket bırakmak, diplomat engellemek ister. Mila Orska kayıpların kaydını toplar: Gün 25'te Roman Lunin'in numarasını ister. Kurtarıcı değildir.
- **Karaborsa:** İdeolojisiz bir kâr ağı.
- **Şüphe eşikleri:** 2 (ihtar), 4 (müfettiş biner ve defteri okur), tutuklanma yoktur. Art arda 3 temiz günde şüphe 1 azalır. Merkez günde tek rapor yazar: aynı gün kaçan belge hataları şüpheyi en çok 1 artırır (`campaign.json → mistakes`).
- **Kuzeyin Sesi gazetesi:** Yalnızca o günün bayraklarıyla çağrılır. Aşınma günlerinde aynı olayı müjde diliyle duyurur.

---

## 10. Ekonomi ve Yükseltmeler

**Dört harcama alanı:** kişisel (yemek, eşya, sinema), aile (havale), tren ve yaşam alanı (yükseltme, onarım), sosyal (çay evi, kumar).

**Gelir:** maaş, temiz gün primi, ihbar ödülü, rüşvet, karaborsa. **Kazanç ve ceza şüphe sistemiyle birlikte ayarlanır:** maaş dar geçindirir, rüşvet ve karaborsa rahatlatır ama şüphe getirir. Maaş her şeye yeterse rüşvetin anlamı kalmaz.

**Kasabada fiyat:** Mal ve fiyat kasabaya ve döneme göre değişir: 8–26. günlerde yabancı mal, 27'den sonra darlık (`data/town_life.json`).

**Hesap:** 35 günlük maaş 2100 R, bütün yükseltmeler 2210 R. Aile ve kişisel harcama da eklenince oyuncu yükseltmelerin yaklaşık yarısını alabilir; bu bilerek böyledir. Botla denendi: kurala uyan oyuncu yükseltme aldıkça cebinde 150–650 R ile gezer, rüşvet alan Gün 35'te 2500 R'yi geçer.

**Gün 1 (oynanıyor, `data/life.json`):** Cepte 12 R. Maaş 60 R; hatasız gün +5 R, yanlış karar −8 R. Akşam cepte en çok 77 R olur; Korvan'daki her şey 123 R tutar, köydeki soba borusu tek başına 30 R'dir.

Temel ekipman (§2A) ve 12 yükseltme: Nöbet Devri (0 R), Kayıt Fihristi 120 R, UV Lamba 220 R, Telsiz Doğrulama 310 R, Buz Çözücü 180 R, Yaklaşma Zili 150 R, Hat Sensörü 260 R, Termal Fener 200 R, Yakıt Regülatörü 240 R, **Semaver 140 R (sığınağın merkezi)**, Isıtma ve Perdeler 230 R, Kabin Dürbünü 160 R.

Maaş +60 R, rötar cezası −15 R (kalkacak, §4F), uyandırmama cezası −20 R. Yakıt mazot.

**Trenden inme:** Kol frendeyken hat üzerinde her yerde durup kapıdan inilir, trenin çevresinde yürünür (yaklaşık 45 m doğu ve batı, 60 m ileri, 75 m geri). Oyuncu dışarıdayken tren kalkamaz. İsteğe bağlı duraklar, Km 64 makası ve köyler bu yolla yakından görülür. Dışarıda geçen süre saatten düşer.

**9 isteğe bağlı durak** (camdan fark edilir, haritada yok). **8 hatıra:** Pirinç Hat Düdüğü, Solmuş Kartpostal, Arşiv Kaseti, Tahta Oyuncak Motorlu Vagon, 1977 Sevrak Gar Damgası, 1977 Seyir Defterinden Yırtık Sayfa, Küçük Pirinç Lamba ve **Yeşil Damlı Okulun Fotoğrafı**.

---

## 11. Kırılımlar ve Final

- **Gün 21 — Geçersiz Karne** (Yuri)
- **Gün 29 — Vera'nın sorusu:** Sıkıyönetim günü köyden mektup gelir: "Biz de yazılalım mı?"
- **Gün 33 — Kendi imzan:** Vera ile Misha'yı kuraya oyuncunun ilk gün imzaladığı Aile Bildirim Formu yazdırmıştır (madde 7/c).

**Tek final: son kura seferi.** Koşulu yoktur, 35. günün sonunda gelir.
1. Temra-2, akşam, kar. "Kura yolcusu: 41. Listedekiler 39, yedekten 2 kapıda bildirilecek."
2. Agafya da sıradadır. Ona gerçeği anlattıysan yoktur.
3. Masaya eldivenli bir el iki karne bırakır. Kayıtlı yer YRL-14. Vera. Misha. "Sürpriz!"
4. Vera'nın cümlesi mektuba göre değişir: karalanmış mektupta tek okunan "gel", "Bu kez beklemeyelim dedim" ya da "Yazmayınca anladım, yoruldun."
5. "Baba, bizimkini sen bas." Onay ve Red çıkar, süre yoktur. El havada kalır. Onay'da bakış Vera'da, Red'de Misha'nın resmindedir.
6. Ekran kararır, damga sesi duyulmaz. Yalnızca **KM 64** yazar. Sonuç hiç söylenmez.

Şimdilik finalden sonra tarafsız bir son gazete ve sayım kartı çıkar; final sahnesi yapılınca kalkacak.

---

## 12. İlk 6 Gün: Öğrenme ve Açılış

Gün 1 = 09.02.1987, Genelge #040. İlk 3 gün yalnızca mekanikleri öğretir: örgüt, bakanlık adamı ya da silinen köy ipliği yoktur. Sonraki 3 günde her gece tek bir hikâye yolcusu ve tek bir yeni kural gelir.

| Gün | Yeni öğrenilen | Yolcular |
| :-- | :-- | :-- |
| 1 | Bilet kontrolü, karar damgası, ranzaya yerleştirme, sürüş, durakta uyandırma. Bütün belgeler temiz. | Oleg Brodek işi öğretir, az sayıda sıradan yolcu |
| 2 | İlk hatalı belge: almak ya da almamak. Çay ve vagon sohbeti. | Nadia Kova (bileti dünün tarihli) |
| 3 | İlk arıza ve tamir, seyir defterine not yazma. Gün sonunda ilk yükseltme. | Sıradan yolcular |
| 4 | Nöbet Devri (zaman atlama) açılır. Tek yeni kural: Bakanlık Muafiyet Kartı taşıyanın eşyası aranamaz. | Viktor Salov |
| 5 | Km 64 Donmuş Makas #12 onarımı ve ilk örtbas maddesi. | Yuri Demski |
| 6 | Kırık makas işareti ve ilk rüşvet teklifi. | Mila Orska |

### 35 günün tamamı

| Gün | Ne olur | Hikâye sahnesi |
| :-- | :-- | :-- |
| 1 | İlk vardiya, ilk maaş, Korvan akşamı | Oleg Brodek işi öğretir |
| 2 | Tarihi geçen bilet; Aile Bildirim Formu | Nadia Kova. Formun 7/c maddesine kimse dikkat çekmez |
| 3 | İlk arıza: donmuş makas | Tamir |
| 4 | Bakanlık kartı, Nöbet Devri; **1. kura vagonu (38)** | Roman Lunin; Viktor Salov ilk kez |
| 5 | Km 64 makası, ilk örtbas maddesi | Yuri Demski, eski tarihli yayın |
| 6 | Kırık makas işareti, rüşvet | Viktor maaşını düzeltir; Mila Orska |
| 7 | Sevrak-6 kapalı bölge, işçi kantini | Brodek'in yarım cümlesi |
| 8 | Ölçülü açılım, genelge panosu; **2. kura vagonu (40)** | Sorin ailesi ve kapı kolu; pano, pazar |
| 9 | İlk yabancı konuk | Elin Marsh haritadaki düzlüğü sorar |
| 10 | Eski adlar yasak | **1. iz: Fotoğraf** (Agafya); Yuri sarı bacayı sorar |
| 11 | Portakal, yabancı mal; "görev alanı dışı" satırı | Anna |
| 12 | Merkezin gece yoklaması | **2. iz: Kartpostal**; "Uyuyorum" diyen memur |
| 13 | Tayga hattı, Görev Sevk Kâğıdı | Orman |
| 14 | Merkez dışı yayın yasağı | Yuri'nin sarı karı, Marta Weiss'in sayımı, kırk bir isim |
| 15 | 4. Kompartımana el konur | Kapının ardındaki |
| 16 | Aynı gün iki zıt genelge | **3. iz: Vagon**; iki kâğıt, Viktor'un çayı |
| 17 | Mavi izinler bir gecede eski; **3. kura vagonu (39)** | Oleg: "Buna su basmamışlar şef"; Elin |
| 18 | Tarifede olmayan ışıklar; "boş ve temizdi" tutanağı | Okulun fotoğrafı; Vera'ya ilk uyarı |
| 19 | Telsize kayıt kutusu | Mila'nın paketi |
| 20 | Dostluk Treni | Bando; yarım mektup Agafya'ya okunur ya da saklanır |
| 21 | **Kırılım:** KM64-YRL karneleri geçersiz | **4. iz: Bir bavul** (Yuri ve camdaki afiş) |
| 22 | Temra trafosu patlar | Turuncu ufuk, üç ayrı açıklama |
| 23 | Yol Fişi Y-9 olur, suçlu aranır | Viktor mektuplarını gösterir; Danil |
| 24 | Ocaklarda patlayıcı sayımı; **4. kura vagonu (40)** | Genç öğretmen; taşçının sandık kapağı |
| 25 | Gece müziği kalkar, yan hat haritadan silinir | 4. izin ikinci yarısı: tahliye emri; Mila Roman'ın numarasını ister |
| 26 | Dostluk biter | Elin döner; geri dönmüş kart ona verilebilir |
| 27 | Bütün yabancı izinleri iptal | **5. iz: Numara**; kompartıman numaraları |
| 28 | Bakanlıklar birleşir | Müfettiş sayfayı keser; Oleg: "Kaç gündür sormuyorsun" |
| 29 | **Kırılım:** Sıkıyönetim; takdir belgesi | Vera'nın sorusu ve cevabın |
| 30 | Askerler trende; **5. kura vagonu (37)** | Viktor kura yolcusu; Yuri'yi geçirmek |
| 31 | Sektör-9'da işçilerle konuşma yasağı | **6. iz: Boyalı şehir** (süpürgeci, kapı kolu) |
| 32 | İhbar kotası; gizlilik taahhüdü | Yuri Km 64'te iner; izleyen adam trene biner |
| 33 | Kişisel eşya yasağı | **7. iz: Kendi imzan** (bankta kalan dosya); arşiv sorusu |
| 34 | Fırtına öncesi | Vera'nın cevabı; zarf; Mila'nın haber sözü |
| 35 | İmza yeri dolu gelir | **Final: son kura seferi (41)** |

Metinler: `data/campaign.json`, `data/story_scenes.json`, `data/road_meetings.json`, `data/yeni_sehir.json`. Yürüten: `scripts/campaign.gd`.

### Gün 1

- **Gün 1 baştan sona (v4.3):** 07:10 uyanma ve Vera'nın mektubu → 08:00 Korvan'dan kalkış → 09:00 Temra-2, yolcular iner → görev kâğıdına imza → 17:40 Korvan, maaş → akşam şehirde → yatak → gazete → mesai kartı. Uyuyunca Gün 2 başlar.
- **Önceki makinist:** Gazetenin "Düzeltme" köşesi böyle birinin hiç olmadığını yazar. Örgüt ya da köy ipliği açmaz.
- **Gün 1 yolcuları:** Korvan'da 5 kişi (Oleg Brodek ve dört kişi), hepsi Temra-2'de iner. En az biri kadındır.
- **Gün 1 kuralları:** Yol Fişi + İkamet Karnesi zorunlu; tarih, isim veya güzergâh uyuşmayan alınmaz; yolcular inmeden önce uyandırılır. Bakanlık Muafiyet Kartı kuralı Gün 4 genelgesinde gelir.
- **Gün 5 örtbas maddesi:** Km 64 kulübesindeki ışıklar deftere işlenmeyecek.
- **Tarife (Bölüm 1, Gün 2'den itibaren):** Korvan 22:00 (km 0) → Km 38 Mavi Lamba (~22:32, isteğe bağlı) → Temra-2 22:42 / 22:57 (km 50) → Km 64 (~23:09; Gün 5'te Donmuş Makas #12, zorunlu, ~20 dk onarım) → Sevrak-6 00:10 (km 108; tarife payı dahil).

| Yolcu | Gün | Rol | Biniş → İniş | Ranza | Not |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Oleg Brodek | 1 | Sevrak-6'da vagon bakımcısı, öğretici | Korvan → Temra-2 (oradan kömür treniyle Sevrak'a) | 2/1 | Temiz. Vagonda açılır; Km 38'i anlatır. "Eskiden bir köy vardı" sözü tek cümlelik bir söylenti, oyuncudan bir şey istemez. |
| Nadia Kova | 2 | Vicdan testi | Korvan → Temra-2 | 3/1 | Fiş dünün tarihine kesilmiş. |
| Viktor Salov | 4 | Yetki aşımı tuzağı | Korvan → Sevrak-6 | 1/1 | Bakanlık Kartı B. *"Çayın fena değil memur. Bunu kimseye söyleme."* |
| Yuri Demski | 5 | Silinen köy | Temra-2 → Sevrak-6 | 2/2 | Karnede `KM64-YRL`; Gün 21'e kadar bu kod için kural yok. |
| Mila Orska | 6 | Kuzey Hattı | Temra-2 → Sevrak-6 | 3/2 | `ORSKO M.`, fişin arkasında kırık makas. Rüşvet 150 R. |

**Sığınak anları:** Gün 1 akşamı ilk battaniye ve ilk uyku, Gün 2'de çay turu, Gün 5'te Temra-2'den sonra kabinde yalnız kalınan sakin dakika.

---

## 13. Godot 4 Teknik Mimarisi

- `data/`: `life` (yaşam sistemi: mektup, maaş, dükkânlar, sınırlar), `newsreel` (açılış filmi), `towns` (gar arkasındaki yerleşkeler), `train_systems` (konsol tuşları ve korna), `station_life` (garların görünümü, peron kalabalığı, tezgâhlar, sözler), `names_pool`, `error_excuses`, `passengers_story_intro` (ilk 6 gün), `newspapers`, `upgrades_and_events`, `documents` (belge takvimi), `days_config` (yeni: `driving` bölümü), `yeni_sehir` (kura vagonları, izler, baskılar, final; kod henüz okumaz), **`world_arc`** (sığınak, aşınma, Yuri ipliği, belirsiz anlar, ipuçları, örtbas maddeleri, gözlemler, telsiz, anomaliler, defter, biniş).
- `scripts/`: `DKDataLoader` (Autoload `DataLoader`), `DKPassengerGenerator` (yeni: `blocked_compartments`), `DKCampaignState` (yeni stat: `yuri_trust`), `DKCampaignCalendar`.

**Sahne ağacı:** `Main` → `SubViewport` (`WorldScroller`, `MV761` [`Cab`, `Corridor` + `ManifestBoard`, `Compartment_1..4`, `DoorDesk`], `PlayerController`) + `CanvasLayer` (belge masası, sorgu defteri, seyir defteri, gazete) + `AudioBus` (`Wind`, `RailLoop`, `Diesel`, `Heating`, `RadioMusic`, `Foley`). Kapı açılıp kapanınca `Wind` low-pass filtresi ve `RadioMusic` seviyesi birlikte değişir (ilk nefes).

**Yol haritası:**
**Yaşam sistemi fazları (v4.3):** 1. zaman → 2. ekonomi → 3. kişisel yaşam → 4. kasabalar → 5. sosyal → 6. kampanya.
**En büyük risk kapsamdır.** Önce tek bir tam gün kurulur; eğlenceliyse genişletilir. Gün 1 bu denemedir. 35 günün vardiyası bile tek başına 7–10 saattir, bu yüzden her gün yeni içerik taşımak zorunda değildir.

- **Faz 0 — Greybox:** Kapı masası + karar damgaları, ilk nefes geçişi, sabit hız kolu ve uyanıklık zili, seyir defteri ile tek bir karanlık köy.
- **Faz 1:** Görsel ve ses kimliği.
- **Faz 2:** Gün 1 Vertical Slice.
- **Faz 3:** A katmanı, sonra B katmanı.
- **Faz 4:** Cila, Steam demosu (Gün 1–3).

---

## 14. Hat Haritası (`route_map.json`, `docs/KM64_hat_semasi.svg`)

**Tek hat, 362 km, Korvan'dan kuzeye.** Kilometre direkleri Korvan garından sayılır.

| İstasyon | Km | Biyom | Not |
| :--- | :--- | :--- | :--- |
| Korvan | 0 | Bozkır | Başkent bağlantısı, büyük peron |
| Temra-2 | 50 | Bozkır | Hidroelektrik kasabası; Yuri hep buradan biner (Gün 10 hariç) |
| **Km 64** | 64 | Bozkır | Donmuş Makas #12 ve kulübe; doğuya 6 km paslı yan hat → silinmiş köy |
| Sevrak-6 | 108 | Bozkır | Kapalı şehir, izabe tesisi (bacası Km 64'ten turuncu bir parıltı olarak görünür) |
| Tayga-9 | 176 | Tayga | |
| Krasna-7 | 231 | Tayga | Kapalı bölge, kömür ocağı |
| Gorny-3 | 305 | Dağ | Viyadük (km 274–288, ≤40 km/s) ve tünel sonrası |
| Sektör-9 | 362 | Kapalı bölge | Hattın sonu |

- **Hat kenarı köyler** (durulmaz, deftere yazılabilir; `ERR_ORIGIN_CLAIM` kaynağı): Berezna 14, Lomka 41, Sedovo 57, Kedrovka 131, Ust-Belo 152, Zarechye 198, Kamenets 252, Vysoka 296, Baraka-3 322, Kolonya 11 349.
- **İsteğe bağlı duraklar:** Posta Kutusu 22, Mavi Lamba 38, Bozkır Çıkıntısı 86, Gözlem Kulübesi 160, Makas Odası 190, Telefon Kulübesi 268, Viyadük Başı 286, Donmuş Bekleme Odası 330, Ray Kulübesi 341.
- **Yol boyu:** Garların arası da kuruludur (`scripts/line_scenery.gd`). Köyler bölgeye göre değişir: bozkırda ve taygada kütük evler, sanayi bölgesinde barakalar. Aralarda 17 çeşit küçük yer: kar siperi, hemzemin geçit, donmuş göl ve balıkçı, terk edilmiş vagon, korkuluk, yol kenarı ikonu, çığ siperi, boru hattı. Km 277,5–284,5 kemerli taş viyadük, Km 298–301 tünel; ikisinde de trenden inilmez. Dokuz isteğe bağlı durakta ve Km 276'daki sinyal kulübesinde inip bakılacak bir şey var.
- **Bölümlere göre sefer düzeni** (her gece Temra-2 ve Km 64'ten geçer; hat kuzeye uzadıkça geceler uzar):

| Bölüm | Duraklar | Km | Saat |
| :--- | :--- | :--- | :--- |
| 1 | Korvan → Temra-2 → Sevrak-6 | 108 | 22:00–00:10 |
| 2 | Temra-2 → Sevrak-6 → Tayga-9 | 126 | 22:00–00:40 |
| 3 | Temra-2 → Krasna-7 → Gorny-3 | 255 | 21:30–02:20 |
| 4 | Temra-2 → Sevrak-6 → Sektör-9 | 312 | 21:00–02:50 |

- Tablodaki saatler gece seferleri içindir. Gündüz seferlerinin saatleri `days_config.day_service.timetable` içindedir.
- **Resmî harita ile tasarımcı haritası:** Kabindeki resmî hat haritası paslı yan hattı ve Km 64 Yerleşkesi'ni göstermez. Oyuncunun eline geçen eski belgeler (seyir defteri sayfası, tahliye emri) yan hattı gösterir. İki harita arasındaki fark başlı başına bir ipucudur.
- **Oyundaki harita:** Dört sıraya bölünmüş ferah bir tablodur. M tuşuyla ya da idare odasındaki duvar haritasından açılır. Resmî haritadır, trenin yerini canlı gösterir. Oyuncu çarpı, daire, soru ve ünlem koyup siler, işaretler duvardaki haritada da görünür. Alt yazısı: *"Haritada olmayan yer yoktur."* Km 64'ü haritaya oyuncu kendisi işaretler. Gara tıklamak **ışınlar**: tren o garda durur, kapı açılır, oyuncu perondadır; saat ilerlemez, otomatik kayıt yazılmaz. Garları denetlemek içindir.
- **Teknik:** `DKDataLoader.settlements_between(from_km, to_km)` o geceki yoldaki köyleri, `station_km(code)` istasyonların km'sini verir. `WorldScroller` chunk'ları km'ye göre yerleştirir.

---

## 15. Özgünlük Kontrol Listesi

Şunlar kullanılmaz: 803, Virsk/Yasny/Ozero, 14.01.1988, `GS ######`, ORD Travel Document / Work Pass, Tomash/Tomaş, 19.02.1937, "underground section No. 4", uyuyan yolcu üstünde "uyandır / emir ver" kutusu, "YOU / MINER" ve "ASK" kutuları, üçgen amblem, koyun postu + kulaklıklı şapkalı öğretici işçi, bordo-yeşil şeritli koridor halısı, koyu yeşil konsol + kırmızı acil düğme kompozisyonu.

**Ton kontrolü:** Yeni bir sahne eklerken sorulacak soru: *"Bunun dünyanın içinde bir sebebi var mı?"* Yoksa çıkarılır.
