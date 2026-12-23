# Cozy Train - Crew Simulator

Game simulasi pramugari kereta bergaya cozy, dibuat dengan **Godot 4.7**. Gameplay-nya mengikuti Cozy Kost (seret & lepas, kru otomatis, pengacau, upgrade), tapi tampilannya **horizontal**, jadi enak dimainkan di PC maupun HP posisi lanskap.

## Level 1–9

Tiap level = 1 masalah baru + 1 kru yang mengatasinya. Masalahnya muncul dulu dan kamu yang menangani; setelah misinya selesai krunya bergabung gratis dan perannya bisa dimainkan. Naik level butuh **XP penuh dan misi selesai** (pil misi di kiri atas). Semua angkanya ada di `LEVELS` (`scripts/data.gd`).

| Lv | Kru | Yang baru | Misi |
|---|---|---|---|
| 1 | Masinis + Pramugari | Lokomotif + 1 Ekonomi: sapa, tunjukkan kursi, angkat koper | Antar 10 penumpang ke kursinya |
| 2 | Petugas Kebersihan | Ekonomi ke-2 (gratis), sampah, siram tanaman | Bersihkan 10 sampah |
| 3 | Chef | Gerbong Restorasi (gratis) + troli, pesanan makanan | Antar 8 makanan |
| 4 | Barista | Minuman & camilan, combo, Ekonomi Premium | Combo x3 |
| 5 | Keamanan | Pencopet, Gerbong Bagasi | Tangkap 2 pencopet |
| 6 | Pramugara | Gerbong Bisnis, kerja dibagi depan / belakang Restorasi | 2 bintang dalam satu perjalanan |
| 7 | Kondektur | Cek tiket, penumpang gelap, Kru Gadungan | Periksa 15 tiket |
| 8 | Medis | Penumpang sakit, Eksekutif | Rawat 3 penumpang |
| 9 | Teknisi | Vandalis, Sabotase, lampu padam, Pembangkit | Perbaiki 3 kerusakan |
| 10+ | Restorasi, Bagasi, Tiket | Luxury, Sleeper, Panoramic, Wisata, Gerbong Makan, kargo | – |

Rangkaian disusun otomatis (`TRAIN_ORDER`): Lokomotif → Bagasi → Ekonomi → **Restorasi** → Bisnis → Eksekutif → kelas atas → kargo → Pembangkit. Simpanan lama tetap dipakai: Gerbong Makan pertama berubah jadi Restorasi, level minimal 4, gerbong & kru lain tidak berubah.

## Cara main

- **Di stasiun:** tahan calon penumpang di peron, lalu seret ke gerbong. Gerbong yang cocok disorot hijau, yang tidak cocok merah (kursi penuh atau kelasnya terlalu mahal). Ketuk penumpang tanpa menyeret untuk menaikkannya otomatis ke gerbong terbaik.
- **Karakter utama:** pilih peran (pramugari, pramugara, kondektur, restorasi, barista, koki, kebersihan, keamanan, teknisi, bagasi, medis, petugas tiket) di Pengaturan (peran terbuka sesuai level). Jalankan dengan joystick kiri (PC: A/D), kerjakan tugas di dekatmu dengan tombol aksi kanan (PC: E). Kamu hanya bisa mengerjakan job desk peranmu; tugas lain dikerjakan kru yang direkrut. Kamera mengikuti karakter; geser layar untuk melihat-lihat.
- **Penumpang naik sendiri** ke gerbong yang sesuai tiketnya (masih bisa dipindah dengan tahan & lepas).
- **Job desk pramugari/pramugara:** sapa penumpang yang naik, dorong troli & layani pesanan, bantu menaikkan koper ke rak, tunjukkan kursi penumpang yang bingung (ikon ?), dan saat darurat panggil Petugas Medis / Keamanan.
- **Rak bagasi** di gambar gerbong kosong; tas & koper penumpang muncul di rak setelah dinaikkan (`tools/wagon_edit.py`, juga membuat kursi masinis baru).
- **Troli** adalah benda terpisah: ikut didorong saat berjalan, diparkir saat pramugari melakukan hal lain. Ketuk trolimu → menu besar; tahan & geser makanan/minuman ke meja penumpang yang memesan.
- **Koper** yang perlu dinaikkan punya panah kuning: tahan & geser ke rak bagasi.
- **Chef & barista** berjaga di balik konter Gerbong Restorasi (chef di kompor, barista di meja kopi) dan menyiapkan isi troli. Lapisan depan konternya `assets/wagons/restorasi_konter.png`.
- **Ngobrol:** ketuk penumpang yang tidak memesan (atau tombol aksi "Ngobrol"); penumpang & kru juga mengobrol sendiri.
- **Troli & Gerbong Restorasi:** Gerbong Restorasi wajib ada mulai Level 3. Pramugari/pramugara/restorasi mengisi troli di sana (tombol aksi "Isi keranjang"), lalu mengantar ke penumpang. Isi troli (9 tempat) diatur di tombol **Menu Troli**: 15 menu (minuman, camilan, makanan berat) dari `assets/items`.
- **Main bebas:** tombol **Lari** (tahan, PC: Shift), **Loncat** (PC: W/↑), **Pukul / Lempar** (PC: Q), **Tendang** (PC: K). Tombol aksi (PC: E) juga untuk interaksi: duduk / rebahan di kursi & kasur kosong, buka-tutup pintu sambungan gerbong, nyalakan/matikan lampu gerbong (sakelar dekat pintu), elus kucing di lokomotif, siram tanaman, angkat & taruh tas bagasi penumpang ke rak. Memukul pengacau mengusir mereka; memukul penumpang atau kru membuat mereka marah, rating turun, dan Petugas Keamanan akan menegur & mendenda.
- **Pindah kursi:** tahan penumpang yang sudah duduk (±0,3 detik) sampai terangkat, lalu lepas di gerbong lain. Saat diseret ke tepi layar, kamera ikut bergeser.
- **Kamera otomatis:** saat kereta melaju kamera mendekat dan mengikuti kamu; menjelang stasiun kamera menjauh supaya peron terlihat. Zoom manual menahan zoom otomatis selama 6 detik.
- **Decor:** tombol **Decor** (atau tombol Decor di daftar Gerbong) membuka mode hias. Tiap gerbong terdiri dari gambar gerbong kosong + item terpisah: gaya kursi & meja, lampu, tanaman, karpet, pajangan (64 pilihan, `scripts/decor.gd`). Ketuk kartu untuk memasang atau tarik ke gerbong, geser item untuk memindahkan, ketuk item untuk membalik / menyimpan ke gudang. Nilai kenyamanan dekorasi (maks +20) menambah mood penumpang yang naik. Gambar item dipotong dari ilustrasi oleh `tools/decor_shell.py` (gerbong kosong) & `tools/decor_items.py` (atlas item).
- **Alur kerja bertahap:** di stasiun & awal perjalanan kru menunjukkan kursi & menaikkan bagasi; pesanan baru muncul setelah ±10 menit kereta berjalan. Seperti penumpang kereta sungguhan, sekitar separuh penumpang tidak memesan apa pun, sisanya 1–2 kali per perjalanan.
- **Di perjalanan:** penumpang memesan kopi, teh, roti, nasi goreng, selimut, obat, dan lain-lain. Ketuk gelembung pesanan, nanti pramugari (kamu) mendatanginya. Ketuk sampah untuk menyapu, dan ketuk pengacau (tanda **!**) untuk menanganinya.
- **Melayani / Bersihkan:** tombol ini menyalakan mode otomatis untuk karaktermu.
- **Karyawan:** rekrut 13 jenis kru. Tab **Daftar Pengacau** berisi pengacau dan kru yang bisa menangani masing-masing. Saat ini ada 4 pengacau berilustrasi: Pencopet (Lv 5), Kru Gadungan (Lv 7), Vandalis (Lv 9), Pelaku Sabotase (Lv 9). Saat tertangkap mereka berpose ketahuan lalu lari kabur.
- **Upgrade:** naikkan kelas gerbong penumpang (Ekonomi → Ekonomi Premium → Bisnis → Eksekutif → Luxury) atau naikkan level gerbong lain. Gerbong juga bisa dijual.
- **Gerbong:** beli 9 tipe layanan penumpang dan 25 jenis gerbong fungsi. Gerbong kargo memberi pendapatan setiap tiba di stasiun, dan beberapa punya efek khusus (Pembangkit menambah 2 slot, Perawatan Rel membuat perjalanan lebih cepat, Derek mempercepat perbaikan, dst).
- **Rating** dihitung dari mood penumpang saat turun. Mood dipengaruhi pelayanan, kebersihan, kerusakan, dan pengacau di gerbong itu.

Kontrol PC: seret untuk menggeser kamera · roda mouse untuk zoom · A/D atau panah · 1/2/3 untuk kecepatan · Spasi untuk jeda.
Kontrol HP: geser dengan satu jari · cubit untuk zoom.

## Struktur

```
godot/project.godot     viewport 1920×1080 lanskap, renderer Compatibility
godot/scripts/data.gd   SEMUA angka & daftar: tipe layanan, 25 gerbong, 13 kru, 15 pengacau, pesanan, harga
godot/scripts/game.gd   waktu & rute, ekonomi, otak penumpang/kru/pengacau, input, simpan
godot/scripts/train.gd  menggambar lokomotif & tiap gerbong (3 lapis: back/mid/front), posisi kursi
godot/scripts/npc.gd    satu karakter: jalan, duduk, tidur, kerja, gelembung pesanan
godot/scripts/spr.gd    karakter chibi & ikon dari SVG (seragam per kru, aksesori per pengacau)
godot/scripts/bg.gd     langit, siang/malam, pemandangan parallax di balik jendela
godot/scripts/ground.gd rel & peron stasiun
godot/scripts/ui.gd     HUD, tombol bawah, panel Karyawan/Upgrade/Gerbong/Pengaturan
```

Progress tersimpan otomatis di `user://cozytrain_save.json` (di browser: penyimpanan situs).

## Build web dari HP

Workflow `.github/workflows/web-pages.yml` mengekspor versi web ke branch `gh-pages` setiap ada push ke `main`. Link main: https://memb3r-com.github.io/cozytrain/

## Mode uji (argumen setelah `--`)

```
godot --path godot -- --fresh --demo --nointro --at=20:00 --speed=3 --wait=8 --zoom=0.6 --shot=hasil.png
```

`--fresh` mulai baru · `--demo` isi kereta contoh · `--auto` naikkan penumpang & layani otomatis · `--sheet=crew|wagons|upgrade|settings` buka panel · `--lv=N` mulai di level N · `--lvlog=detik --ts=8 --lvbuy` main otomatis & catat kemajuan level · `--taptest` / `--arrtest` uji ketuk tugas / susun gerbong · `--dragtest` uji seret penumpang · `--movetest` uji pindah kursi.

Warna baju penumpang dibuat beragam lewat masker `*_mask.png` (dibuat oleh `tools/garment_masks.py`) dan shader `godot/shaders/cloth.gdshader`.
