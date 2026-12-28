---
tags: [km64, roadmap]
---
# Yol Haritası

Depo: https://github.com/saintakman/km64

## Sürüm
Şu anki sürüm **v0.09**. Yalnızca saintakman söyleyince 0.01 artar: v0.02, v0.03... Numara `project.godot` içinde (`config/version`) ve Esc menüsünde görünür. Sürümlerin içeriği: [[Sürümler]].

## Fazlar
- [ ] **Faz 0 — Greybox.** Çekirdeğin keyifli olup olmadığını test eder.
  - [ ] Kapı masası + karar damgaları → [[Kapı Masası]] (tren sahnesine bağlandı, garda sahne atlamadan açılıyor)
  - [ ] Kapı kapanınca "ilk nefes" geçişi (ses filtresi, müzik, kamera gevşemesi) → [[Sığınak ve Ses]]
  - [ ] Sabit hız kolu + uyanıklık zili → [[Sürüş]] (kol ve yürünebilen tren hazır, zil yok)
  - [ ] Canlı garlar ve gri gündüz → [[Garlar]] (ilk taslak hazır)
  - [ ] Üç vagon, makinistin eşyaları ve harita → [[MV-761]], [[Sığınak ve Ses]], [[Hat Haritası]] (ilk taslak hazır)
  - [ ] Seyir defteri ile tek bir karanlık köy ve `ERR_ORIGIN_CLAIM` → [[Seyir Defteri]] (ilk hali hazır, sorgu kartları yok)
- [ ] **Faz 1 — Görsel ve ses kimliği.** → [[Görsel Dil]]
- [x] **Yaşam sistemi (GDD v4.3).** 35 günün hepsi oynanıyor → [[Yaşam Sistemi]]
- [ ] **Faz 2 — Gün 1 Vertical Slice.** → [[İlk 6 Gün Yolcuları]]
- [ ] **35 günün hikâyesi ve yedi kasaba.** Oynanıyor, kişinin denemesi bekleniyor → [[35 Gün]]
- [ ] **Yeni Şehir hikâyesi.** → [[Yeni Şehir]]
  - [x] 1. Notlar, vault ve `data/` (yazıyla oynanır)
  - [ ] 2. Olayları yer başlatır; süre ve bekleme cezaları kalkar
  - [ ] 3. Kura vagonu 761-K
  - [ ] 4. İzler, diyaloglar ve yeni belgeler sahnede
  - [ ] 5. Ara sahneler ve final sahnesi
- [ ] **Faz 3 — A katmanı (Bölüm 1–2), sonra B katmanı (Bölüm 3–4).** → [[Kampanya Haftaları]]
- [ ] **Faz 4 — Cila, Steam demosu (Gün 1–3).**

Faz 0'daki üç madde keyifliyse oyunun çekirdeği doğrudur. Değilse Faz 1'e geçilmez.

## Ön koşullar
- [ ] Depo kurulumu ve çalışma düzeni → [[Çalışma Düzeni]]
- [x] Godot 4.8 başlangıç projesi depoda: `data/`, `scripts/`, `DataLoader` autoload, duman testi → [[Teknik Mimari]]
- [ ] [[Açık Sorunlar]] listesindeki kararlar verildi

Bağlantılar: [[Oynanış]] · [[Hikaye]] · [[Tasarım]]
