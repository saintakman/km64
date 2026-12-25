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

## Haber filmi
Yeni oyun *Kuzeyin Sesi* haber filmiyle başlar: siyah beyaz, 72 saniye, Boşluk geçer. Söylediği her şey resmî görüştür; gerçekle arasındaki fark oyunun konusudur. Kaynak: `data/newsreel.json`.

> Kuzey Birleşik İşçi Cumhuriyeti! Dünya kış uykusundayken Korvan'da trenler dakikasında kalkar.
>
> Sınırın ötesinde kuyruk, kıtlık ve yalan vardır. Bizde ise her yurttaşın bir işi, bir odası ve bir numarası vardır.
>
> Temra barajı geceyi yendi. Işık devletindir, faturası milletindir.
>
> Sevrak'ın fırınları hiç sönmez. Orada çalışanlar o kadar mutludur ki geri dönmek istemezler.
>
> Ama düşman uyumaz. Düşman silah değil, kâğıt taşır: yanlış bir harf, eski bir tarih, fazla ağır bir bavul.
>
> İşte bu yüzden Sefer 761 vardır. Üç vagon, üç yüz altmış iki kilometre ve bütün bunlar için tek bir memur!
>
> Treni o sürer, belgeyi o okur, damgayı o basar. Yorulmaz; çünkü yorgunluk bir görüştür.
>
> İyi memur merak etmez, kontrol eder. İşini iyi yapan insan iyi insandır. Gerisi ayrıntıdır.

## Yanaşma
Gün 1 gecesi, 21:42. Oyuncu kabinde oturur, tren Korvan'a yanaşır. Fren yapmasa da ilk garda tren kendiliğinden durur. Kalkış 22:00.

## Öğretici
15 kısa adım, yapılınca geçer. Kâğıt küçüktür, uzun metin ok tuşlarıyla kayar. **Enter** adımı, **Backspace** tümünü geçer, **T** gizler: kabin, hız kolu, ayağa kalk, kapı, masa, belgeler, kural kitapçığı, sorular, damga, karar, sıra, kapıyı kapat, kalkış, harita, görev. Kaynak: `data/tutorial.json`, kod: `scripts/tutorial.gd`.

Bağlantılar: [[Kapı Masası]] · [[Sürüş]] · [[Dünya ve Ton]] · [[Oynanış]]
