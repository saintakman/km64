---
tags: [km64, oynanis, giris]
---
# Oyunun Girişi

## Ana menü
Devam et (en son kayıt), Yeni oyun, Kayıtlı oyunlar, Ayarlar, Emeği geçenler, Çıkış. Ayarlar: ses, müzik, fare hızı, bakış açısı, tam ekran, dil (Türkçe, İngilizce, Almanca).

Menüler, ekran yazıları, öğretici ve film çevrilidir. Belgeler, tabelalar ve insanların sözleri şimdilik Türkçedir.

## Kayıt
Bir otomatik, üç elle kayıt yuvası var. Tren farklı bir gara girince oyun kendiliğinden kaydeder. Bunun dışında oyuncu kabinin arkasındaki **yatağına** gidip bir yuva seçer; dolu yuvanın üstüne yazmak ikinci tık ister. Tren yoldayken de kaydedilir. Yükleme ana menüden ya da Esc menüsünden. Yeni oyun otomatik kaydın üstüne yazar ve önce sorar.

Kaydedilenler: gün, saat, trenin yeri ve hızı, sıradaki ve trendeki yolcular, seyir defteri, harita işaretleri, eşyalar, radyo, öğretici adımı. Kod: `scripts/save_slots.gd`, `scripts/save_card.gd`. Dosyalar: `user://kayitlar`. Test: `tests/save_test.gd`.

## Açılış filmi
Yaklaşık 103 saniye, Boşluk geçer. Kaynak: `data/newsreel.json`. Kod: `scripts/newsreel.gd`, plato `scripts/film_set.gd`.

1. **Karlanma (2–3 sn):** tüplü televizyon açılır.
2. **Ev:** Korvan'ın kenar mahallesinde derme çatma bir oda. Memurumuzu görürüz.

> Korvan, 1987 kışı. Memur olmaya geldim. Yedi ay oldu, hâlâ olamadım.
>
> Köydeki eve her ay para yollayacaktım. Bu ay yalnızca mektup yollayabildim.
>
> Altı dilekçe verdim. Altısı da aynı iki kelimeyle döndü. Yedincisi dilekçe değildi, kura kâğıdıydı.
>
> Radyoda çekiliş vardı. En son tek numara okundu: “Demiryolları, bir memur.” Kapı çalındı.
>
> “Yurttaş, tebrikler. İtiraz makamı yoktur.”
>
> Bir adam işini kaybetti, ben iş buldum. Nedenini sormadım.

3. **Görev emri:**

> Sefer 761'in önceki makinisti, vatana olan sevgisinin azlığı nedeniyle görevinden alınmıştır.
>
> Kendisi hakkında soru sorulmayacaktır.
>
> Yerine kurayla siz atandınız. 9 Şubat 1987 sabahı Korvan Garı'nda hazır bulunun.
>
> Tren aynı zamanda konutunuzdur, bu evi boşaltın. Kefiliniz: ailenizdir.

4. **Güneşin Hattı:** devletin renkli filmi. Çiçekli tren, saray gibi gar, pırıl pırıl kasaba, gülen insanlar. Bu güzellik oyunun hiçbir yerinde yoktur.

> İşte Kuzey! Güneşin hiç batmadığı, trenlerin hiç gecikmediği ülke!
>
> Garlarımız saraydır! Peronda kuyruk değil, çiçek olur.
>
> İşte Yeni Şehir! Mavi panjur, kırmızı saksı. Kurası çıkana bir bavul yeter!
>
> Burada herkes güler. Gülmek için gereken sebep devletçe karşılanır.
>
> Ve bu trenin başında artık sen varsın! Yurttaş Memur, güneş senin!

5. **Kesilme:** görüntü kopar. "Korvan Garı. Aynı sabah." Gri, karlı, gerçek gar.

## İlk sabah
Gün 1, 07:10. Oyuncu trendeki yatağının yanında başlar, tren Korvan'da durur. Devamı: [[Yaşam Sistemi]].

## Öğretici
17 kısa adım, yapılınca geçer. Kâğıt küçüktür, uzun metin ok tuşlarıyla kayar. **Enter** adımı, **Backspace** tümünü geçer, **T** gizler: etrafına bak, mektup, kapı, masa, belgeler, kural kitapçığı, sorular, damga, karar, sıra, kapıyı kapat, kalkış, harita, fren, iniş, görev kâğıdı, akşam. Kaynak: `data/tutorial.json`, kod: `scripts/tutorial.gd`.

Bağlantılar: [[Kapı Masası]] · [[Sürüş]] · [[Dünya ve Ton]] · [[Oynanış]]
