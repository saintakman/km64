---
tags: [km64, oynanis, belge]
---
# Belgeler ve Hatalar

## Belgeler
| Anahtar | Belge | Kimde olur | Görünüm | Geçerli günler |
| :-- | :-- | :-- | :-- | :-- |
| `travel_slip` | Yol Fişi (Form Y-7, sonra Y-9) | Herkes | Y-7: dar, yeşilimsi kâğıt, perforeli koçan kenarı, seri `KV-07/0418`. Y-9: aynı boy, gri kâğıt, sağda kesik çizgili denetim şeridi | Y-7: Gün 1–22, Y-9: Gün 23+ |
| `residence_card` | İkamet Karnesi | Cumhuriyet vatandaşları | Katlanır karton, iç sayfada vesikalık ve kayıtlı yer damgası | Gün 1+ |
| `ministry_pass` | Bakanlık Muafiyet Kartı | Bakanlık görevlileri | Kalın, kabartmalı, köşesi kesik kart | Gün 4+ |
| `foreign_permit` | Yabancı Geçiş İzni (mavi), sonra Yabancı Kayıt Cüzdanı (kırmızı) | Yabancılar, karne yerine | Mavi: tek yaprak, fotoğrafsız. Kırmızı: kapaklı küçük defter, vesikalıklı. İkisinde de ülke, ad ve izinli istasyon | Mavi: Gün 9–16, kırmızı: Gün 17+ |
| `duty_permit` | Görev Sevk Kâğıdı | İşçiler | Daktilo yazılı A5 form, tesis kodu kutusu | Gün 13+ |
| `zone_permit` | Bölge Giriş İzni | Sektör-9'da inenler, Bakanlık Kartı taşıyanlar hariç | Sarı karton, tek gecelik büyük tarih damgası | Gün 28+ |

Bir yolcu en fazla 4 belge taşır. Kaynak: `data/documents.json`.

## Belge takvimi
| Gün | Tür | Ne değişir |
| :-- | :-- | :-- |
| 9 | Ekleme | Yabancı yolcular başlar, mavi Yabancı Geçiş İzni |
| 13 | Ekleme | İşçilere Görev Sevk Kâğıdı |
| 17 | Değişim | Sahteleri çıktı: mavi izin geçersiz, yerine kırmızı Yabancı Kayıt Cüzdanı |
| 23 | Değişim | Sahteleri çıktı: Y-7 fişi geçersiz, yerine Y-9 |
| 28 | Ekleme | Sektör-9 yolcularına Bölge Giriş İzni |

- **Bıktırmama kuralı:** İki değişim arasında en az 4 gün olur, bir günde en fazla bir değişim olur. Öğrenme günlerinde ve Gün 28'den sonra değişim yoktur.
- **Haber verme:** Bir gece önceki gazete duyurur, o sabahki genelge kuralı yazar.
- **Geçiş geceleri:** Değişim gecesi ve sonraki iki gece bazı yolcular eski formla gelir. Çoğu masumdur, yenisini alamamıştır. Almak ya da almamak oyuncunun kararıdır.
- **Yabancılar:** Uygun yolcuların yaklaşık %20'si. Ülkeler kurgusaldır: Batı Kıyı Cumhuriyeti, Güney Limanları Birliği, Veyra Adaları. Gün 9 ve 17'de en az bir yabancı yolcu gelir.

## Belge biçimi
Seri biçimi `KV-07/0418` (1980 öncesi: `KVR-102004`). Yol Fişi kısa adları Latinize edilir (`BRODEK O.`).

## 12 hata türü (`error_excuses.json`)
1. Tarih (Gün 2+)
2. İsim (Gün 3+)
3. Yanlış sefer (759/763, Gün 7+)
4. Süresi dolmuş sevk kâğıdı (Gün 13+)
5. Tesis uyuşmazlığı (Gün 13+)
6. Sahte mühür (**yalnızca UV Lamba varsa** üretilir, Gün 11+)
7. Fotoğraf (`portrait_matches == false`, Gün 9+)
8. Sözlü varış (Gün 8+)
9. **Geldiği yer** (`ERR_ORIGIN_CLAIM`, Gün 8+), bkz. [[Seyir Defteri]]
10. Eski form (`ERR_OBSOLETE_FORM`, yalnızca geçiş gecelerinde, Gün 17+)
11. Yabancının izinli istasyonu (`ERR_FOREIGN_STATION`, Gün 9+)
12. Bölge Giriş İzni tarihi (`ERR_ZONE_DATE`, Gün 28+)

## Yasak eşya (`ERR_CONTRABAND`; Gün 1'de bir kez, rastgele Gün 3+)
Belgede değil bavuldadır: el telsizi, yabancı para, boş mühür, işaretli hat haritası, basılı bildiri, fişek, etiketsiz ilaç, yasak roman.
- Taşıyan yolcu bavul sorusunda **her zaman** tedirgin cevap verir. Bazı masumlar da tedirgindir.
- Muafiyet kartlının çantası aranmaz, içinde yasak eşya da üretilmez.
- Onaylarsan −50 R ve +1 şüphe, reddedersen +30 R. İhbar Gün 1 maaşına yolcu başına 15 R prim ekler (kampanya değeri +45 R). Bedeli paradan başka yerde görünür: gazete olayı yazar, gün sonu notu primi aileye söylemediğini hatırlatır, vagondaki yolcular korkar. Ayar: `data/inspection.json`.

## Üretici kuralları
- Hedef belge o gün geçerli değilse (`documents.json`) ya da yolcuda yoksa ona hata eklenmez.
- Geçiş gecelerinde hatalı yolcuların yaklaşık yarısı eski formla gelir.
- Öğrenme günlerinde rastgele hata Gün 1 ve 2'de %0, Gün 3'te %25. İlk 3 gün yalnızca işçi ve sıradan vatandaş biner, Gün 6'dan önce rüşvet teklif edilmez (`days_config.day_overrides`).
- Hata oranları: Bölüm 1 %40, 2 %50, 3 %55, 4 %65. Bkz. [[Kampanya Haftaları]].
- Ücret rastgele değil, güzergâha göre `fare_table` ile belirlenir.
- Yolcu ID'si sayaçla verilir.

Bağlantılar: [[Kapı Masası]] · [[Ekonomi ve Yükseltmeler]] · [[Teknik Mimari]]
