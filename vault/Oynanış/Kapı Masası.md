---
tags: [km64, oynanis, mekanik]
---
# Kapı Masası

Biniş mekaniği. Karar aletle verilir.

## Akış
1. **Yanaşma:** Peron dur işaretine göre frenlersin, kapıyı açarsın. Kapıya asılı katlanır masa açılır. Sen basamakta, yolcular karda sıradadır.
2. **Kontrol:** Elini uzatırsın, belgeler masaya düşer. Yakınlaştırır, çevirir, UV lambanla altına tutarsın. Şüpheli alanı kalemle daire içine alıp sorgu defterindeki karta sürüklersin.
3. **Zaman:** Hedef yolcu başına 40–60 sn. Yolcuların bekleme sabrı yoktur, sınır trenin kalkış saatidir. Her istasyonda peron saati kalkışa kalan süreyi gösterir. Süre kapıdaki yolcu sayısına göre belirlenir (başlangıç değeri: yolcu başına 60 sn). Süre dolunca yolcular gitmez, ama geçen her dakika tarife payından düşer. Pay bitince rötar başlar. Bkz. [[Sürüş]].
4. **Karar**
   - **Onay:** Kondüktör zımbasıyla Yol Fişini delersin. Delik 761'e özgü bir şekildedir.
   - **Red:** Belgeleri geri uzatırsın.
   - **İhbar:** Fişe kırmızı kalemle çarpı atar, peron muhafızına el sallarsın.
   - **Rüşvet:** Belgelerin arasında para görünür, alırsan cebine girer.
5. **Yerleştirme:** Yolcuya pirinç bir ranza fişi verir, numarasını Yol Fişine yazarsın. Koridordaki **manifesto panosunda** kompartıman yuvasına isim kartı takarsın.
6. **Kalkış:** Kapıyı kapat (**ilk nefes**), kabine dön, yeşil feneri göster.

## Ranza
4 kompartımanda 8 ranza. Devlet 4. Kompartımana el koyduğu gecelerde (Gün 15+) 6, Gün 29+ askerler 1. Kompartımana yerleşince 6, ikisi aynı geceye denk gelirse 4 ranza. `allocate_berth(occupied, blocked)`.

## Uyandırma
Kapıya vurarak: 1/2/3 vuruş = nazik/normal/sert. Derin uyuyanlar için fener.

Bağlantılar: [[Belgeler ve Hatalar]] · [[Vardiya Döngüsü]] · [[Sığınak ve Ses]] · [[Oynanış]]
