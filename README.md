# Merantau: Jakarta

Game simulasi hidup anak rantau yang baru pindah ke Jakarta. Dibuat dengan **Godot 4.5** (3D, kamera isometrik), untuk Android.

## Download APK

Setiap kali ada push ke `main`, GitHub Actions otomatis membangun APK.
Download versi terbaru di halaman **Releases → Build terbaru**, atau langsung:

https://github.com/mvnz/merantau-jakarta/releases/download/latest/merantau-jakarta.apk

Buka link itu dari HP Android, lalu izinkan "Install dari sumber tidak dikenal".

## Cara main (versi 0.4)

- **Joystick** di kiri bawah untuk jalan (di komputer: tombol panah).
- Dekati bangunan atau orang sampai muncul **tombol aksi oranye** di kanan bawah (mis. "Masuk kos", "Ngobrol: Bu Tini", "Keluar kamar"), lalu ketuk.
- **Warteg:** dapat budget dan target energi acak, pilih nasi, lauk, sayur, minum dari etalase. Menu lengkap dan pas budget dapat bonus mental.
- **Toko Pak Haji** (gedung biru di ujung kiri gang): jual lampu, saklar, lem anti bocor, obat nyamuk, stop kontak, kipas, bantal, poster.
- **Masalah kamar:** tiap pagi kadang muncul masalah (lampu mati, saklar rusak, atap bocor, nyamuk, colokan rusak, kamar panas). Beli barangnya, dekati titik masalah di kamar, tekan Aksi. Kalau dibiarkan, tidur jadi kurang nyenyak.
- **Game HP** (di meja kamar): Tangkap Gorengan, Kartu Kembar, Ojol Ngebut. Main bikin mental naik.
- **Ojol:** ngobrol sama Bang Jali → ambil 1 orderan → bawa motor (kamera belakang ala game balap) ke tiang hijau. Kontrol: ◀ ▶ belok, GAS, REM (di komputer: tombol panah). Rating turun kalau lama atau nabrak.
- **Tombol HP biru** membuka HP: saldo, aplikasi (Ojol, KRL, Loker, Bank, Status, Peta), chat, dan profil.
- Di kamar kos, dekati **kasur** untuk tidur. Jam 23:00 hari otomatis selesai.

## Struktur proyek

```
scenes/Main.tscn          scene induk (kamera, pemain, UI, area aktif)
scripts/game_state.gd     data global: stat, jam, duit, flag (autoload)
scripts/main.gd           tap-to-move, pindah area, efek pilihan, siang-malam
scripts/player.gd         karakter pemain
scripts/joystick.gd       joystick virtual
scripts/ui.gd             HUD, HP, dialog, rekap harian
scripts/build.gd          fungsi bantu bikin bangunan/NPC dari bentuk dasar
scripts/areas/gang.gd     area gang depan kos
scripts/areas/kamar_kos.gd area kamar kos
scripts/areas/jalan_raya.gd mini-game ojol (kota, motor, lalu lintas)
scripts/touch_button.gd   tombol sentuh multi-touch (gas, rem, belok)
data/dialogs.json         semua dialog dan efek pilihan (edit di sini)
assets/characters/        taruh model Kenney di sini (lihat README di dalamnya)
```

## Menambah dialog

Edit `data/dialogs.json`. Efek yang didukung di `effects`:
`money`, `money_label`, `energy`, `mental`, `relasi`, `karier`, `time` (menit),
`flag`, `toast`, `end_day`. Pakai `next` untuk lanjut ke dialog lain.

## Menambah area

1. Buat script baru di `scripts/areas/` (contoh: salin `kamar_kos.gd`).
2. Daftarkan di `AREAS` pada `scripts/main.gd`.
3. Tambahkan pintu (`interact`) dan tangani id-nya di `interact()`.

## Menjalankan di komputer

Buka folder ini di Godot 4.5, lalu tekan F5. Klik mouse dianggap sebagai ketukan.

Aset 3D: [Kenney](https://kenney.nl) (CC0). Ikon: [Tabler Icons](https://tabler.io/icons) (MIT). Font: [Barlow](https://fonts.google.com/specimen/Barlow) (OFL).
