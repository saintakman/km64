---
tags: [km64, oynanis, mekanik]
---
# Sürüş

**İlke:** Oyuncuyu yavaş gitmeye zorlama.

## Hız ve zaman
- Normal seyir **70–80 km/s**. Gündelik gözlemler (karanlık köy, Km 38 lambası) bu hızda yapılır, yalnızca o yöne bakmak gerekir (gözlem eşikleri 90 km/s'ye çıkarılmıştı).
- **Zaman ölçeği:** Oyun saati 10 kat hızlı akar ve kilometre saatle ilerler: 50 km'lik etap 75 km/s ile yaklaşık 4 dakikadır. Manzara gerçek hızda akar, 1 km = 100 m manzara.
- **Tarife payı** (kalkacak, kod bekliyor, bkz. [[Yeni Şehir]])**:** her seferde 6–8 dakika. Oyuncu bunu yavaşlamaya, isteğe bağlı durağa ya da peronda kalkış saatini aşan sorguya harcar. Bkz. [[Kapı Masası]]. Pay bitince rötar başlar (−15 R).
- Kritik anlar **doğal yavaşlama bölgelerinde** olur.

| Bölge | Km | Hız |
| :-- | :-- | :-- |
| Km 64 makası | 62–65 | 30 km/s (her gece, arızada zaten duruyorsun) |
| Viyadük | 274–288 | 40 km/s |
| Tipi | — | 50 km/s |

Viyadükte ve tünelde (Km 298–301) trenden inilmez.

## Fren, hava ve korna
Fren hava ister: kompresör kapalı kalır, basınç düşerse fren zayıflar. Kum püskürtme freni kısa süre güçlendirir. Korna **H**. Tuşların tamamı → [[MV-761]].

## Temel ekipman (Gün 1)
- **Sabit Hız Kolu:** Hızı korur, kırmızı sinyalde ve makas yaklaşımında kendiliğinden bırakır.
- **Uyanıklık Zili:** Kabin boşken 90 sn'de bir çalar. 30 sn içinde susturulmazsa acil fren ve rötar.

Kolun kademeleri: fren, boş, 30, 50, 70, 80. Kol, sınırı aşan bir hız tutuyorsa yavaşlama bölgesinden 3 km önce boşa düşer, frene oyuncu basar.

## Durum (Faz 0)
`scenes/TrainTest.tscn` ile denenir (F5). Var: vagon içinde yürüme, hız kolu, akan hat, köyler, Mavi Lamba, Km 64 makası, canlı [[Garlar]], fren uyarısı, garda biniş, oturarak sürüş, **M** ile [[Hat Haritası]], kabin radyosu, tuşlu konsol, [[Seyir Defteri]]. **N** sonraki gara, son gardaysa ertesi güne geçer, **G** gündüz ve geceyi değiştirir. Yok: uyanıklık zili, sinyaller, tarife payı.

## Gara yanaşma
Yaklaşırken ekranda kalan mesafe, sırası gelince "şimdi fren" uyarısı görünür. Peron boyunca durulan her yer kapıya denk gelir. Masa yalnızca garda kurulur.

## Gar dışında inme
- Kol frendeyken hat üzerinde her yerde durulup kapıdan inilir. Açılır basamak kara iner, trenin çevresinde yürünür.
- Oyuncu dışarıdayken tren kalkamaz. Yaklaşık 45 m yana, 60 m ileri ve 75 m geri gidilebilir, daha uzağa gidilmez.
- Peronun ucuna denk gelen yerde kapı açılmaz.
- Şimdilik yalnızca yürünür. Kulübe, makas ve köylerde etkileşim yok.

## Yürüme ve koşma
WASD yürür (1,9 m/s), **Shift** basılıyken koşar (4,2 m/s), **Ctrl** basılıyken eğilir (1,0 m/s). Yorulma yok.

## Kabin Dürbünü
Yavaşlama bölgelerinde fark etme süresini yarıya indirir.

## Nöbet Devri (Gün 4'te açılır)
Eğitim günlerinde (Gün 1–3) yoktur. Zaman atlama ücretsiz. Atlanan yoldaki gözlemler deftere girmez.

## Kaçırmak ceza değil
Kayıt yoksa ilgili hata üretilmez. Aynı bilgiye başka yollar vardır.

Bağlantılar: [[Seyir Defteri]] · [[Hat Haritası]] · [[Ekonomi ve Yükseltmeler]] · [[MV-761]]
