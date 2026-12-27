---
tags: [km64, tasarim, teknik, godot]
---
# Teknik Mimari

**Motor:** Godot **4.8** (sürüm sabit, ikimiz de aynı ana sürümde). **Dil:** GDScript. **Hedef:** PC (Steam). Depo: https://github.com/saintakman/km64

## Depo yapısı
```text
km64/
├── project.godot      # DataLoader Autoload tanımlı
├── data/              # 14 JSON
├── scripts/           # 4 script (+ .uid)
├── scenes/            # .tscn sahneleri (şu an boş)
├── assets/            # models/ textures/ audio/ fonts/ (Git LFS)
├── tests/smoke_test.gd
├── vault/             # bu Obsidian vault'u
└── docs/              # GDD, değişiklik günlüğü, Godot kurulum, referans kuralları
```
**Esc menüsü** (`scripts/pause_menu.gd`): oyunun tamamını durdurur (`get_tree().paused`). Ses, müzik, fare hızı, bakış açısı, tam ekran ve dil `user://settings.cfg` içinde saklanır. Durunca beklemesi gereken zamanlayıcılar `create_timer(süre, false)` ile kurulur. Menüde kutu yoktur; solda saat, gün ve yer, sağda hat çizgisinin (`scripts/line_track.gd`) durakları olarak seçenekler durur; kâğıtların ortak görünümü `scripts/menu_style.gd` içindedir.

Duman testi (proje kökünden): `godot --headless --import`, sonra `godot --headless --script res://tests/smoke_test.gd`. PR açmadan önce çalıştırılır.

## Veri (`data/`)
| Dosya | İçerik |
| :-- | :-- |
| `names_pool.json` | İsimler |
| `station_life.json` | Garların görünümü, peron kalabalığı, tezgâhlar, sözler |
| `towns.json` | Gar arkasındaki yerleşkeler (şimdilik KORVAN) |
| `train_systems.json` | Konsol tuşları, hava basıncı, korna, merkez sözleri |
| `error_excuses.json` | 12 hata türü ve bahaneler |
| `passengers_story_intro.json` | İlk 6 günün genelgeleri ve hikâye yolcuları |
| `documents.json` | Belge türleri, formları ve belge takvimi |
| `newspapers.json` | Gazete manşetleri ve yan kutular |
| `upgrades_and_events.json` | Yükseltmeler, olaylar |
| `days_config.json` | Bölümler (`weeks`), öğrenme günleri (`day_overrides`), gündüz seferleri (`day_service`), kompartımanlar, sürüş |
| `world_arc.json` | Sığınak, aşınma, Yuri ipliği, belirsiz anlar, ipuçları, örtbas, telsiz, defter, biniş |
| `inspection.json` | Sorular, cevaplar, bavullar, yasak eşya, ihbar, yolcu tepkileri, kural kitapçığı |
| `inspectables.json` | Trende incelenen eşya, afiş ve tablolar |
| `atmosphere.json` | İzleyen adam, vurulan kapı, vagon sözleri |
| `newsreel.json` | Açılış filminin metni ve çekimleri |
| `life.json` | Yaşam sistemi: Gün 1'in mektubu, maaşı, dükkânları; sonraki günlerin sınırları (`plan`) |
| `tutorial.json` | Öğretici adımları |
| `translations.json` | Ekran yazılarının İngilizcesi ve Almancası; anahtar Türkçe metindir |
| `route_map.json` | İstasyonlar, köyler, duraklar, yavaşlama bölgeleri, sefer düzeni |

## Scriptler (`scripts/`)
- `DKDataLoader` (Autoload adı **`DataLoader`**): JSON yükler, `get_week()`, `get_week_for_day()`, `get_story_day()`, `active_docs_for_day()`, `document_change_for_day()`, `settlements_between()`, `station_km()`
- `DKPassengerGenerator`: `generate_passenger()`, `allocate_berth()`, `build_newspaper_issue()`
- `DKCampaignState`: `apply_outcome()`, `end_day()`, `is_arrested()`, `resolve_ending()`
- `DKCampaignCalendar`: `date_for_day()`

- `DKStationHall`, `DKHallPieces`: gar salonları · `DKTown`: kasabalar · `DKLineScenery`: garların arası · `DKTrainSystems`: konsol ve korna · `DKTrainHome`: memurun köşesi · `DKType`: fontlar
- `DKLifeDay`: günün akışı, maaş, dükkânlar, uyku · `DKLifeCard`: mektup, pusula, dükkân · `DKNewspaperSheet`: gazete sayfası · `DKShiftCard`: mesai kartı · `DKNewsreel`, `DKFilmSet`: açılış filmi ve platosu. Plato kendi dünyasında, karlanma sürerken kurulur; oyunun sahnesine dokunmaz

## Testler
`tests/` içindeki her dosya ayrı çalışır. `route_test` salonları, kasabaya yürüyüşü, yolu ve konsolu; `surface_test` trende titreyen yüzeyleri; `teleport_test` ışınlanmayı, öğreticiyi ve Esc menüsünü; `life_test` ilk tam günü, `evening_test` Korvan akşamını ve gece seferini, `atmosphere_test` bavulu, ihbarı, incelemeyi, yumuşak hareketi ve tedirginlik olaylarını, `clipping_test` tabela ve tabloların duvara girmediğini denetler.

## Başarım
- **Görüş dışı ve duvar arkası:** Godot'nun kendi gizlemesi açık; büyük kutular kendiliğinden engel yüzeyi olur (`DKGreybox`). Kapı ve camlar engel değildir.
- **LOD:** 0–15, 15–35, 35–70, 70–120 m; insanlar ve ağaçlar dört ayrıntı düzeyinde. 120 m sonrası ağaç iki üçgen, gar tek parça uzak model. Geçiş, gölgelendiricide noktalı (dither) yapılır; motorun yumuşak geçişi Compatibility'de yok.
- **Mesafe:** küçük parça 35 m, orta 90 m, büyük 260 m. `important` işaretlenen parça gizlenmez.
- **Birleştirme:** Renkler vertex'e yazılır, düz boyalı her şey tek materyali paylaşır. Ağaçlar MultiMesh.
- **Gölge:** Gündüz güneş gölgesi 34 m içinde, tek parça (cascade yok). Gece kameraya en yakın iki lambanın 11 m içinde küp gölgesi var (`DKLampShadows`); Compatibility çift paraboloid gölgeyi desteklemez. İnsanın gölgesi üçüncü ayrıntı düzeyinden düşer. Kapı masasının lambası masa kapalıyken söner.
- **Karartma:** Kutuların AO'su köşelerine işlenir (`DKGreybox._bake_shade`), üstüne SSAO gelir. Lightmap yok: garlar çalışırken kurulur.
- **Zemin:** `DKSnowField.height()` ile `snow_ground.gdshader` içindeki `height()` aynı formüldür, `feel_test` denetler.
- **Gar parçaları:** tek doku dizisi, tek materyal; küçük eşya 75 m sonra gizlenir. Garlar 160-250 bin üçgen.
- Test: `tests/look_test.gd`.

## Model üretimi
Gar: `tools/gar/`, yolcu: `tools/yolcular/`. Blender'ın Python paketiyle (`bpy` 4.5) çalışır, sonuç `assets/gar/` ve `assets/yolcular/` içine `.res` olarak yazılır. Nasıl çalıştırılacağı her betiğin başında yazar.

## Sahne ağacı
`Main` → `SubViewport` (`WorldScroller`, `MV761` [`Cab`, `Corridor` + `ManifestBoard`, `Compartment_1..4`, `DoorDesk`], `PlayerController`) + `CanvasLayer` (belge masası, sorgu defteri, seyir defteri, gazete) + `AudioBus`.

## Kurallar
- JSON değişince doğrula (`python3 -m json.tool`).
- Aynı `.tscn` dosyasını aynı anda iki kişi düzenlemez. Bkz. [[Çalışma Düzeni]].
- Gazete yalnızca o günün bayraklarıyla çağrılır.

- Ekrana yeni yazı eklenince çevirisi `translations.json` içine yazılır, `tests/language_test.gd` eksikleri gösterir.

## Kurulum
Depoyu klonla, Godot 4.8'de `project.godot` dosyasını aç. `DataLoader` autoload'u `project.godot` içinde zaten tanımlı. Ayrıntı: `docs/GODOT_KURULUM.md`.

Bağlantılar: [[Sığınak ve Ses]] · [[Yol Haritası]] · [[Tasarım]]
