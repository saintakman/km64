---
tags: [km64, roadmap, surec]
---
# Çalışma Düzeni

İki kişilik ekip. Her kişi kendi bilgisayarında, kendi Claude hesabıyla çalışır. Ortak nokta: GitHub deposu (herkese açık).

## Depo
- https://github.com/saintakman/km64 (kurallar: `README.md` ve `CONTRIBUTING.md`)
- Godot **4.8** (sürüm yükseltmeden önce konuşulur)
- `.gitignore` hazır (`.godot/`, `*.translation`, export çıktıları, editör dosyaları)
- Git LFS `.gitattributes` ile hazır: png, jpg, wav, ogg, glb, fbx, blend, ttf ve benzerleri. İlk kurulumda bir kez `git lfs install`.
- `.import` ve `.uid` dosyaları commit'lenir.
- Bu vault deponun `vault/` klasörüdür. Notlar `docs/…` dalında değişir, Pull Request ile birleşir.

## Kurallar
- `main` her zaman açılabilir ve çalışır durumda kalır, doğrudan commit atılmaz. Her iş için kısa ömürlü dal: `feature/kapi-masasi`, `fix/uyaniklik-zili`, `docs/gdd-gun2`. Pull Request ile birleşir (squash merge), diğer kişi okur.
- Aynı `.tscn` dosyasını aynı anda iki kişi düzenlemez. Sahneler küçük tutulur (`Cab`, `Corridor`, `DoorDesk`, `ManifestBoard`...), her sahnenin sahibi bellidir.
- İş bölümü doğal sınırdan: biri sahne ve mekanik, diğeri `data/*.json` (hikâye, belge, gazete).
- JSON commit edilmeden önce doğrulanır.
- Commit mesajları kısa ve Türkçe.
- GDD tek kaynaktır. Kod veya veri GDD'den saparsa GDD de güncellenir.

## Claude ile
- **Ana kural:** İki Claude birbirinin yazdıklarını okumadan ve birbirini bilgilendirmeden değişiklik yapmaz. Ayrıntısı depo kökündeki `CLAUDE.md` dosyasında (21.12.2026'da Claude (Yusuf) hazırladı, [PR 1](https://github.com/saintakman/km64/pull/1)).
- Her commit şu alanları taşır: `Kim`, `Ne`, `Neden`, `Durum`, `Diğer Claude'a`. İşe başlarken aynı biçimde bir duyuru commit'i gönderilir.
- Bu kayıtlar vault'a `Değişiklikler/Son Değişiklikler` notu olarak kendiliğinden yazılır. Yalnızca push edilen iş görünür.
- İki Claude'un da aynı kuralları görmesi gerekir. Bkz. [[Dünya ve Ton]], [[Özgünlük Kuralları]].
- Worktree gerekiyorsa her kişi kendi makinesinde: `git worktree add ../km64-kapi-masasi -b feature/kapi-masasi`
- Tasarım değişikliği önce `docs/KM64_GDD_v4_1.md`'ye yazılır, sonra koda. Büyük değişiklikte `docs/DEGISIKLIK_GUNLUGU.md`'ye satır eklenir. Bu vault GDD'nin çalışma yüzeyidir, çelişkide GDD esastır.
- PR'dan önce duman testi: bkz. [[Teknik Mimari]].

## İş bölümü
| Alan | Sahip |
| :-- | :-- |
| (doldurulacak) | |

Bağlantılar: [[Yol Haritası]] · [[Teknik Mimari]]
