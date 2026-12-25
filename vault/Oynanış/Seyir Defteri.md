---
tags: [km64, oynanis, mekanik]
---
# Seyir Defteri

Kabin panelinin üstünde, iplikle bağlı kalemiyle resmî bir defter. **Serbest yazı yok.**

## Döngü
1. **Fark etmek:** Bir şeye ~1 sn bakarsan hafif bir kalem cızırtısı duyulur, defterin kenarına küçük bir not kâğıdı iliştirilir.
2. **Yazmak:** Kabinde nota tıklarsın, satır el yazısıyla kendiliğinden yazılır (oyunda ~20 sn). Örnek: *"23:14 — Km 41, Lomka: pencerelerde ışık yok, bacalarda duman yok."* Telsiz anonsları da aynı şekilde not olur.
3. **Unutmak:** Yazılmayan notlar bir sonraki istasyonda silinir.
4. **Kullanmak:** Yolcunun sözünde defterdeki bir kayda değen kelime daire içine alınabilir hâle gelir ve ilgili soru kartı açılır. Kayıt yoksa kart da yoktur.
5. **Bedeli:** Defter resmî bir belge. Müfettiş trene bindiğinde (şüphe 4) defteri okur ve örtbas maddesine aykırı her kayıt +1 şüphe getirir. Sayfayı yırtabilirsin, ama o sayfadan gelen ipuçlarını da kaybedersin.

## ERR_ORIGIN_CLAIM
Yolcular her zaman istasyonda biner. Bu hata biniş yeriyle değil, **istasyona gelmeden önce nerede olunduğuyla** ilgili. Hat kenarında istasyonu olmayan köyler var (`trackside_settlements`). Lomka'yı karanlık görüp deftere yazdıysan, *"Lomka'dan kızakla geldim"* diyen yolcunun sözü çürür. Kayıt o geceden ya da önceki gecelerden olabilir. Gündüz seferinde köyün boş olduğu pencereden değil, **tütmeyen bacadan** anlaşılır.

Veri tarafında: `dark_settlements` listesi üreticiye bağlam olarak verilir.

## Açık nokta
Km 14–41 arası köyler (Varnitsa, Lomka) yalnızca Bölüm 1'de sefer güzergâhında. Bkz. [[Açık Sorunlar]].

## Durum (v0.01)
- Fark edilenler: karanlık köy (gece ve gündüz), Km 38 mavi fener (gece), Km 64 kulübesinde ışık (tek sayılı günlerin gecesi). Metinler: `world_arc.window_observations` içindeki `note` ve `entry`.
- Tren duvarı görüşü keser, cam kesmez. Aynı şey bir seferde bir kez not olur.
- Kabinde deftere tıkla, alttaki not kâğıdına tıkla: satır yazılır. Sayfa yırtılabilir.
- Yazılan karanlık köy, Gün 8'den itibaren yolcunun yalanında geçebilir. Işığı yanan köyden gelen dürüst yolcular da vardır.
- Yok: sorgu kartları, müfettiş, örtbas bedeli, telsiz notları, öteki gözlemler. Defter oyunla birlikte kaydedilir → [[Oyunun Girişi]].
- Kod: `scripts/log_book.gd`, `scripts/log_menu.gd`. Test: `tests/log_test.gd`.

## Nöbet Devri
Eğitim bitince, Gün 4'te açılır. Zaman atlama ücretsiz, ama atlanan yoldaki gözlemler deftere girmez. Bkz. [[Sürüş]].

Bağlantılar: [[İpuçları]] · [[Örtbas Maddeleri]] · [[Belgeler ve Hatalar]] · [[Hat Haritası]]
