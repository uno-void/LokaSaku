# LokaSaku

Aplikasi pencatatan keuangan pribadi, target tabungan, dan utang-piutang untuk Android yang berjalan **100% offline** tanpa akun dan tanpa server eksternal.

Dikembangkan oleh **uno-void** menggunakan Flutter.

## Fitur Utama

- **Pencatatan Harian & Kantong Fleksibel**: Pisahkan saldo siap pakai ke beberapa kantong (Tunai, Bank, E-Wallet, atau kantong custom).
- **Target Tabungan**: Pisahkan dana tabungan dari saldo siap pakai tanpa membuat catatan jadi rancu.
- **Utang & Piutang**: Catat utang/piutang, cicilan sebagian atau lunas, dengan sinkronisasi kantong opsional.
- **Transaksi Rutin Otomatis & Manual**: Jadwalkan pemasukan/pengeluaran bulanan (tanggal 1-31) atau jalankan cepat dalam 1 ketukan.
- **Batas Pengeluaran Bulanan & Rekap Laporan**: Pantau pemakaian bulanan dan ekspor laporan ke **Excel (.xlsx)** atau **PDF (.pdf)** langsung di perangkat.
- **Scan Struk Offline**: Baca nominal struk belanja secara lokal di perangkat (tanpa internet).
- **4 Tema Fintech Terkurasi**: Sage Mint (default), Light Clean, Volt Lime (dark neon), dan Cute (pastel lembut) dengan tata letak modern yang konsisten, lega, dan mudah dipahami.

## Unduh APK

File APK siap pasang tersedia di halaman [Releases](https://github.com/uno-void/LokaSaku/releases).

## Pengembangan Lokal

```bash
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

Catatan: file keystore release (`android/key.properties` dan `*.jks`) tidak disertakan di repositori demi keamanan.
