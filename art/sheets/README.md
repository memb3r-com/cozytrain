# Sheet desain Cozy Train

Gambar acuan untuk desain ulang. Semuanya hasil render langsung dari game (karakter SVG di `godot/scripts/spr.gd`, gerbong di `godot/scripts/train.gd`).

- `Sheet Pose Kru.png` · `Sheet Pose Pengacau.png` · `Sheet Pose Penumpang.png`: 8 pose per karakter (Diam, Jalan 1, Jalan 2, Duduk, Bekerja, Tidur, Datar, Marah)
- `Sheet Gerbong.png`: lokomotif + 32 gerbong
- `pose/`: tiap pose terpisah, latar transparan, 480×780 (tidur 760×320). Kaki karakter ada di tepi bawah.
- `gerbong/`: tiap gerbong terpisah, ukuran penuh

Ukuran di game: karakter berdiri ±160 px, gerbong penumpang 1440×465 px, gerbong kargo 1040 px, lokomotif 600 px, dalam dunia 1920×1080. Gaya acuan: ilustrasi interior kereta tampak 3/4 (bangku booth berhadapan + meja, lorong kayu).
Membuat ulang sheet: `godot --path godot -- --fresh --sheets=/tmp/sheets` lalu `python3 tools/compose_sheets.py /tmp/sheets art/sheets`.
- `per-karakter/`: satu gambar per karakter (35 karakter × 8 pose). Buat ulang: `python3 tools/sheet_per_char.py /tmp/sheets art/sheets/per-karakter`

## Sprite ilustrasi kru (dipakai di game)

Sheet asli ada di `art/source/sheet_<peran>.jpg` (12 karakter: pemain, masinis, kondektur, pramugara, restorasi, koki, barista, kebersihan, keamanan, teknisi, bagasi, medis). `python3 tools/crop_art.py` memotong tiap pose jadi PNG transparan di `godot/assets/chars/<peran>/` beserta titik kaki di `anchors.json`. Pramugari Kereta memakai sprite pemain. Penumpang memakai 4 sprite (wanita, pria, kakek, nenek; folder penumpang_*). Petugas Tiket & pengacau masih memakai gambar kode sampai sheet-nya ada.
