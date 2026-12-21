---
tags: [km64, tasarim, teknik, godot]
---
# Teknik Mimari

**Motor:** Godot **4.8** (sürüm sabit, ikimiz de aynı ana sürümde). **Dil:** GDScript. **Hedef:** PC (Steam). Depo: https://github.com/saintakman/km64

## Depo yapısı
```text
km64/
├── project.godot      # DataLoader Autoload tanımlı
├── data/              # 8 JSON
├── scripts/           # 4 script (+ .uid)
├── scenes/            # .tscn sahneleri (şu an boş)
├── assets/            # models/ textures/ audio/ fonts/ (Git LFS)
├── tests/smoke_test.gd
├── vault/             # bu Obsidian vault'u
└── docs/              # GDD, değişiklik günlüğü, Godot kurulum, referans kuralları
```
Duman testi (proje kökünden): `godot --headless --import`, sonra `godot --headless --script res://tests/smoke_test.gd`. PR açmadan önce çalıştırılır.

## Veri (`data/`)
| Dosya | İçerik |
| :-- | :-- |
| `names_pool.json` | İsimler |
| `error_excuses.json` | 9 hata türü ve bahaneler |
| `passengers_story_day1.json` | Gün 1 hikâye yolcuları |
| `newspapers.json` | Gazete manşetleri ve yan kutular |
| `upgrades_and_events.json` | Yükseltmeler, olaylar |
| `days_config.json` | Haftalar, sürüş bölümü, belge kuralları |
| `world_arc.json` | Sığınak, aşınma, Yuri ipliği, belirsiz anlar, ipuçları, örtbas, telsiz, defter, biniş |
| `route_map.json` | İstasyonlar, köyler, duraklar, yavaşlama bölgeleri, sefer düzeni |

## Scriptler (`scripts/`)
- `DKDataLoader` (Autoload adı **`DataLoader`**): JSON yükler, `get_week()`, `settlements_between()`, `station_km()`
- `DKPassengerGenerator`: `generate_passenger()`, `allocate_berth()`, `build_newspaper_issue()`
- `DKCampaignState`: `apply_outcome()`, `end_day()`, `is_arrested()`, `resolve_ending()`
- `DKCampaignCalendar`: `date_for_day()`

## Sahne ağacı
`Main` → `SubViewport` (`WorldScroller`, `MV761` [`Cab`, `Corridor` + `ManifestBoard`, `Compartment_1..3`, `ServiceCompartment_4`, `DoorDesk`], `PlayerController`) + `CanvasLayer` (belge masası, sorgu defteri, seyir defteri, gazete) + `AudioBus`.

## Kurallar
- JSON değişince doğrula (`python3 -m json.tool`).
- Aynı `.tscn` dosyasını aynı anda iki kişi düzenlemez. Bkz. [[Çalışma Düzeni]].
- Gazete yalnızca o günün bayraklarıyla çağrılır.

## Kurulum
Depoyu klonla, Godot 4.8'de `project.godot` dosyasını aç. `DataLoader` autoload'u `project.godot` içinde zaten tanımlı. Ayrıntı: `docs/GODOT_KURULUM.md`.

Bağlantılar: [[Sığınak ve Ses]] · [[Yol Haritası]] · [[Tasarım]]
