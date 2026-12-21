# Km 64 — Godot 4 Başlangıç Paketi

Repoda `data/` ve `scripts/` zaten proje kökünde (`res://`) duruyor.

## Kurulum
1. `DataLoader` Autoload'u `project.godot` içinde tanımlı (`res://scripts/data_loader.gd`); elle eklemeye gerek yok.
2. Diğer scriptler `class_name` ile global sınıftır (`DKPassengerGenerator`, `DKCampaignState`, `DKCampaignCalendar`).

## Örnek
```gdscript
var gen := DKPassengerGenerator.new(DataLoader, 1987)   # seed'li test
var state := DKCampaignState.new(DataLoader)
var occupied: Array = ["1:1", "2:1"]                    # dolu ranzalar

var p := gen.generate_passenger(9, "KORVAN", "SEVRAK-6", {
	"owned_upgrades": ["UPG_UV_LAMP"],                 # sahte mühür ancak UV varsa üretilir
	"dark_settlements": ["Lomka"],                     # deftere karanlık işlenmiş hat kenarı köyleri (istasyon değil)
	"occupied_berths": occupied,
	"blocked_compartments": [],                        # Gün 29+ için [1] (askerler), el koyma gecelerinde [4]
})
print(p["travel_slip"]["passenger_name"], " | ", p["travel_slip"]["serial_no"], " | hata: ", p["has_error"])

state.apply_outcome({"money": 150, "suspicion": 1, "bribes_taken": 1, "news_flag": "mila_passed"})
state.apply_outcome({"yuri_trust": 1, "grants_clue": "CLUE_YURI_VILLAGE_NAME"})
var todays_flags := state.end_day()                    # şüphe azalması burada işler
var paper := gen.build_newspaper_issue(1, "steppe", todays_flags, {"first_name": "Mila", "last_name": "Orska"})
print(paper["main_headline"])

if state.is_arrested(): print("Soruşturma finali")
print(DKCampaignCalendar.date_for_day(DataLoader.days_config, 35))  # 15.03.1987
print(state.resolve_ending())
```

## Notlar
- Yol Fişi kısa adları `_to_latin_slip_name()` ile Latinize edilir (`BRODEK O.`); Türkçe I/İ sorunu olmaz.
- Üretici, hedef belge o hafta aktif değilse (`days_config.weeks[].active_docs`) o belgeyi oluşturmaz ve ona hata eklemez.
- Gazete yalnızca **o günün** bayraklarıyla çağrılmalı (`end_day()` dönüşü).
- `portrait_matches == false` ise vesikalık kamerasına farklı şapka veya aksesuar ver.
- Godot 4.3 headless ile derlendi ve test edildi: takvim, ranza dağıtımı, haftalık belge kuralları, gazete, şüphe azalması ve 3 final yolu.
