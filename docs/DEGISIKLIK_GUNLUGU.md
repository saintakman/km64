# Değişiklik Günlüğü

## Yayımlanmamış
- **Yeni Şehir hikâyesi (veri ve notlar):** Memurluk kuradan çıkar. Beş kura vagonu, yedi iz ve ardından gelen baskılar 35 güne yerleşti, yazıyla oynanır (`data/yeni_sehir.json`, `campaign.json`, `story_scenes.json`). Oyun kodu ve sahneler değişmedi.
- **Tek final:** Yedi final yerine son kura seferi (`end_son_kura`). Son Makas seçimi, Mila'nın köprüsü ve 17 sandıklı vagon kalktı.
- **Tutuklanma kalktı:** Şüphe yalnızca ihtar ve müfettiş getirir.
- **Kişiler:** Oleg vagon bakımcısı, Viktor kura yolcusu, Yuri Gün 32'de Km 64'te iner. Yeni: Roman ve Agafya Lunin, Sorin ailesi.
- **Yerler:** Varnitsa hattın dışına taşındı, Km 14'teki köy Berezna oldu.
- **Film ve mektuplar:** Açılış filmi kurayı anlatır (tr, en, de). Vera'nın son mektupları umutlu.
- **Test:** `campaign_test` kura toplamlarını ve izlerin sırasını da denetler.

## v0.09
- **Gökyüzü ve ışık:** bulutlu gök kubbesi, gündüz güneş gölgesi, gece en yakın iki lambanın gölgesi, köşe karartması (SSAO ve ağa işlenen AO), yeni renk ayarı (`scripts/sky_dome.gd`, `daylight.gd`, `lamp_shadows.gd`).
- **Zemin:** hattın yanı tümseklidir ve üstünde yürünür; peron ve sokakta kabartma, duvar diplerinde ve zemin birleşimlerinde kar (`scripts/snow_field.gd`, `snow_drift.gd`, `shaders/gar.gdshader`).
- **Pencereler:** üst katların camından oda içleri görünür (`scripts/window_rooms.gd`, `tools/odalar.py`).
- **Kar taneleri** yüze yaklaşınca saydamlaşır, birden kaybolmaz; hatta da aynı kar yağar (`shaders/kar.gdshader`, `scripts/line_snow.gd`).
- **Uzaklık:** ağaç ve binalar eriyerek belirir, uzaktaki yazı ve amblem pikselleşmez, bayrak lamba altında beyazlaşmaz.
- **Çarpışma:** insanların, tezgâhların, çitlerin içinden geçilmez; tren basamağına yandan da çıkılır; satıcılar tezgâhın içine girmez.
- **Oynanış:** Ctrl ile eğilme, çekmecede iki doldurmalık mermi, oda kapılarında 0,5 sn ve konuşmada 1 sn bekleme, bazı yolcular kapısını kapatır, V kamerası trene girmez.
- **Düzeltmeler:** trenin burnundaki açıklar, gar kapısındaki ve pencere pervazlarındaki titreşme.
- **Test:** `feel_test` yürümeyi, basamağı, çarpışmayı, eğilmeyi, mermiyi ve tümsekli zemini ölçer.

## v0.08
- **Mac paketi:** aynı sürüm `surumler/Km64-v0.08-mac.zip` olarak da çıkarıldı (`export_presets.cfg`, macOS). Mac'te denenmedi.
- **Hat çizgisi:** Esc ekranı, ana menü, kayıtlı oyunlar ve sürüş göstergesi aynı dili kullanır: seçenekler durak, seçim kırmızı trendir (`scripts/line_track.gd`).
- **Esc ekranı** küçüldü; solda saat, gün, yer, sıradaki gar ve son kayıt yazar. İlerlemeyi silebilen seçenekler kesik raydadır (`scripts/pause_menu.gd`).
- **Kayıtlar:** dolu yuva dolu durak, boş yuva soluk duraktır (`scripts/save_card.gd`).
- **Bavul:** kapalı ya da aralanan bavuldan eşya taşmaz; içindekiler kapak kalktıkça kabarır. Çıkın artık tepesinden düğümlü kapanır. Kenara konan giysiler bavul kapanırken içeri girer (`scripts/bag_model.gd`, `bag_view.gd`).

## v0.07
- **Masaüstü simgesi:** piksel tren yerine karlı "64" levhalı kilometre direği (`assets/icon/`, `tools/simge/`).
- **35 gün:** Gün sınırı kalktı. Her günün genelgesi, telsizi, yolcuları, sahneleri, gazetesi ve gün sonu notu var; yedi final oynanır (`scripts/campaign.gd`, `data/campaign.json`, `story_scenes.json`).
- **Altı kasaba:** Temra-2, Sevrak-6, Tayga-9, Krasna-7, Gorny-3 ve Sektör-9'un arka kapısı açıldı (`data/towns.json`, `town_life.json`). Dükkânlar garda dururken de açık, süre rötara yazılır.
- **Yol:** on köy yeniden kuruldu, 35 yol kenarı sahnesi, 17 rastgele karşılaşma (`data/villages.json`, `roadside.json`, `road_meetings.json`).
- **Devlet:** bayrak, arma, Başkan portresi, bayraklı harita (`assets/state/`, `assets/posters/`).
- **Mesajlar:** Merkez telsiz sesiyle düz, olaylar daktilo sesiyle italik yazar (`scripts/messages.gd`). Karda yürüme sesi yumuşadı.
- **Denge:** Aynı gün kaçan hatalar şüpheyi en çok 1 artırır; Liyakat eşiği 12'den 30'a çıktı.
- **Düzeltmeler:** Gün 3'ten sonra durak listesi boş kalıp oyun çöküyordu; rüşvet alanı olmayan yolcuda masa hata veriyordu.
- **Bot ve test:** `tools/oyun_botu.gd` oyunu baştan sona oynar; `campaign_test` 35 günün tutarlılığını ölçer.
- **Konsol:** göstergeler, simgeli ve öbekli on iki tuş ve yeni hız kolu tek gövdede (`scripts/cab_console.gd`, `cab_panel.gd`). Radyo oturulan yerden uzanılır.
- **Vagon:** tuvalet çay köşesine kaydı, yatak bölümü genişledi, kabin ve pencere perdeleri (`scripts/curtain.gd`), sürgülü gardırop. Kurşun delikleri bir süre sonra kaybolur.
- **Eşya:** incelenen nesnelerin arkası var, bavul çeşitleri arttı, kupa kulpundan tutulur.
- **Arayüz:** nişanın halkası kalktı, noktası saydamlaştı; ekrandaki yazılar küçüldü.
- **Menü müziği** yenilendi.
- **Garlar:** insanlar engelleri dolaşır, işi olan yere gider, inenler bir kapıdan çıkar; kalabalık azaldı, süpürücüler çeşitlendi (`scripts/station_map.gd`, `doorway.gd`).
- **Korvan:** yedi dükkânın içi, birahane, kıraathane, Dinlenme Evi No. 4, çıkılabilen anıt (`scripts/shop.gd`, `shop_rooms.gd`).
- **Hikâye:** vurulan kapının izi gar lojmanına, makasçıya ve önceki makinistin defterine çıkar (`scripts/encounters.gd`, `data/encounters.json`).
- **Gece seferi:** Temra-2'den Korvan'a isteğe bağlı dönüş (`scripts/return_trip.gd`).
- **Testler:** `evening_test`; vagonun yeni düzenine göre dokuz dizi güncellendi.
- **Bavul:** üç boyutlu bavul, 30 eşya modeli, giysinin altı ve kapağın astarı (`scripts/bag_view.gd`, `bag_model.gd`, `item_models.gd`). Eski düz simge resmi kalktı.
- **Ele alma ve İncele:** arka plan flu, sağda ad ve cümle, fareyle çevirme (`scripts/inspect_view.gd`, `blur.gdshader`, `data/inspectables.json`).
- **İhbar:** yasak eşya bulununca soru ve ihbar, askerler yolcuyu götürür (`scripts/boarding.gd` `report()`). Prim, gazete ve gün sonu notu buna göre değişir. Gün 1'de kesin bir yasak eşya vardır.
- **Nişan yazısı** eski istem yazısının yerine geçti (`scripts/aim_ring.gd`).
- **Yumuşak hareket** ve *Kamera sallanması* ayarı (`scripts/player_controller.gd`).
- **Atmosfer:** ayak sesi, rüzgâr, gıcırtı, mırıltı, izleyen adam, vurulan kapı, yolcu tepkileri ve vagonda konuşma (`scripts/atmosphere.gd`, `data/atmosphere.json`, `tools/tren_sesleri.py`).
- **Testler:** `atmosphere_test`.

## v0.06
- **GDD v4.3:** yaşam simülasyonu ve yeni ekonomi (§5, §10).
- **İlk tam gün:** sabah mektubu, vardiya, maaş, Korvan'da altı dükkân, aileye para, uyku, gün sonu gazetesi (`scripts/life_day.gd`, `scripts/life_card.gd`, `data/life.json`). 2. güne geçiş bilerek kapalı.
- **Gazete ve gün sonu:** fotoğraflı klasik gazete sayfası (`scripts/newspaper_sheet.gd`), basılan ve damgalanan mesai kartı (`scripts/shift_card.gd`).
- **Açılış filmi** baştan yapıldı: televizyon karlanması, memurun yoksul evi, görev emri, devletin güneşli filmi, gerçek gar (`scripts/newsreel.gd`, `scripts/film_set.gd`).
- **Tren:** koridor 1,6 m, tavan 2,55 m, büyük ön cam; ray, dış gövde ve garlar uyarlandı.
- **Başlangıç:** Gün 1, 07:10, trendeki yatağın yanında. Sefer Korvan → Temra-2. Öğretici 17 adım.
- **Testler:** `life_test`.
- **Gar içleri:** yedi garın hepsine girilir, her salonun yalnızca kendinde olan eşyaları var (`scripts/station_hall.gd`, `scripts/hall_pieces.gd`).
- **Kasaba:** Korvan salonunun arka kapısından Gar Meydanı'na yürünür (`scripts/town.gd`, `data/towns.json`). Yeni kasaba veriyle eklenir.
- **İnsanlar:** 23 çeşit, mesleklerine göre eşya taşırlar.
- **Yol:** viyadük, tünel, bölgeye göre köyler, dokuz isteğe bağlı durak, sinyal kulübesi, 17 çeşit yol kenarı (`scripts/line_scenery.gd`).
- **Konsol ve korna:** on iki tuşun hepsi iş görür, korna **H** (`scripts/train_systems.gd`, `data/train_systems.json`).
- **Memurun köşesi:** gardırop, komodin, gece lambası, üç kişilik aile fotoğrafı (`scripts/train_home.gd`).
- **Kompartıman kapıları** duvarın içine girmez, rayda görünür kalır.
- **Arayüz (Sessiz):** kutusuz ince yazı, ekranda yalnızca saat, **Tab** ile gün, görev, para ve tuşlar; yeni ana menü, soru ve damga düzeni (`scripts/quiet_hud.gd`, `scripts/quiet_button.gd`).
- **Yazılar:** Barlow ve Courier Prime (`assets/fonts/README.md`), küçük kural kitapçığı, okunan kupa.
- **Tabela ve tablolar:** duvara, saçağa ve direğe girenler taşındı; `clipping_test` hepsini ölçer.
- **Testler:** `route_test`, `clipping_test`.
- **Haritadan ışınlanma:** M haritasında gara tıklayınca tren o garda durur, oyuncu peronda belirir (`travel_to()`, `scripts/train_test_scene.gd`).
- **Esc menüsü** küçüldü; bütün kâğıt ve düğmelerin köşeleri yuvarlak (`scripts/menu_style.gd`).
- **Öğretici** küçüldü, metin kutuya sığar, uzunsa ok tuşlarıyla kayar. Enter adımı, Backspace tümünü geçer.
- **Kapı pervazları** titremez, tabancanın ucu çekmeceden taşmaz. `surface_test` aynı düzlemde üst üste binen yüzeyleri arar.
- **Testler:** `surface_test`, `teleport_test`.

## v0.05
- **Garlar:** yedi garın hepsi Blender'da kodla üretilen parçalarla yeniden kuruldu (`tools/gar/`, `scripts/station_kit.gd`). Temra-2 ahşap ve köylü, Sevrak-6 ve Sektör-9 beton, Tayga-9 kütük ve ormanlık, Krasna-7 tuğla ve kömürlü, Gorny-3 taş. Ayar: `data/station_life.json` içinde `front`, `clutter`, `lamp`, `glow`, `ground`, `snow`.
- **Hava:** sis, ışığın içinde yağan kar, lamba ışıltıları, ateş varilleri, ufuk ışığı.
- **Yolcular:** 21 yeni model, yeni yüzler, çocuk ve asker dahil; ayakları kaymayan yürüyüş (`tools/yolcular/`, `scripts/figure_model.gd`).

## v0.04
- **Kayıt:** bir otomatik, üç elle yuva. Otomatik kayıt her farklı garda, elle kayıt yatakta. Yükleme ana menü ve Esc menüsünden (`scripts/save_slots.gd`, `scripts/save_card.gd`).
- **Karakterler** konsept görseldeki yolculara benzer, belgedeki fotoğraf yolcunun yüzüdür (`scripts/figure_mesh.gd`, `tools/insanlar.py`).
- **Kadın yolcular** var. İlk gün 5 kişi biner: Korvan'da 4, Temra-2'de 1.
- **Afişler:** 12 yeni, toplam 22.
- **Dışarıdan bakış (V)** oyuncu trenin dışındayken çalışmaz.
- **Başarım:** duvar arkası gizleme, dört LOD, mesafe sınırları, uzak gar modeli, tek materyalde birleştirme, ağaçlarda örnekleme. Peronda çizim çağrısı 1188'den 396'ya indi.
- **Testler:** `save_test`, `look_test`.

## v0.03
- **Ana menü:** yeni oyun, ayarlar, emeği geçenler, çıkış. Dil: Türkçe, İngilizce, Almanca (`data/translations.json`). "Devam et" kayıt sistemi gelene kadar kapalı.
- **Müzik:** menü ve haber filmi için iki özgün parça.
- **Haber filmi:** yeni oyun propaganda filmiyle başlar (`data/newsreel.json`), Boşluk geçer.
- **Başlangıç:** Gün 1 gecesi, kabinde, Korvan'a yanaşırken. İlk garda tren kendiliğinden durur.
- **Öğretici:** 15 adım (`data/tutorial.json`), T gizler.
- **Kural kitapçığı (K), sorular, bavul arama** ve yeni hata `ERR_CONTRABAND` (`data/inspection.json`).
- **Gar içleri:** Korvan ve Temra-2 salonlarına girilir, içlerinde insanlar yaşar.
- **Afişler ve tablolar:** tren, gar cepheleri ve salonlar (`tools/afisler.py`).
- **Yolcular** oturur, okur, yatar, pencereden bakar.
- **Çekmecede tabanca:** dolu, ateş eder; kimseye etkisi yok.
- **Kabin:** konsol hız kolunun soluna geçti, "propaganda bardağı" artık "kupa", sigara Q ile yere atılır.
- **Görünüm:** bakış açısı 80° ve ayarlı, küçük etkileşim yazıları, ferah harita.
- **Gar sesleri** yenilendi, insan uğultusu kalktı (`tools/gar_sesleri.py`).
- **Testler:** `newgame_test`, `language_test`.

## v0.02
- **Açılış ekranı:** `scenes/Title.tscn`. Gece treni, oyunun adı, yağan kar; bir tuşla oyuna geçer, Esc çıkar. Resim oyunun içinden çekildi (`tools/acilis_gorseli.gd`).
- **Godot yazısı kalktı:** motorun açılış resmi aynı görseldir.
- **İkon:** pencere ve Windows exe'si için piksel tren (`assets/icon/`).

## v0.01
Numaralandırılan ilk sürüm. Aşağıdaki Faz 0 işlerinin tamamını ve şunları içerir:
- **Kabin radyosu:** cızırtıyla istasyon arar, beş müzik (Satie, Bach, üç özgün parça). Gün 25'ten sonra müzik yok.
- **Tuşlu konsol:** hız kolunun sağında 12 şalter ve düğme, şimdilik yalnızca lambaları yanar.
- **Kadranlar** panonun içine sığdırıldı.
- **Eşyaların yeri:** küllük, paket ve çakmak sağ tıkla konsolda taşınır ve yeri saklanır. Bardaklık tek ve sabit.
- **Boş alanlar kalktı:** kabinin arkasına dinlenme köşesi, kompartımanlar 2,2 m yerine 2,5 m, idare odası vagon sonuna kadar. Yalnızca en sondaki sahanlık boş.
- **Dış görünüş** ER9 banliyö trenine benzetildi.
- **Seyir defterinin ilk hali:** pencereden fark etme, not, deftere yazma, unutma, sayfa yırtma ve `ERR_ORIGIN_CLAIM` bağı.
- **Hata:** perondan vagona binerken eşikte takılma giderildi.

## Faz 0: kapı masası
- Kapı masası. Karar, Yol Fişine basılan yeşil **ONAY** ya da kırmızı **RED** damgasıyla verilir (zımba kalktı). Fişe tek damga basılır, damgasız fiş geri verilemez.
- Damgalar kaşe görünümünde ve ekranın sağındaki **Damgalar** menüsünde. Belge ele alınınca başlık belirir. Yolcu kapıya varınca belgeler kendiliğinden masaya düşer.
- **Hareket eden tren:** `scenes/TrainTest.tscn`. Zaman ölçeği (10 kat) ve hız kolu kademeleri `days_config.driving` içine geldi.
- **Masa tren sahnesine bağlandı:** kapı yalnızca garda açılır, kamera masaya kayar, sahne değişmez. `DoorDeskTest` sahnesi kalktı.
- **Yaşayan garlar:** yeni `data/station_life.json`, yedi garın görünümü ve peron kalabalığı.
- **Gri gündüz seferleri:** Gün 3, 7, 11, 16, 20, 24, 27, 31 (`days_config.day_service`).
- **Üç vagon:** idare vagonu (kabin, giriş, tuvalet, çay kahve, idare) ve iki yatak vagonu. 8 kompartıman, **16 ranza** (önce 8). El koyma ya da askerler varken 14, ikisi birden 12.
- **Makinistin eşyaları:** sandalye, bardaklık ve propaganda bardağı, kırmızı sigara paketi, kapaklı çakmak, küllük, kullanılabilir tuvalet (`days_config.train.comforts`).
- **Harita:** M ile açılır, canlı konum ve oyuncu işaretleri. İdare odasındaki duvar haritası aynı işaretleri gösterir. Resmî haritadır: Km 64 Yerleşkesi ve isteğe bağlı duraklar yoktur.
- **Hata:** kapalı masa artık kapının içinden geçmez, içeride duvarda asılı durur.
- **Gar dışında inme:** kol frendeyken her yerde durup basamaktan kara inilir. Masa yine yalnızca garda.
- **Koşma:** Shift basılı tutulur.
- **Esc menüsü:** oyunu durdurur; ses, fare hızı, tam ekran, günü baştan başlatma, çıkış.
- **Eşya sesleri** yeniden yazıldı, hışırtı kalktı.
- Proje ayarları: 640x360 iç çözünürlük (tam sayı katı büyütme), Compatibility çizici, F5 tren sahnesini açar.

## Değişiklik kümesi 1 (v4.2 üzerine)
- **Yuri'nin Bölüm 3 bileti Krasna-7:** Gün 21 ve 25'te Sevrak-6 yerine Krasna-7'ye biner, çünkü sefer Sevrak-6'da durmuyor. Yeni durak yok. `world_arc.yuri_thread.visits` içine `exit` ve `platform_line` alanları geldi.

## v4.1 → v4.2 (35 gün ve öğrenme günleri)
- Kampanya 30 günden **35 güne** çıktı (09.02.1987 → 15.03.1987). Eski Gün 3 ve sonrasındaki olaylar 5 gün ileri kaydı, sıraları aynı.
- **İlk 3 gün öğrenme günü:** yalnızca Brodek (Gün 1) ve Nadia (Gün 2). Viktor Gün 4, Yuri ve Km 64 arızası Gün 5, Mila Gün 6. İlk örtbas maddesi ve 1977 telsiz anonsu da Gün 5'e geçti.
- **4. Kompartıman kilitli değil:** sıradan yolcu kompartımanı, toplam 8 ranza. Devlet Gün 15'ten itibaren bazı geceler el koyar.
- Yolcuların bekleme sabrı kalktı, kapıdaki süre sınırı artık **trenin kalkış saati**.
- **Nöbet Devri** (zaman atlama) eğitim bitince, Gün 4'te açılır.
- "Hafta" yerine "Bölüm": 12 + 7 + 8 + 8 gün.
- **Veri:** `passengers_story_day1.json` → `passengers_story_intro.json` (ilk 6 gün). Öğrenme günleri `days_config.day_overrides` içinde. `queue_patience_seconds` → `departure_timer`. `day30_switch` → `final_switch`. Olay kimliklerindeki gün numaraları yeni günlere uydu (`CC_D16_KARNE` → `CC_D21_KARNE` gibi).
- **Belge çeşitliliği:** 4 belge türü 6'ya, 9 hata türü 12'ye çıktı. Yabancı yolcuların belgesi ayrı. Mavi izin (Gün 17) ve Y-7 fişi (Gün 23) sahteleri çıktığı için yenisiyle değişir. Belge günleri `days_config.active_docs` yerine yeni `documents.json` içinde.
- **Kademeler:** İlk yükseltmeler Gün 3 sonunda, diğer yükseltmeler ve hata türleri 5 gün ileri kaydı.

## v4.0 → v4.1 (Gece Motoru → Km 64)
- Oyunun adı **Km 64** oldu.
- **Hat haritası:** `route_map.json` (istasyonlar ve km'leri, Km 64 makası ve 6 km paslı yan hat, 10 hat kenarı köy, 9 isteğe bağlı durak, simge noktalar, yavaşlama bölgeleri, haftalık sefer düzeni) ve `docs/KM64_hat_semasi.svg`.
- **Tutarlılık düzeltmesi:** Eski Gün 1 tarifesinde Km 64, Temra-2'den sonra gelmesine rağmen 45 dakika uzaktaydı. Tarife km'lere göre yeniden yazıldı (Korvan 22:00 → Temra-2 22:42 → Km 64 23:09 → Sevrak-6 00:10).
- Yuri Gün 5 hariç her zaman Temra-2'den biner (haftalık seferler Hafta 2'den itibaren Temra-2'den kalkıyor).
- Hat kenarı köyler `names_pool`'dan `route_map`'e taşındı. `DKDataLoader`'a `route_map`, `settlements_between()` ve `station_km()` eklendi.

## v3.0 → v4.0 (Dördüncü Kompartıman → Gece Motoru)

**Ton ve yön**
- Doğaüstü öğeler çıkarıldı: "hep boş" 4. Kompartıman, yıllar geçtikçe fişi yenilenen Yolcu #0, aynadaki iki gölge, 1977 fişi hatırası.
- Yeni merkez: 1977'de tahliye edilip silinen Km 64 köyü ve Yuri Demski (8 ziyaret; Gün 16 Geçersiz Karne kırılımı; Gün 30 "Beni eve götürür müsün?").
- **Sığınak sistemi:** peron ile vagon karşıtlığı, "ilk nefes" anı, konfor kaynakları, 8 adımlık aşınma takvimi (Gün 3 → 28).
- Belirsiz anlar 3 ile sınırlandı ve her birine dünyanın içinden bir açıklama yazıldı; hiçbiri doğrulanmıyor.
- 4. Kompartıman kilitli "Hizmet" kompartımanı oldu (Gün 10'dan itibaren muhafızlar kullanır).
- Gizli final "Eski Tarife" yerine **"Eve Dönüş"** (ipucu ≥ 5, Yuri güveni ≥ 3, `rusted_line`).
- İpucu kanallarına **vagon sohbeti** eklendi (yalnızca vagonda konuşulur).

**Mekanikler**
- Biniş: kapı masası, zımba, ranza fişi, manifesto panosu, kuyruk sabrı (`world_arc.boarding`).
- Seyir defteri: fark etme, yazma, unutma, sorguda kullanma, müfettiş okuması, sayfa yırtma (`world_arc.log_book`).
- Sürüş: normal seyir 70–80 km/s, tarife payı 6–8 dk, doğal yavaşlama bölgeleri (`days_config.driving`). Gündelik gözlem eşikleri 90 km/s'ye çıkarıldı.
- `ERR_ORIGIN_CLAIM` hat kenarı köylerine bağlandı (`names_pool.trackside_settlements`).
- Gün 24+ askerler: `blocked_compartments` desteği; Hafta 4 yolcu/gün 4–5.
- Yeni stat: `yuri_trust`.

**Dosyalar**
- `mystery_arc.json` → **`world_arc.json`**.
- Gazete: Yuri bayrakları, Nüfus Dairesi, Haberleşme kutuları, aşınma manşetleri, yeni final manşeti.
- GDD v4.0 yeniden yazıldı.

---

## v2.2 → v3.0 (HAT-803 → Dördüncü Kompartıman)

### 1. Benzerlik Temizliği (eski → yeni)

| Alan | v2.2 | v3.0 |
| :--- | :--- | :--- |
| Oyun adı | HAT-803: Gece Vardiyası | **Dördüncü Kompartıman** (alt: Sefer 761 — Gece Vardiyası) |
| Sefer no | 803 (yanlış tren: 801/805) | **761** (yanlış: 759/763) |
| Araç | Lokomotif + ayrı yataklı vagon | **MV-761 motorlu yataklı vagon** (tek gövde) |
| Gün 1 tarihi | 14.01.1988 | **09.02.1987** (Gün 30 = 10.03.1987) |
| Anomali yılı | 1978 / 1979 | **1977** |
| Kalkış / ara / varış | Virsk / Ozero-2 / Yasny-4 | **Korvan / Temra-2 / Sevrak-6** (1980 öncesi adı: Sevrak) |
| Seri biçimi | `GS 813118` | **`KV-07/0418`** (1980 öncesi: `KVR-102004`) |
| Seyahat belgesi | ORD Seyahat Belgesi (`ord_ticket`) | **Yol Fişi, Form Y-7** (`travel_slip`) |
| Kimlik | Kimlik Kartı (`id_card`) | **İkamet Karnesi** (`residence_card`, `registered_city`) |
| Çalışma belgesi | Çalışma İzni (`work_pass`) | **Görev Sevk Kâğıdı** (`duty_permit`) |
| Özel geçiş | Özel Geçiş Kartı (`special_pass`) | **Bakanlık Muafiyet Kartı** (`ministry_pass`) |
| Öğretici işçi | Tomaş Varek, 19.02.1937, "Yeraltı Bölüm No. 4", koyun postu + kulaklıklı şapka | **Oleg Brodek**, 07.11.1941, "Kuyu 2 — Havalandırma Ekibi", kasket + kapitone haki mont |
| Etkileşim | `UYANDIR` / `EMİR VER` seçim kutusu, `SOR` kutusu | **Fiziksel eylemler** (kapıya vur, fener, elini uzat) + **sorgu defteri** + emir fişleri |
| Kuzey Hattı işareti | Üçgen ray (`triangle_rail`) | **Kırık makas** (`broken_switch`) |
| Koridor | Bordo-yeşil şeritli halı, ahşap | **Mavi-gri linolyum, pirinç şerit, laminat** |
| Kabin | Koyu yeşil konsol, kırmızı düğme | **Krem-okra bakalit, takograf, koridor aynası** |
| Referans görseller | Pakette (ref_01..05) | **Pakette yok**; yerine `references/README_REFERANSLAR.md` |
| Yakıt | Kömür | **Mazot** |

### 2. Gizem–Mekanik Entegrasyonu (yeni)
- `mystery_arc.json`: üç kanal kuralı, 11 ipucu kaynağı, eşik 5.
- **Yolcu #0'ın 7 ziyareti:** fiş tarihi 1977 → 1987; Gün 30'da hatasız.
- **Örtbas maddeleri** (7 gün): uymak ya da uymamak, devlet güveni / şüphe / ipucu dengesi.
- **Anomali belgeleri** (2): kural reddi ister, kabul gizemi ilerletir.
- **Pencere gözlemleri** (8): hız eşikleri, zaman atlamada kaybolanlar, koridor aynası.
- **Telsiz olayları** (3).
- **Yeni hata:** `ERR_ORIGIN_CLAIM` (söz ile pencere): yolcunun istasyona gelmeden önce bulunduğunu söylediği hat kenarı köyü, seyir defterinde karanlık kayıtlıysa yalanı çürür. Biniş yeriyle ilgili değildir.
- **Yeni yükseltme:** Kabin Dürbünü. **Yeni temel ekipman:** Sabit Hız Kolu, Uyanıklık Zili, Koridor Aynası.
- Yeni gazete yan kutuları: Brodek reddi, Arşiv Duyurusu, Saat Servisi, Planlama.

### 3. Hata ve Tutarlılık Düzeltmeleri
1. **Gün 1'de treni kim sürüyor?** → Sabit Hız Kolu + Uyanıklık Zili Gün 1'den itibaren var.
2. **Ranza kapasitesi:** 4 kompartıman × 2 ranza, 4. rezerve → 6 ranza; yolcu/gün en fazla 6; `allocate_berth()`.
3. **Nadia–Mila çakışması:** Mila 3/2'de; Nadia uyandırılmazsa kalabilir, yeni replik eklendi.
4. **Hafta 1'de çalışma belgesi:** Üretici artık `active_docs` kuralına uyuyor; `ERR_PASS_EXPIRED` `min_day` 5 → 8.
5. **UV lambasız sahte mühür:** `requires_upgrade: UPG_UV_LAMP`; lamba yoksa bu hata üretilmez.
6. **Eksik bahaneler:** Tüm hata türlerinde diplomat, ajan ve işçi bahaneleri tamamlandı.
7. **Gazete bağları:** `tomas_rejected` için karşılık yoktu → `brodek_rejected` yan kutusu eklendi; ikilemler `newspaper_id` yerine `news_flag` kullanıyor.
8. **Finaller:** Metin koşulları → yapılandırılmış `all: [{stat, op, value|ref}]`; `DKCampaignState.resolve_ending()`.
9. **Şüphe azalması:** Art arda 3 temiz gün → −1 şüphe.
10. **Gizli final eşiği:** Tam 4 kaynaktan 4'ü gerekiyordu → 11 kaynaktan 5'i.
11. **Gün 1 gazete biyomu:** Örneklerde `taiga` → `steppe`.
12. **Ücret:** Rastgele ücret → güzergâha göre `fare_table`.
13. **Yolcu ID çakışması:** Rastgele → sayaç.
14. **Tarih yardımcısı:** `DKCampaignCalendar.date_for_day()`.
15. **Gazete bayrakları:** Günlük ve kalıcı bayraklar ayrıldı (`DKCampaignState.end_day()`).

### 4. Doğrulama
- 7 JSON dosyası geçerli; eski adlar için tarama temiz (yalnızca bilerek bırakılan 1979/1980 tarihleri var).
- Godot 4.3 headless: tüm scriptler derlendi. Test edilenler: takvim (09.02 → 10.03.1987), 6 ranza dağıtımı, Hafta 1'de çalışma belgesi ve UV hatası olmaması, gazete seçimi, ipucunun iki kez sayılmaması, şüphe azalması, varsayılan / gizli / tutuklama finalleri.
