# Km 64

> *Peronda devletin kuralları var. Kapıyı kapattığında ise yalnızca kalorifer, çay ve telsizden gelen alçak sesli bir şarkı. Otuz beş gece boyunca devlet bu küçük sıcak yere yavaş yavaş girecek.*

**Sürüm:** v0.09
**Tür:** Birinci şahıs belge inceleme · tek kişilik gece seferi · distopik atmosfer
**Platform:** PC (Steam) · **Motor:** Godot 4.8 (GDScript)
**Kampanya:** 35 günlük "Kış Tarifesi", 4 bölüm / 4 biyom · ~5–10 saat

1987 kışı, Kuzey Birleşik İşçi Cumhuriyeti. Sefer 761 gece hattını tek bir memur işletiyor: sen. Üç vagonlu MV-761 motorlu yataklı treni sürüyor, yolcuların belgelerini kapıda kontrol ediyor, onları ranzalarına yerleştirip inecekleri yerde uyandırıyorsun. Hattın 64. kilometresinde haritadan silinmiş bir köy var.

## Belgeler

| Dosya | İçerik |
| :--- | :--- |
| [docs/KM64_GDD_v4_1.md](docs/KM64_GDD_v4_1.md) | **Tek kaynak GDD.** Tasarımla ilgili her karar buraya yazılır. |
| [docs/KM64_hat_semasi.svg](docs/KM64_hat_semasi.svg) | Hat şeması (tasarımcı haritası) |
| [docs/DEGISIKLIK_GUNLUGU.md](docs/DEGISIKLIK_GUNLUGU.md) | v2.2 → v4.1 tasarım değişiklikleri |
| [docs/GODOT_KURULUM.md](docs/GODOT_KURULUM.md) | Script API'si ve kullanım örnekleri |
| [docs/REFERANSLAR.md](docs/REFERANSLAR.md) | Görsel referans kuralları (neyin kopyalanmayacağı) |
| [docs/AI_DEVAM_PROMPTU.txt](docs/AI_DEVAM_PROMPTU.txt) | Bir yapay zekâ asistanına projeyi anlatan özet prompt |

## Proje yapısı

```text
km64/
├── project.godot          # Godot 4.8; DataLoader Autoload tanımlı
├── data/                  # Oyun verisi (14 JSON): yolcular, hat, genelgeler, world_arc...
├── scripts/               # DKDataLoader, DKPassengerGenerator, DKCampaignState, DKCampaignCalendar
├── scenes/                # .tscn sahneleri
├── assets/                # models/ textures/ audio/ fonts/ (Git LFS)
├── tests/smoke_test.gd    # Veri + çekirdek sistem duman testi
├── tools/                 # Gar ve yolcu modelleri, radyo müziği, gar sesi, afiş ve açılış görseli betikleri
├── vault/                 # Obsidian vault'u (kurulum: docs/obsidian/README.md)
└── docs/                  # GDD ve tasarım belgeleri (Godot bu klasörü içe aktarmaz)
```

## Başlarken

1. **Godot 4.8** kur (standart ya da .NET sürümü fark etmez; proje GDScript kullanıyor). İkimiz de aynı ana sürümü kullanalım.
2. **Git** ve **Git LFS** kur, sonra bir kez: `git lfs install`
3. Repoyu klonla ve Godot'da `project.godot` dosyasını aç.

Duman testini çalıştırmak için (proje kökünden):

```powershell
godot --headless --import
godot --headless --script res://tests/smoke_test.gd
```

Denemek için projeyi açıp **F5**'e bas: ana menüden **Yeni oyun** açılış filmini oynatır (Boşluk geçer), sonra Gün 1 sabahı trendeki yatağın yanında başlarsın. Günü bitirmek için akşam yatağa git. Öğretici yol gösterir (**T** gizler, **Enter** adımı, **Backspace** tümünü geçer). **Shift** koşma, **Ctrl** eğilme, **Esc** menü (oyun durur), **Tab** gün, görev, para ve tuşlar, **H** korna, **M** harita, **N** sonraki gar, **G** gündüz/gece. Masada **K** kural kitapçığı. Kupa elindeyken boşluğa sol tık yudum, sigara elindeyken sağ tık nefes, **Q** yere atmaktır. Çekmecede tabanca ve iki doldurmalık mermi var. Kabinde radyo (sol tık istasyon, sağ tık kapat), tuşlu konsol ve seyir defteri var; küllük, paket ve çakmak sağ tıkla taşınır. Pencereden karanlık bir köye bir saniye bakınca not düşer (Lomka, Km 41). Testler:

```powershell
godot --headless --script res://tests/door_desk_test.gd
godot --headless --script res://tests/train_test.gd
godot --headless --script res://tests/station_test.gd
godot --headless --script res://tests/comforts_test.gd
godot --headless --script res://tests/pause_test.gd
godot --headless --script res://tests/field_test.gd
godot --headless --script res://tests/cab_test.gd
godot --headless --script res://tests/log_test.gd
godot --headless --script res://tests/title_test.gd
godot --headless --script res://tests/newgame_test.gd
godot --headless --script res://tests/language_test.gd
godot --headless --script res://tests/save_test.gd
godot --headless --script res://tests/look_test.gd
godot --headless --script res://tests/route_test.gd
godot --headless --script res://tests/clipping_test.gd
godot --headless --script res://tests/surface_test.gd
godot --headless --script res://tests/teleport_test.gd
godot --headless --script res://tests/life_test.gd
godot --headless --script res://tests/feel_test.gd
```

## Yol haritası

- [ ] **Faz 0 — Greybox:** kapı masası + karar damgaları, "ilk nefes" geçişi, sabit hız kolu ve uyanıklık zili, seyir defteri ile tek bir karanlık köy (`ERR_ORIGIN_CLAIM`)
- [ ] **Faz 1:** Görsel ve ses kimliği (PS1 low-poly, dithering)
- [ ] **Faz 2:** Gün 1 Vertical Slice
- [ ] **Faz 3:** A katmanı, sonra B katmanı
- [ ] **Faz 4:** Cila, Steam demosu (Gün 1–3)

Birlikte çalışma kuralları için: [CONTRIBUTING.md](CONTRIBUTING.md)
