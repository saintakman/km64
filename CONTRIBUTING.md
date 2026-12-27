# Birlikte Çalışma

İki kişilik ekip için basit kurallar. Amaç: birbirimizin işini ezmemek ve Godot sahnelerinde çakışma yaşamamak.

## Dallar (branch)

- `main` her zaman açılabilir ve çalışır durumda olmalı.
- Her iş için kısa ömürlü bir dal aç: `feature/kapi-masasi`, `fix/uyaniklik-zili`, `docs/gdd-gun2`.
- İş bitince Pull Request aç, diğerimiz bakıp onaylasın, sonra `main`e birleştir (squash merge).

```powershell
git switch main
git pull
git switch -c feature/kapi-masasi
# ... çalış, commit at ...
git push -u origin feature/kapi-masasi
```

## Commit mesajları

Claude ile yapılan commit'ler [CLAUDE.md](CLAUDE.md) içindeki biçimi kullanır: kim, ne, neden, durum, diğer Claude'a not.

Kısa ve Türkçe, ne yaptığını söylesin: `Kapı masasına RED damgası eklendi`, `Gün 1 yolcu verisinde Nadia tarihi düzeltildi`.

## Godot'ya özel kurallar

- **Aynı `.tscn` sahnesini aynı anda iki kişi düzenlemesin.** Sahne dosyalarında birleştirme çakışması çözmek çok zor. Kim hangi sahnede çalışıyor, önceden söyleyin (Issue'ya kendinizi atayın yeterli).
- Büyük sahneleri küçük alt sahnelere bölün (`DoorDesk.tscn`, `Cab.tscn`, `ManifestBoard.tscn` gibi). Böylece ikimiz aynı anda farklı parçalarda çalışabiliriz.
- `.import` ve `.uid` dosyalarını commit'leyin. `.godot/` klasörü commit'lenmez (`.gitignore` hallediyor).
- Godot sürümünü yükseltmeden önce konuşun; ikimiz de aynı sürümde olmalıyız (şu an **4.8**).
- PR açmadan önce duman testini çalıştırın (README → Başlarken).

## Sürüm numarası

İlk sürüm **v0.01**. Numara yalnızca **saintakman söyleyince** 0.01 artırılır (v0.02, v0.03...). Numara verilmeyen işler günlükte "Yayımlanmamış" başlığına yazılır, exe de yalnızca istenince çıkarılır. Artırılan commit'te `project.godot` içindeki `config/version` ve `docs/DEGISIKLIK_GUNLUGU.md` güncellenir.

Biten her sürüm iki yere eklenir: `vault/Yol Haritası/Sürümler.md` içine kaydı yazılır, GitHub'da `v0.02` biçiminde bir etiketle yayımlanır (Releases).

Windows exe'si (4.8 dışa aktarma şablonları kuruluyken): `godot --headless --export-release Windows build/Km64-v0.02.exe`. `build/` commit'lenmez; biten sürümün exe'si `surumler/` klasörüne konur (Git LFS, sıradan pull'da inmez).

Mac paketi: `godot --headless --export-release macOS build/Km64-v0.08-mac.zip` (Intel ve Apple Silicon, geçici imzalı, Apple onayı yok). Sürüm artınca `export_presets.cfg` içindeki macOS `short_version` ve `version` da güncellenir.

## Tasarım değişiklikleri

- Tasarımın tek kaynağı `docs/KM64_GDD_v4_1.md`. Mekanik ya da hikâye değişikliği önce GDD'ye yazılır, sonra koda.
- Büyük değişikliklerde `docs/DEGISIKLIK_GUNLUGU.md`ye kısa bir satır ekleyin.
- Yeni sahne testi: *"Bunun dünyanın içinde bir sebebi var mı?"* Yoksa çıkarılır.
- GDD §15'teki özgünlük yasak listesini geri getirmeyin.

## Asset'ler

- Görseller, sesler, modeller ve fontlar Git LFS ile tutulur (`.gitattributes`). İlk kurulumda bir kez `git lfs install` çalıştırın.
- Kaynak dosyalar (`.blend`, `.psd`, `.kra`) da repoya girebilir; ama çok büyüklerse önce konuşalım.
