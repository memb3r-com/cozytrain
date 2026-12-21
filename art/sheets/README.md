# Sheet desain Cozy Train

Gambar acuan untuk desain ulang. Semuanya hasil render langsung dari game (karakter SVG di `godot/scripts/spr.gd`, gerbong di `godot/scripts/train.gd`).

- `Sheet Pose Kru.png` · `Sheet Pose Pengacau.png` · `Sheet Pose Penumpang.png`: 8 pose per karakter (Diam, Jalan 1, Jalan 2, Duduk, Bekerja, Tidur, Datar, Marah)
- `Sheet Gerbong.png`: lokomotif + 32 gerbong
- `pose/`: tiap pose terpisah, latar transparan, 480×780 (tidur 760×320). Kaki karakter ada di tepi bawah.
- `gerbong/`: tiap gerbong terpisah, ukuran penuh

Ukuran di game: karakter berdiri ±165 px, gerbong 1040×490 px (lokomotif 760 px), dalam dunia 1920×1080.
Membuat ulang sheet: `godot --path godot -- --fresh --sheets=/tmp/sheets` lalu `python3 tools/compose_sheets.py /tmp/sheets art/sheets`.
