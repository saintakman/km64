# Obsidian vault'u

Projenin vault'u bu deponun `vault/` klasörüdür: Hikaye, Oynanış, Tasarım, Temel Öğeler ve Yol Haritası notları. Tema ve eklentiler de içindedir. Tasarımda çelişki çıkarsa `docs/KM64_GDD_v4_1.md` esastır.

## Kurulum

1. Bilgisayarda Git kurulu olmalı. Depoyu klonla ya da var olan klonda `git switch main` ve `git pull` çalıştır.
2. Obsidian'da "Open folder as vault" ile klonun içindeki `vault` klasörünü aç.
3. Obsidian eklentilere güvenip güvenmediğini sorarsa onayla.
4. Soldaki dal simgesine bas. `Değişiklikler/Son Değişiklikler` açılır ve 5 dakikada bir yenilenir.

Başka bir klasördeki eski vault kopyasını kullanmayı bırak. O kopyaya yazılan notlar depoya gelmez.

## Notları düzenleme

- Notlar da kod gibi `docs/…` dalında değişir ve Pull Request ile birleşir.
- Obsidian, klonda o an hangi dal açıksa onun notlarını gösterir. Diğerinin birleşen notlarını görmek için `main`de `git pull` çalıştır.
- Git eklentisinde otomatik commit'i açma, `main`e doğrudan yazar.

## Değişiklik takibi

`km64-degisiklikler` eklentisi (`vault/.obsidian/plugins/` altında) GitHub'daki bütün dalları okur ve `Değişiklikler/` notlarını yazar: kim, hangi dalda, hangi dosyalarda, hangi konuda çalışıyor ve Claude'lar birbirine ne not bıraktı.

Eklenti depoyu yalnızca okur. Kendi kopyasını kullanıcı klasöründeki `.km64-degisiklikler` içinde tutar, çalışma klasörüne dokunmaz. Yalnızca push edilen iş görünür. Bu notlar her bilgisayarda ayrı üretilir ve commit'lenmez.
