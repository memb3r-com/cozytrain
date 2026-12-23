class_name D
extends RefCounted
## Semua angka, daftar & koordinat Cozy Train. Ubah keseimbangan game cukup di sini.

## Warna baju penumpang ilustrasi: [hue 0..1, pengali saturasi, pengali terang]
const CLOTH := [
	[0.00, 1.1, 1.0], [0.06, 1.2, 1.0], [0.12, 1.2, 1.0], [0.25, 0.9, 0.95], [0.36, 1.0, 0.9],
	[0.47, 1.0, 0.95], [0.58, 1.0, 1.0], [0.63, 1.1, 0.75], [0.74, 0.9, 0.95], [0.86, 1.0, 1.0],
	[0.93, 0.8, 1.05], [0.08, 0.15, 0.85], [0.60, 0.2, 0.55], [0.03, 0.9, 0.6],
]
const SAVE_PATH := "user://cozytrain_save.json"
const SAVE_VER := 1

# ---------------------------------------------------------------- warna
const C_LINE := Color("5a3e2b")
const C_CREAM := Color("fff4dc")
const C_CREAM2 := Color("f6e6c4")
const C_GREEN := Color("9fd08a")
const C_BLUE := Color("9cc8ea")
const C_ORANGE := Color("f2b06b")
const C_YELLOW := Color("f6d36b")
const C_PINK := Color("f3a9a0")
const C_RED := Color("e0614a")
const C_TEXT := Color("4a3426")
const C_GOLD := Color("e7a93b")

# ---------------------------------------------------------------- tata letak dunia (piksel)
const CAR_TOP := 315.0        # atap gerbong
const CAR_BOT := 780.0        # bawah badan gerbong
const WALL_BOT := 672.0       # garis temu dinding & lantai (tampak 3/4)
const FLOOR_Y := 722.0        # garis kaki NPC yang berjalan di lorong
const SEAT_Y := 640.0         # dudukan bangku (pinggul penumpang)
const RAIL_Y := 872.0
const PLATFORM_Y := 990.0     # garis kaki penumpang di peron
const LOCO_W := 570.0
const CAR_W := 1440.0         # gerbong penumpang / makan / restorasi
const CARGO_W := 1040.0       # gerbong kargo lebih pendek
const GAP := 30.0
const DOOR := 60.0            # ruang pintu di ujung gerbong (tanpa kursi)
const WALK := 140.0           # kecepatan jalan (px/detik nyata)

# ---------------------------------------------------------------- waktu
const LEG_MIN := 180.0        # menit game perjalanan antarstasiun (±3 menit nyata di kecepatan 1x)
const STOP_MIN := 32.0        # menit game berhenti di stasiun
const MIN_PER_SEC := 1.0      # 1 detik nyata = 1 menit game (kecepatan x1)

const ROUTES := [
	{"name": "Sunshine Route", "from": 6, "to": 17, "stations": ["Stasiun Bunga", "Lembah Teh", "Pantai Cerah", "Kota Lama", "Danau Biru", "Bukit Kopi"]},
	{"name": "Moonlight Route", "from": 17, "to": 30, "stations": ["Kota Lama", "Stasiun Lentera", "Pelabuhan Senja", "Desa Kunang", "Stasiun Bunga"]},
]

# ---------------------------------------------------------------- tipe layanan penumpang (tangga upgrade)
## seats: jumlah kursi, fare: tarif per ruas, comfort: bonus mood, mess: peluang buang sampah
const TIERS := {
	"eko": {"name": "Ekonomi", "seats": 12, "fare": 8000, "comfort": 0, "mess": 1.0, "up": 0, "lv": 1, "col": "c98f5e", "seat": "9b8573"},
	"ekoprem": {"name": "Ekonomi Premium", "seats": 12, "fare": 12000, "comfort": 5, "mess": 0.85, "up": 150000, "lv": 4, "col": "c98f5e", "seat": "7f8f7a"},
	"bisnis": {"name": "Bisnis", "seats": 10, "fare": 22000, "comfort": 10, "mess": 0.7, "up": 450000, "lv": 6, "col": "b9835a", "seat": "c96a5a"},
	"eksekutif": {"name": "Eksekutif", "seats": 8, "fare": 38000, "comfort": 16, "mess": 0.55, "up": 1100000, "lv": 8, "col": "a87550", "seat": "8a5a9e"},
	"luxury": {"name": "Luxury", "seats": 6, "fare": 80000, "comfort": 25, "mess": 0.4, "up": 2800000, "lv": 10, "col": "8f5d3f", "seat": "c9a14a"},
}
const TIER_ORDER := ["eko", "ekoprem", "bisnis", "eksekutif", "luxury"]

## Layanan khusus = gerbong penumpang dengan tata letak sendiri (tidak ikut tangga upgrade).
const SPECIAL := {
	"sleeper": {"name": "Sleeper", "seats": 6, "fare": 60000, "comfort": 22, "mess": 0.5, "col": "7b6aa8", "seat": "f0e2c0"},
	"panoramic": {"name": "Panoramic", "seats": 8, "fare": 50000, "comfort": 20, "mess": 0.5, "col": "6aa3c8", "seat": "f2a65a"},
	"wisata": {"name": "Wisata", "seats": 10, "fare": 42000, "comfort": 18, "mess": 0.6, "col": "86b56a", "seat": "e98a6a"},
}

# ---------------------------------------------------------------- jenis gerbong
## kind: seat | special | makan | restorasi | cargo
## income: pendapatan tiap tiba di stasiun (gerbong kargo). style: cara menggambar muatan.
const WAGONS := {
	"penumpang": {"name": "Gerbong Penumpang", "kind": "seat", "lv": 1, "cost": 250000, "desc": "Kursi penumpang. Upgrade dari Ekonomi sampai Luxury."},
	"sleeper": {"name": "Sleeper", "kind": "special", "lv": 10, "cost": 1500000, "desc": "Ranjang susun untuk perjalanan malam. Penumpang suka selimut & bantal."},
	"panoramic": {"name": "Panoramic", "kind": "special", "lv": 12, "cost": 1800000, "dia": 20, "desc": "Atap kaca, pemandangan penuh. Penumpang lebih cepat senang."},
	"wisata": {"name": "Wisata", "kind": "special", "lv": 11, "cost": 1200000, "desc": "Gerbong rombongan wisata, sering minta foto & kopi."},
	"makan": {"name": "Gerbong Makan (Dining Car)", "kind": "makan", "lv": 10, "cost": 600000, "desc": "Gerbong bermeja makan dengan bar kopi sendiri."},
	"restorasi": {"name": "Gerbong Restorasi", "kind": "restorasi", "lv": 3, "cost": 900000, "desc": "Dapur kereta: tempat chef & barista bekerja dan troli diisi. Selalu di tengah rangkaian."},
	"bagasi": {"name": "Gerbong Bagasi", "kind": "cargo", "lv": 5, "cost": 300000, "income": 6000, "per_lug": 5000, "style": "bagasi", "col": "c9a074", "desc": "Titipan koper: +Rp 5.000 per penumpang berkoper."},
	"barang": {"name": "Gerbong Barang", "kind": "cargo", "lv": 10, "cost": 350000, "income": 14000, "style": "box", "col": "b87d52", "desc": "Muatan kardus campuran."},
	"tangki": {"name": "Gerbong Tangki", "kind": "cargo", "lv": 12, "cost": 520000, "income": 24000, "style": "tank", "col": "8fa7b8", "desc": "Mengangkut minyak & air."},
	"datar": {"name": "Gerbong Datar (Flat Wagon)", "kind": "cargo", "lv": 10, "cost": 420000, "income": 18000, "style": "flat", "col": "9c7a5a", "desc": "Muatan besar tanpa dinding."},
	"tertutup": {"name": "Gerbong Tertutup (Box Wagon)", "kind": "cargo", "lv": 11, "cost": 450000, "income": 19000, "style": "boxwagon", "col": "a5603f", "desc": "Barang kering & paket."},
	"terbuka": {"name": "Gerbong Terbuka (Open Wagon)", "kind": "cargo", "lv": 11, "cost": 470000, "income": 20000, "style": "open", "col": "7d8a5a", "desc": "Muatan curah tanpa atap."},
	"pendingin": {"name": "Gerbong Pendingin (Refrigerator)", "kind": "cargo", "lv": 13, "cost": 700000, "income": 30000, "style": "reefer", "col": "dfeef5", "desc": "Sayur, buah & es krim. Bahan makanan lebih murah (+10% untung makanan)."},
	"petikemas": {"name": "Gerbong Peti Kemas (Container)", "kind": "cargo", "lv": 13, "cost": 850000, "income": 36000, "style": "container", "col": "e07a4a", "desc": "Peti kemas antarpelabuhan."},
	"kendaraan": {"name": "Gerbong Pengangkut Kendaraan", "kind": "cargo", "lv": 14, "cost": 950000, "income": 40000, "style": "car", "col": "8a9aa8", "desc": "Mobil & motor penumpang ikut naik kereta."},
	"pos": {"name": "Gerbong Pos", "kind": "cargo", "lv": 11, "cost": 380000, "income": 16000, "style": "mail", "col": "e3b04a", "desc": "Surat & paket pos. Kadang ada surat terima kasih (+XP)."},
	"pembangkit": {"name": "Gerbong Pembangkit (Power Car)", "kind": "cargo", "lv": 9, "cost": 800000, "income": 0, "style": "power", "col": "7a8f9a", "desc": "Listrik ekstra: +2 slot gerbong & lampu malam lebih nyaman.", "max": 1},
	"inspeksi": {"name": "Gerbong Inspeksi", "kind": "cargo", "lv": 12, "cost": 900000, "income": 8000, "style": "inspect", "col": "f0c24a", "desc": "Sabotase & kerusakan jauh lebih jarang.", "max": 1},
	"perawatan": {"name": "Gerbong Perawatan Rel", "kind": "cargo", "lv": 13, "cost": 1000000, "income": 8000, "style": "track", "col": "e8963c", "desc": "Rel mulus: perjalanan 15% lebih cepat.", "max": 1},
	"derek": {"name": "Gerbong Derek (Crane)", "kind": "cargo", "lv": 14, "cost": 1300000, "income": 12000, "style": "crane", "col": "f2c14e", "desc": "Kerusakan diperbaiki 2x lebih cepat.", "max": 1},
	"penolong": {"name": "Gerbong Penolong", "kind": "cargo", "lv": 12, "cost": 950000, "income": 6000, "style": "rescue", "col": "f2f2ee", "desc": "Penumpang sakit cepat pulih, mood tidak turun drastis.", "max": 1},
	"ternak": {"name": "Gerbong Ternak", "kind": "cargo", "lv": 12, "cost": 600000, "income": 26000, "style": "livestock", "col": "b59a6a", "desc": "Sapi & kambing ke pasar. Agak bau (sampah +)."},
	"kayu": {"name": "Gerbong Pengangkut Kayu", "kind": "cargo", "lv": 12, "cost": 560000, "income": 23000, "style": "wood", "col": "8a5a3a", "desc": "Gelondongan kayu dari hutan."},
	"batubara": {"name": "Gerbong Pengangkut Batu Bara", "kind": "cargo", "lv": 14, "cost": 780000, "income": 33000, "style": "coal", "col": "5b5b60", "desc": "Batu bara untuk pembangkit kota."},
	"semen": {"name": "Gerbong Pengangkut Semen", "kind": "cargo", "lv": 14, "cost": 820000, "income": 34000, "style": "cement", "col": "b8b8b0", "desc": "Semen untuk proyek jembatan."},
	"mineral": {"name": "Gerbong Pengangkut Mineral", "kind": "cargo", "lv": 15, "cost": 1100000, "income": 45000, "style": "mineral", "col": "9a7ab0", "desc": "Bijih mineral berkilau."},
	"kimia": {"name": "Gerbong Pengangkut Bahan Kimia", "kind": "cargo", "lv": 16, "cost": 1400000, "income": 55000, "style": "chem", "col": "9fd08a", "desc": "Bahan kimia: untung besar, tapi pelaku sabotase suka mengincar."},
	"militer": {"name": "Gerbong Khusus Militer", "kind": "cargo", "lv": 18, "cost": 2500000, "dia": 30, "income": 90000, "style": "military", "col": "6f7f4f", "desc": "Muatan rahasia negara. Ikut menambah keamanan kereta.", "max": 1},
}
## Urutan tampil di menu Gerbong (sesuai daftar desain).
const WAGON_ORDER := ["penumpang", "makan", "restorasi", "bagasi", "barang", "tangki", "datar", "tertutup", "terbuka",
	"pendingin", "petikemas", "kendaraan", "pos", "pembangkit", "inspeksi", "perawatan", "derek", "penolong",
	"ternak", "kayu", "batubara", "semen", "mineral", "kimia", "militer"]
## Daftar "Tipe Layanan Penumpang" (9 butir). t = tier awal gerbong penumpang, w = jenis gerbong.
const SERVICE_MENU := [
	{"name": "Ekonomi", "w": "penumpang", "t": "eko"},
	{"name": "Ekonomi Premium", "w": "penumpang", "t": "ekoprem"},
	{"name": "Bisnis", "w": "penumpang", "t": "bisnis"},
	{"name": "Eksekutif", "w": "penumpang", "t": "eksekutif"},
	{"name": "Luxury", "w": "penumpang", "t": "luxury"},
	{"name": "Sleeper", "w": "sleeper"},
	{"name": "Panoramic", "w": "panoramic"},
	{"name": "Wisata", "w": "wisata"},
	{"name": "Kereta Makan (Dining Service)", "w": "makan"},
]

const START_WAGONS := [{"type": "penumpang", "tier": "eko"}]
const START_MAX_WAGONS := 1
const MAX_WAGONS_CAP := 12
const START_MONEY := 200000
const START_DIA := 25

# ---------------------------------------------------------------- pesanan penumpang
## roles: kru yang bisa melayani. need: syarat gerbong. dur: detik nyata pengerjaan.
const ITEMS := {
	# minuman (barista bisa menyeduh kopi, teh & es)
	"teh": {"name": "Teh Manis Hangat", "price": 10000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.6, "kind": "minum"},
	"kopi": {"name": "Kopi Susu Panas", "price": 15000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.8, "kind": "minum"},
	"air": {"name": "Air Mineral", "price": 5000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.0, "kind": "minum"},
	"tehkotak": {"name": "Teh Kemasan", "price": 8000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.0, "kind": "minum"},
	"es": {"name": "Es Jeruk / Kopi Dingin", "price": 15000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.6, "kind": "minum"},
	# camilan
	"roti": {"name": "Roti / Pastry", "price": 12000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.2, "kind": "camilan"},
	"snack": {"name": "Popcorn / Snack Box", "price": 14000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.2, "kind": "camilan"},
	"gorengan": {"name": "Gorengan Box", "price": 10000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.2, "kind": "camilan"},
	"miecup": {"name": "Mie Instan Cup", "price": 14000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.5, "kind": "camilan"},
	"kue": {"name": "Kue Tradisional", "price": 13000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 1.2, "kind": "camilan"},
	# makanan berat (koki memasak di dapur Gerbong Makan / Restorasi)
	"nasi": {"name": "Nasi Goreng Parahyangan", "price": 32000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 2.2, "need": "food", "kind": "makan"},
	"geprek": {"name": "Nasi Ayam Geprek", "price": 30000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 2.2, "need": "food", "kind": "makan"},
	"sup": {"name": "Mie Godog Jawa", "price": 26000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 2.2, "need": "food", "kind": "makan"},
	"rendang": {"name": "Nasi Rendang Padang", "price": 38000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 2.2, "need": "food", "kind": "makan"},
	"cuanki": {"name": "Cuanki / Bakso Instan", "price": 22000, "roles": ["pramugari", "pramugara", "restorasi"], "dur": 2.0, "need": "food", "kind": "makan"},
	# layanan lain
	"selimut": {"name": "Selimut", "price": 8000, "roles": ["pramugari", "pramugara"], "dur": 1.5, "need": "comfy"},
	"bantal": {"name": "Bantal", "price": 6000, "roles": ["pramugari", "pramugara"], "dur": 1.2, "need": "comfy"},
	"koper": {"name": "Bantu bagasi", "price": 10000, "roles": ["bagasi", "pramugari", "pramugara"], "dur": 2.0, "need": "luggage"},
	"obat": {"name": "Obat / P3K", "price": 20000, "roles": ["medis"], "dur": 3.5, "need": "sick"},
	"tiket": {"name": "Tanya tiket", "price": 3000, "roles": ["kondektur", "tiket"], "dur": 1.5},
}
## Menu troli: diambil di Gerbong Restorasi sesuai isi troli yang kamu atur, lalu diantar ke penumpang.
const CART_ITEMS := ["teh", "kopi", "air", "tehkotak", "es", "roti", "snack", "gorengan", "miecup", "kue", "nasi", "geprek", "sup", "rendang", "cuanki"]
const MEALS := ["nasi", "geprek", "sup", "rendang", "cuanki"]
const TROLLEY_CAP := 9          # 3 rak x 3 tempat
const DEFAULT_LOADOUT := {"kopi": 2, "teh": 2, "air": 1, "roti": 1, "snack": 1, "nasi": 1, "sup": 1}
## Bawaan penumpang (assets/bags): tinggi di dunia game
const SUITCASES := ["koper_besar", "koper_sedang", "koper_kabin", "koper_kain"]
const SMALL_BAGS := ["ransel_besar", "ransel_harian", "duffel", "tote", "kardus", "belanja", "kanvas"]
const BAG_H := {"koper_besar": 92.0, "koper_sedang": 82.0, "koper_kabin": 70.0, "koper_kain": 78.0, "ransel_besar": 50.0, "ransel_harian": 44.0, "duffel": 40.0, "tote": 44.0, "kardus": 40.0, "belanja": 42.0, "kanvas": 36.0, "ransel_anak": 38.0, "selempang": 30.0, "pinggang": 20.0}
## Job desk pramugari/pramugara (ditampilkan di layar pilih peran)
const HOST_TASKS := ["Menyapa penumpang yang naik", "Mendorong troli (isi di Gerbong Restorasi)", "Melayani pesanan makanan & minuman", "Membantu menaikkan koper ke rak", "Menunjukkan kursi penumpang yang bingung", "Darurat: memanggil Petugas Medis / Keamanan"]
const HOSTS := ["pramugari", "pramugara"]
## Obrolan: [kalimat pembuka, balasan]
const CHAT_PLAYER := [
	["Perjalanannya nyaman, Kak?", "Nyaman sekali, terima kasih!"], ["Mau ke mana, Pak/Bu?", "Pulang kampung, kangen keluarga."],
	["Pemandangannya bagus ya!", "Iya, sawahnya hijau sekali."], ["Ada yang bisa saya bantu?", "Sudah cukup, makasih ya Mbak."],
	["Hati-hati barangnya ya.", "Siap, terima kasih sudah mengingatkan."], ["Sudah coba kopi kami?", "Nanti saya pesan, wanginya enak!"],
	["Selamat menikmati perjalanan!", "Terima kasih, pelayanannya ramah."], ["Kursinya pas?", "Pas, empuk lagi."]]
const CHAT_PASS := [
	["Turun di mana, Mas?", "Dua stasiun lagi."], ["Wah, keretanya bersih ya.", "Iya, petugasnya rajin."],
	["Lihat, ada kerbau di sawah!", "Lucu banget!"], ["Sudah pesan makan?", "Belum, nanti nunggu troli lewat."],
	["Anaknya umur berapa, Bu?", "Lima tahun, lagi senang naik kereta."], ["Dingin ya AC-nya.", "Untung ada selimut."],
	["Dari mana, Pak?", "Dari kota, mau ke rumah nenek."], ["Nasi gorengnya enak lho.", "Wah, jadi lapar."]]
const CHAT_CREW := [
	["Gerbong 2 aman?", "Aman, Mbak."], ["Kopi sudah siap!", "Siap, saya antar."], ["Capek juga ya hari ini.", "Semangat, sebentar lagi stasiun!"],
	["Troli sudah diisi?", "Sudah, penuh."], ["Penumpangnya ramai.", "Iya, rezeki kita."]]
const SERVERS := ["pramugari", "pramugara", "restorasi"]
const REQ_PATIENCE := 90.0     # menit game sebelum penumpang kesal (±1,5 menit nyata di 1x)
const TRASH_CHANCE := 0.010    # peluang per menit per penumpang
const CLEAN_DUR := 1.6

# ---------------------------------------------------------------- kru
## cat: jenis tugas. post: tempat jaga (loco | makan | restorasi | any). auto: sudah ada sejak awal.
const CREW := {
	"masinis": {"name": "Masinis", "cat": ["drive"], "lv": 1, "cost": 0, "pay": 0, "max": 1, "auto": true, "desc": "Selalu di kabin lokomotif mengemudikan kereta. Latih masinis agar perjalanan lebih cepat.", "uni": "2f4a7a", "hat": "cap", "hatc": "2f4a7a"},
	"kondektur": {"name": "Kondektur", "cat": ["ticket", "kacau_tiket"], "lv": 7, "cost": 120000, "pay": 18000, "max": 2, "desc": "Memeriksa tiket keliling gerbong, menagih penumpang gelap & menangkap Kru Gadungan.", "uni": "34406a", "hat": "peak", "hatc": "c0392b"},
	"pramugara": {"name": "Pramugara Kereta", "cat": ["serve", "luggage"], "lv": 6, "cost": 90000, "pay": 14000, "max": 4, "desc": "Seperti pramugari, plus membantu bagasi. Tiap 5 gerbong hanya 1 pramugara.", "uni": "c0533f", "hat": "none"},
	"pramugari": {"name": "Pramugari Kereta", "cat": ["serve"], "lv": 1, "cost": 90000, "pay": 14000, "max": 4, "desc": "Menyapa penumpang, mendorong troli & melayani pesanan, membantu koper, menunjukkan kursi, dan memanggil kru lain saat darurat. Tiap 5 gerbong hanya 1 pramugari.", "uni": "d0574a", "hat": "pill", "hatc": "d0574a", "fem": true},
	"restorasi": {"name": "Petugas Restorasi", "cat": ["serve", "food"], "lv": 10, "cost": 140000, "pay": 20000, "max": 3, "post": "restorasi", "desc": "Mengantar makanan & minuman dari Gerbong Restorasi.", "uni": "f0e6d2", "hat": "none", "apron": "6a8f4e"},
	"koki": {"name": "Chef", "cat": ["food"], "lv": 3, "cost": 180000, "pay": 26000, "max": 2, "post": "restorasi", "desc": "Hanya bekerja di dapur Gerbong Restorasi: memasak nasi goreng, ayam geprek, mie godog, rendang & cuanki, lalu diantar pelayan. Masakan chef +25%.", "uni": "ffffff", "hat": "chef"},
	"barista": {"name": "Barista Kereta", "cat": ["coffee"], "lv": 4, "cost": 110000, "pay": 16000, "max": 2, "post": "restorasi", "desc": "Hanya bekerja di meja kopi Gerbong Restorasi: menyeduh kopi, teh & es lebih cepat, lalu diantar pelayan. Harga +30%.", "uni": "6b4a35", "hat": "beanie", "hatc": "2d2d2d", "apron": "3a2a1e"},
	"kebersihan": {"name": "Petugas Kebersihan", "cat": ["clean"], "lv": 2, "cost": 70000, "pay": 11000, "max": 4, "desc": "Menyapu sampah & muntahan di semua gerbong.", "uni": "5fa36a", "hat": "cap", "hatc": "3f7a4a"},
	"keamanan": {"name": "Petugas Keamanan", "cat": ["kacau"], "lv": 5, "cost": 160000, "pay": 22000, "max": 4, "desc": "Menangani pencopet, perusuh, pemabuk & pengacau lain.", "uni": "2b2b33", "hat": "beret", "hatc": "1d1d22"},
	"teknisi": {"name": "Teknisi Kereta", "cat": ["repair"], "lv": 9, "cost": 150000, "pay": 20000, "max": 2, "desc": "Memperbaiki kursi rusak, coretan & bekas sabotase.", "uni": "e0892f", "hat": "helmet", "hatc": "f2c14e"},
	"bagasi": {"name": "Petugas Bagasi", "cat": ["luggage", "kacau_bagasi"], "lv": 10, "cost": 110000, "pay": 15000, "max": 2, "desc": "Mengurus koper, menangkap pencuri bagasi & penyelundup.", "uni": "7a5a3a", "hat": "cap", "hatc": "4a3426"},
	"medis": {"name": "Petugas Medis", "cat": ["medic"], "lv": 8, "cost": 200000, "pay": 28000, "max": 2, "desc": "Merawat penumpang sakit & pemabuk yang tumbang.", "uni": "f4f4f4", "hat": "nurse", "hatc": "ffffff", "cross": true},
	"tiket": {"name": "Petugas Tiket", "cat": ["board", "ticket", "kacau_tiket"], "lv": 10, "cost": 100000, "pay": 15000, "max": 1, "desc": "Menaikkan penumpang di peron secara otomatis & cek tiket palsu.", "uni": "3f6f9a", "hat": "peak", "hatc": "3f6f9a"},
}
const CREW_ORDER := ["masinis", "pramugari", "kebersihan", "koki", "barista", "keamanan", "pramugara", "kondektur", "medis", "teknisi", "restorasi", "bagasi", "tiket"]

# ---------------------------------------------------------------- pengacau
## by: kategori kru yang bisa menangani (pemain selalu bisa, durasinya hard).
## hard: detik nyata untuk pemain. fx: efek tiap beberapa menit kalau dibiarkan.
const KACAU := {
	"pencopet": {"name": "Pencopet", "lv": 5, "by": ["kacau"], "hard": 4.0, "fx": "steal", "fine": 25000, "desc": "Mengambil dompet penumpang. Uang & rating turun."},
	"gelap": {"name": "Penumpang Gelap", "lv": 2, "by": ["kacau_tiket", "kacau"], "hard": 2.5, "fx": "freeride", "fine": 20000, "desc": "Naik tanpa tiket dan menempati kursi."},
	"pengamen": {"name": "Pengamen", "lv": 1, "by": ["kacau"], "hard": 1.8, "fx": "noise", "fine": 5000, "desc": "Bernyanyi keras, mood penumpang sekitar turun."},
	"asongan": {"name": "Pedagang Asongan Ilegal", "lv": 1, "by": ["kacau"], "hard": 2.0, "fx": "noise_trash", "fine": 8000, "desc": "Berjualan tanpa izin, sampah bungkus berserakan."},
	"pengemis": {"name": "Pengemis", "lv": 1, "by": ["kacau"], "hard": 1.5, "fx": "noise", "fine": 0, "desc": "Meminta-minta dari kursi ke kursi. Arahkan dengan sopan."},
	"perusuh": {"name": "Perusuh", "lv": 6, "by": ["kacau"], "hard": 5.0, "fx": "damage", "fine": 40000, "desc": "Membuat onar & merusak kursi."},
	"pemabuk": {"name": "Pemabuk", "lv": 4, "by": ["kacau", "medic"], "hard": 3.5, "fx": "vomit", "fine": 15000, "desc": "Sempoyongan, muntah di lorong."},
	"ribut": {"name": "Pembuat Keributan", "lv": 2, "by": ["kacau"], "hard": 2.5, "fx": "noise", "fine": 10000, "desc": "Bertelepon keras & berdebat dengan penumpang."},
	"vandalis": {"name": "Vandalis", "lv": 9, "by": ["kacau"], "hard": 3.0, "fx": "damage", "fine": 30000, "fix": "teknisi", "desc": "Mencoret dinding gerbong. Tangkap pelakunya, lalu bersihkan coretannya."},
	"maling_koper": {"name": "Pencuri Bagasi", "lv": 5, "by": ["kacau_bagasi", "kacau"], "hard": 3.5, "fx": "steal_lug", "fine": 35000, "desc": "Mengincar koper di rak & gerbong bagasi."},
	"selundup": {"name": "Penyelundup Barang", "lv": 7, "by": ["kacau_bagasi", "kacau"], "hard": 3.5, "fx": "none", "fine": 60000, "desc": "Menyembunyikan barang selundupan. Tangkap untuk hadiah besar."},
	"tiket_palsu": {"name": "Pemalsu Tiket", "lv": 4, "by": ["kacau_tiket"], "hard": 3.0, "fx": "fake", "fine": 30000, "desc": "Menjual tiket palsu ke penumpang lain."},
	"petugas_palsu": {"name": "Kru Gadungan", "lv": 7, "by": ["kacau", "kacau_tiket"], "hard": 4.0, "fx": "steal", "fine": 45000, "desc": "Menyamar jadi kru dan menagih 'biaya tambahan'."},
	"terlarang": {"name": "Pembawa Barang Terlarang", "lv": 9, "by": ["kacau", "kacau_bagasi"], "hard": 4.0, "fx": "none", "fine": 70000, "desc": "Membawa barang berbahaya. Semua penumpang cemas."},
	"sabotase": {"name": "Pelaku Sabotase", "lv": 9, "by": ["kacau"], "hard": 6.0, "fx": "sabotage", "fine": 100000, "fix": "teknisi", "desc": "Merusak sambungan gerbong sampai kereta melambat. Tangkap pelakunya, lalu perbaiki kerusakannya."},
}
## pengacau aktif sekarang: 4 jenis berilustrasi (assets/chars/kacau_<id>)
const KACAU_ORDER := ["pencopet", "petugas_palsu", "vandalis", "sabotase"]

# ---------------------------------------------------------------- penampilan karakter (gaya chibi)
const SKINS := ["f6d7bd", "efc6a4", "e2ad86", "c98d64", "a8704c", "f3dcc8"]
const HAIRS := ["3b2a20", "5a3a26", "1f1a18", "8a5a34", "c08a4a", "6b6b6b", "2b2b3a"]
const SHIRTS := ["f2a65a", "8cc084", "7fb6d9", "f3a9a0", "e9d28a", "b59ad6", "e07a5f", "9bc4b8", "f0f0e6", "6a8fbf"]
const PANTS := ["4f5d75", "6b4f3a", "3d4a5c", "7a6a58", "2f3640", "8a6f9e"]
const BAGS := ["c0533f", "4a7fa8", "6a8f4e", "e3b04a", "8a5a9e", "3a3a3a"]
const NAMES_M := ["Budi", "Rizky", "Dimas", "Agus", "Fajar", "Bayu", "Yoga", "Andi", "Ilham", "Joko", "Reza", "Tono", "Kevin", "Hendra", "Arif"]
const NAMES_F := ["Sari", "Dewi", "Putri", "Ayu", "Rina", "Nadia", "Maya", "Lestari", "Indah", "Citra", "Wulan", "Tari", "Nisa", "Fitri", "Siti"]

# ---------------------------------------------------------------- perjalanan level 1-9
## Tiap level = 1 masalah baru + 1 kru yang mengatasinya. ev/n: misi (kejadian yang dihitung & jumlahnya).
## start: kru langsung bergabung di awal level (dapur butuh tenaganya); selain itu bergabung setelah misi selesai,
## sebelumnya kamu yang mengerjakan tugasnya. gift: gerbong hadiah. news: hal baru di level ini.
const LEVELS := {
	1: {"title": "Hari Pertama", "crew": "pramugari", "start": true, "hud": "Antar ke kursi", "ev": "guide", "n": 10, "icon": "guide",
		"task": "Antar penumpang ke kursinya",
		"news": ["Sapa penumpang yang naik", "Tunjukkan kursi ke yang bingung (ikon ?)", "Bantu angkat koper ke rak"]},
	2: {"title": "Kereta Bersih", "crew": "kebersihan", "hud": "Bersihkan sampah", "ev": "clean", "n": 10, "icon": "broom", "gift": {"type": "penumpang", "tier": "eko"},
		"task": "Bersihkan sampah",
		"news": ["Gerbong Ekonomi ke-2 terpasang", "Penumpang mulai buang sampah", "Tanaman perlu disiram"]},
	3: {"title": "Dapur Dibuka", "crew": "koki", "start": true, "hud": "Antar makanan", "ev": "meal", "n": 8, "icon": "nasi", "gift": {"type": "restorasi"},
		"task": "Antar makanan",
		"news": ["Gerbong Restorasi terpasang", "Penumpang mulai pesan makanan", "Isi troli di dapur, lalu antar"]},
	4: {"title": "Waktunya Ngopi", "crew": "barista", "start": true, "hud": "Combo x3", "ev": "combo3", "n": 1, "icon": "kopi",
		"task": "Capai Combo x3",
		"news": ["Minuman & camilan masuk menu", "Antar beruntun tanpa jeda = Combo & tip", "Bisa upgrade ke Ekonomi Premium"]},
	5: {"title": "Awas Copet!", "crew": "keamanan", "hud": "Tangkap pencopet", "ev": "catch", "n": 2, "icon": "alert",
		"task": "Tangkap pencopet",
		"news": ["Pencopet mulai beraksi", "Tangkap sendiri: dekati lalu tekan tombol hijau", "Gerbong Bagasi bisa dibeli"]},
	6: {"title": "Bagi Tugas", "crew": "pramugara", "hud": "Dapat 2 bintang", "ev": "star2", "n": 1, "icon": "star",
		"task": "Dapat 2 bintang dalam satu perjalanan",
		"news": ["Gerbong Bisnis terbuka", "Bintang didapat dari target pendapatan", "Kereta makin panjang, segera ada bantuan"]},
	7: {"title": "Periksa Tiket", "crew": "kondektur", "hud": "Periksa tiket", "ev": "ticket", "n": 15, "icon": "tiket",
		"task": "Periksa tiket penumpang",
		"news": ["Ada penumpang gelap tanpa tiket", "Kru Gadungan menagih uang palsu", "Periksa tiket selama kereta berjalan"]},
	8: {"title": "Kotak P3K", "crew": "medis", "hud": "Rawat yang sakit", "ev": "heal", "n": 3, "icon": "obat",
		"task": "Rawat penumpang sakit",
		"news": ["Penumpang bisa sakit di perjalanan", "Bisnis bisa naik jadi Eksekutif"]},
	9: {"title": "Tangan Terampil", "crew": "teknisi", "hud": "Perbaiki kerusakan", "ev": "repair", "n": 3, "icon": "wrench",
		"task": "Perbaiki kerusakan",
		"news": ["Vandalis & Pelaku Sabotase muncul", "Lampu gerbong bisa padam", "Gerbong Pembangkit bisa dibeli"]},
}
## Urutan rangkaian dari depan: Bagasi, Ekonomi, Restorasi (tengah), Bisnis, Eksekutif, kelas atas, barang, Pembangkit
const TRAIN_ORDER := {"bagasi": 0, "eko": 1, "ekoprem": 1, "restorasi": 2, "makan": 2, "bisnis": 3, "wisata": 3, "eksekutif": 4, "luxury": 5, "sleeper": 5, "panoramic": 5, "pembangkit": 9}
const LV_TRASH := 2
const LV_FOOD := 3
const LV_DRINK := 4
const LV_TICKET := 7
const LV_SICK := 8
const LV_BREAK := 9
const LOADOUT_LV3 := {"nasi": 2, "geprek": 2, "sup": 2, "rendang": 2, "cuanki": 1}


static func train_rank(w: Dictionary) -> int:
	return int(TRAIN_ORDER.get(w.get("tier", "eko") if w.type == "penumpang" else w.type, 7))


const LV_MAX_WAGON := {2: 1, 3: 1, 4: 1, 5: 1, 6: 1, 7: 1, 8: 1, 10: 1, 12: 1, 15: 1}   # +slot gerbong di level ini


static func xp_need(lv: int) -> int:
	return int(round(110.0 * pow(float(lv), 1.3)))


static func rp(v: float) -> String:
	## Rp 20.000
	var n := int(round(absf(v)))
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + "Rp " + s + out


static func short(v: float) -> String:
	## 1,2jt / 350rb
	var a := absf(v)
	var sg := "-" if v < 0 else ""
	if a >= 1e9:
		return sg + ("%.1f" % (a / 1e9)).replace(".", ",") + "M"
	if a >= 1e6:
		return sg + ("%.1f" % (a / 1e6)).replace(".", ",") + "jt"
	if a >= 1e3:
		return sg + str(int(a / 1e3)) + "rb"
	return sg + str(int(a))


static func tier_info(w: Dictionary) -> Dictionary:
	if w.type == "penumpang":
		return TIERS[w.get("tier", "eko")]
	if SPECIAL.has(w.type):
		return SPECIAL[w.type]
	return {}


static func wagon_name(w: Dictionary) -> String:
	if w.type == "penumpang":
		return "Gerbong " + TIERS[w.get("tier", "eko")].name
	return WAGONS[w.type].name
