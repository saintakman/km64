---
tags: [km64, tasarim, gorsel]
---
# Görsel Dil

## Teknik görünüm
PS1 low-poly, nearest-neighbor dokular, düşük iç çözünürlük (`SubViewport`), Bayer dithering. Genel teknik referans: doku çözünürlüğü, sis, vertex jitter, tek bir oyuna yaslanmadan.

## Yazılar
Piksel fontlar kalktı. Menü, tabela ve kitapçık ve bütün ekran yazıları Barlow; mektup, karne, yol fişi, görev kâğıdı ve pusula daktilo gibi Courier Prime, el yazıları Caveat, gazete Old Standard. Yazı ve menüler pencerenin kendi çözünürlüğünde çizilir, iri piksel yalnızca üç boyutlu görüntüdedir (`scripts/retro_screen.gd`, `scripts/type_face.gd`).

## İç mekân
Krem-okra bakalit kabin, mavi-gri linolyum, pirinç kenar şeridi, turuncu okuma lambaları, laminat kaplama.

## Dış mekân
Tren ER9 banliyö trenine benzer: yeşil yivli gövde, turuncu kuşaklar, yuvarlak burun → [[MV-761]].
Kurşuni gece, sodyum-turuncu peron lambaları, şablon (stencil) yazılı tabelalar, siyah-beyaz km direkleri.

**Garların havası:** Sis lambaların çevresinde parlar, kar ışığın içinde görünür, ufukta garın kendi ışığı durur: kapalı şehirlerde kızıl, ormanda neredeyse yok. Kapalı şehirlerin lambası sodyum değil, soğuk beyazdır → [[Garlar]].

**Gündüz seferleri:** Bulutlu gri gök, yumuşak gölge, yoğun sis, sönük lambalar, soluk renkler. Tek sıcak renk yine vagonun içidir. Günler: [[Kampanya Haftaları]].

## Ekran arayüzü (Sessiz)
Kutu ve çerçeve yok, sahnenin üstünde ince beyaz yazı var. Ekranda sürekli yalnızca saat durur. **Tab** günü, görevi, parayı ve tuşları açar; görev ya da para değişince kendiliğinden kısa süre görünür. Sürerken hız, kol ve sıradaki garın çizgisi eklenir. Konuşma, üstünde konuşanın adıyla altyazı gibi çıkar. Seçili satırın altı çizilir. Kâğıtlar (mektup, görev kâğıdı, pusula) gerçek kâğıt gibi durur. Kod: `scripts/quiet_hud.gd`, `scripts/quiet_button.gd`, `scripts/menu_style.gd`.

- **Hat çizgisi:** Esc ekranı, ana menü, kayıtlı oyunlar ve sürüş göstergesi aynı çizgiyi kullanır. Seçenek bir duraktır, seçim oraya kayan kırmızı trendir. İlerlemeyi silebilen seçenekler kesik raydadır, boş kayıt yuvası soluk duraktır. Konuşmada ve kapı masasında kullanılmaz (`scripts/line_track.gd`).
- **Nişan:** yarı saydam küçük nokta, halkası yoktur; eşyanın üstüne ya da çok yakınına gelince yanında ad ve iş yazar (`scripts/aim_ring.gd`).
- **Ele alınan eşya:** arka plan flu, eşya ortada, adı ve cümlesi sağda; kutu yok (`scripts/inspect_view.gd`).

## Hareket
Ekrandaki ve dünyadaki hareketler yavaş başlar, yavaş biter: yürüyüş, bakış, kapılar, bavul kapağı, ele alma. Kamera sallanması ayardan kapatılır.

## Açılış ekranı ve ikon
Gündüz, sisin içinde karlı çamlar ve aralarından gelen tren; üstte ince **Km 64**, altında "Sefer 761, 1987 kışı". Menü altta, bir hattın durakları gibi tek sıradır. Üstüne kar yağar. Resim oyunun içinden çekilir, dışarıdan görsel kullanılmaz. Üstünde ana menü durur → [[Oyunun Girişi]]. Masaüstü simgesi gece karında duran, üstü karlı **64** levhalı siyah-beyaz kilometre direğidir (`tools/simge/`, `assets/icon/`).

## Tablolar ve afişler
Trende, gar cephelerinde ve salonlarda devlet afişleri, manzara tabloları, genelgeler. Hepsi bizim çizimimiz (`tools/afisler.py`, `scripts/poster.gd`). Gerçek afiş ya da amblem kopyalanmaz. 22 afiş, 5 tablo; trende aynı afiş iki kez asılmaz.

**Asma kuralı:** Hiçbir tablo ya da tabela duvara, pervaza, direğe girmez, önünü sabit bir şey kapatmaz. `tests/clipping_test.gd` bütün garlarda ve trende hepsini tek tek ölçer.

## İnsanlar
Herkes konsept görseldeki yolcular gibidir: gerçek insan oranları, ince uzun yüz, elle boyanmış kumaş dokusu, kalın palto, kasket ya da başörtüsü, valiz. Kadın ve erkek yolcular var; her garda binenlerin yarıya yakını kadındır. Belgedeki fotoğraf yolcunun kendi yüzüdür, sahte belgede başka biridir.
İnsanlar modüler parçalardan kodla üretilir: gövde, palto, şapka, saç ve 21 farklı yüz (çocuk ve asker dahil). Yeni kişi yeni birleşimle eklenir, dışarıdan karakter alınmaz. Yalnızca kafanın temel ağı MakeHuman'dandır (CC0). Yürürken ayakları kaymaz, ateşin başında ellerini ısıtırlar.
Kod: `tools/yolcular/`, oyunda `scripts/figure_model.gd` ve `scripts/figure.gd`.

## Belgeler
Her belgenin kendi kâğıdı var. Mühürler **mor anilin mürekkebiyle** basılı. Kuzey Hattı'nın işareti **kırık makas**. Bkz. [[Belgeler ve Hatalar]].

## Peron / vagon ışık karşıtlığı
| Peron | Vagon |
| :-- | :-- |
| Sodyum lambası, kurşuni gece | Turuncu lamba |
| Keskin rüzgâr, muhafız silüetleri | Boğuk rüzgâr, kalorifer |
| Kamera hafif titrer, omuzlar kalkık | Kamera gevşer (FOV +2), titreme durur |

## Toplanacak özgün referanslar
- Gerçek 1970–80'ler Doğu Avrupa motorlu tren ve ray otobüsü iç mekânları
- Sodyum buharlı istasyon aydınlatması altında karlı peron fotoğrafları
- Sovyet dönemi takograf ve küçük analog sürücü panelleri
- Dönem perfore bilet koçanları, mor anilin mühürler, katlanır karton kimlik karneleri

Referans görseller depoya konmaz. Bkz. [[Özgünlük Kuralları]]. Kendi ürettiğimiz görseller [[Konsept Görseller]] notundadır.

Bağlantılar: [[Tasarım]] · [[MV-761]] · [[Sığınak ve Ses]]
