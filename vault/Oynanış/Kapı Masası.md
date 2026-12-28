---
tags: [km64, oynanis, mekanik]
---
# Kapı Masası

Biniş mekaniği. Karar aletle verilir.

## Akış
1. **Yanaşma:** Peron dur işaretine göre frenlersin, kapıyı açarsın. Kapıya asılı katlanır masa açılır. Sen basamakta, yolcular karda sıradadır. Masa yalnızca **garda, tren dururken** kurulur. Gar dışında da kapı açılır, ama masa kurulmaz: açılır basamaktan karın üstüne inilir. Açık kapıda "masayı aç" deyince katlanır masa içerideki duvardan kapı ağzına iner ve kamera masa başına kayar: sahne değişmez, gar arkada yaşamaya devam eder. Masada belge varken kalkılmaz. Masa kapalıyken açık kapıdan perona inilebilir. Bkz. [[Garlar]].
2. **Kontrol:** Yolcu kapıya varınca belgelerini masaya bırakır. Eline alıp okur, çevirir, UV lambanla altına tutarsın. En fazla iki belge yan yana tutulur. Şüpheli alanı kalemle daire içine alıp sorgu defterindeki karta sürüklersin.
3. **Zaman** (süre baskısı kalkacak, kod bekliyor, bkz. [[Yeni Şehir]])**:** Hedef yolcu başına 40–60 sn. Yolcuların bekleme sabrı yoktur, sınır trenin kalkış saatidir. Her istasyonda peron saati kalkışa kalan süreyi gösterir. Süre kapıdaki yolcu sayısına göre belirlenir (başlangıç değeri: yolcu başına 60 sn). Süre dolunca yolcular gitmez, ama geçen her dakika tarife payından düşer. Pay bitince rötar başlar. Bkz. [[Sürüş]].
4. **Karar** Son belge de geri verilince kesinleşir. Fişe tek damga basılır, geri alınamaz. Damgasız fiş geri verilemez.
   - Belgeyi eline alınca ekranın sağında iki halka belirir: **1 Onay**, **2 Red**. Seçtiğin kaşe eline gelir, bastıktan sonra yerine döner.
   - **Onay:** Yol Fişine yeşil ONAY damgasını basarsın.
   - **Red:** Yol Fişine kırmızı RED damgasını basarsın.
   - **İhbar:** Yasak eşyayı eline aldığın an seçenek çıkar, iki basışta kesinleşir. Yolcu bir cümle söyler, subay ve asker gelip onu götürür, bavulu karda kalır, sıradaki yolcu bunu görmüştür.
   - **Rüşvet:** Belgelerin arasında para görünür, alırsan cebine girer.
5. **Yerleştirme:** Yolcuya pirinç bir ranza fişi verir, numarasını Yol Fişine yazarsın. Koridordaki **manifesto panosunda** kompartıman yuvasına isim kartı takarsın.
6. **Kalkış:** Kapıyı kapat (**ilk nefes**), kabine dön, yeşil feneri göster.

## Kitapçık, sorular, bavul
- **Kural kitapçığı:** masadaki kırmızı kitapçık ya da K. O günün belgeleri, kontrol listesi, yasak eşyalar.
- **Sorular:** yolcunun iki yanında durur, belge ele alınınca sola toplanır: nereye, nereden, neden, doğum yılı, bavul var mı, bavulu aç. Hatalı yolcunun cevabı hatasını ele verir.
- **Bavul:** Açtırınca gerçek bavul masaya gelir, kapağı kalkar, içinde üç boyutlu eşya durur (30 model). Üstte giysi serilidir; giysi kaldırılıp kenara konur, yasak eşya çoğu kez onun altında, bazen kapağın astarında çıkar.
- **Ele alma:** Tıklanan şey ele alınır: arka plan flulaşır, sağında adı ve tek cümlesi yazar, sürükleyince döner. Yasak eşyada hemen **Bunu sor**, **Askerlere haber ver** ve **Yerine koy** çıkar. Bavul kapansa da iki soru listede kalır. İlk cevap kaçamak, ikincisi doğruya yakındır.
- **İlk bulgu:** Gün 1'de Korvan sırasında tam bir yolcu yasak roman, etiketsiz ilaç ya da yabancı para taşır; böylece bavul, soru ve ihbar ilk günden öğrenilir. Rastgele yasak eşya yine Gün 3'te başlar.
- **Yolcu tepkisi:** Yolcu karara söz ve hareketle karşılık verir: sevinir, korkar, yalvarır. Trende oturan yolcuyla konuşulur; o seferde biri götürüldüyse kompartımanlar korkuludur, yasak eşyasıyla alınan yolcu ise bunu unutmaz.
- Yasak eşya kuralları: [[Belgeler ve Hatalar]].
- Kaynak: `data/inspection.json`. Kod: `scripts/inspection.gd`, `question_menu.gd`, `desk_papers.gd`, `bag_view.gd`, `bag_model.gd`, `item_models.gd`, `inspect_view.gd`, `boarding.gd` (`report()`).

## Durum (Faz 0)
`scenes/TrainTest.tscn` içinde, garda denenir (F5). Var: sahne atlamadan masaya geçiş, sıra, inen ve binen yolcular, belgelerin masaya düşmesi, taşıma, çevirme, iki belgeyi karşılaştırma, Onay ve Red halkaları, kural kitapçığı, sorular, üç boyutlu bavul arama, ihbar ve askerlerin yolcuyu götürmesi, ONAY ve RED kaşeleri, geri verme. Yok: kalkış saati, UV, kalemle daire, rüşvet, ranza fişi.

## Ranza
8 kompartımanda 16 ranza. Devlet 4. Kompartımana el koyduğu gecelerde (Gün 15+) 14, Gün 29+ askerler 1. Kompartımana yerleşince 14, ikisi aynı geceye denk gelirse 12 ranza. `allocate_berth(occupied, blocked)`.

## Uyandırma
Kapıya vurarak: 1/2/3 vuruş = nazik/normal/sert. Derin uyuyanlar için fener.

Bağlantılar: [[Belgeler ve Hatalar]] · [[Vardiya Döngüsü]] · [[Sığınak ve Ses]] · [[Oynanış]]
