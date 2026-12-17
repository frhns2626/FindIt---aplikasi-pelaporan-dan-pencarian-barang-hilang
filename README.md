# FindIt – Lost and Found Campus Application

> Aplikasi pelaporan dan pencarian barang hilang/ditemukan di lingkungan kampus berbasis **Flutter** (Mobile, Web, Desktop), **Laravel REST API**, dan **Web Admin Dashboard (Blade)**.

Dokumentasi pendukung berada di folder `docs/` pada workspace lokal dan disimpan sebagai dokumen internal.

---

## Ringkasan Sistem & Role

**FindIt** membantu civitas akademika (mahasiswa, dosen, staf, dan petugas keamanan) melaporkan barang hilang maupun barang temuan secara terverifikasi tanpa kebocoran kontak pribadi sebelum verifikasi disetujui.

### Role & Hak Akses
- **`user`** (Mahasiswa, Dosen, Staf): Mencari barang, membuat laporan hilang/ditemukan, mengelola laporannya sendiri, mengajukan klaim kepemilikan, mengirim informasi temuan (*"Saya Menemukan Barang Ini"*), serta melihat riwayat.
- **`petugas`** (Satpam / Pengelola Barang Titipan): Mencatat barang temuan titipan (`is_entrusted`) serta memverifikasi klaim dan serah terima khusus pada laporan yang ditugaskan kepadanya.
- **`admin`**: Mengelola pengguna (menyetujui pendaftaran akun baru, menetapkan role, mengaktifkan/menonaktifkan, mereset password, menghapus akun), memoderasi & menugaskan petugas pada laporan, memeriksa detail & bukti privat, serta mengelola kategori & lokasi melalui Web Dashboard (`/admin`).

> **Catatan Alur Akun:**
> - "Pemilik barang" dan "penemu barang" bukan role permanen; hak aksi ditentukan oleh relasi akun terhadap laporan dan klaim.
> - Pendaftaran publik (`POST /api/register`) selalu menghasilkan `role = user` dengan status nonaktif (`is_active = false`) dan **wajib disetujui Admin** sebelum pengguna dapat login. Status akun dibedakan menjadi `pending`, `active`, `suspended`, dan `rejected`.
> - Penetapan role `petugas` / `admin` hanya dapat dilakukan oleh Admin melalui dashboard web atau perintah Artisan `findit:account`.

---

## Alur Utama Aplikasi

1. **Pelaporan Barang (Hilang / Ditemukan)**
   - Pengguna membuat laporan lengkap dengan kategori, lokasi, tanggal kejadian, deskripsi, dan hingga **5 foto** (mendukung kamera langsung di ponsel maupun webcam laptop via plugin `camera` & `camera_windows`, serta galeri).
   - Laporan tampil global di Beranda dan Pencarian bagi seluruh pengguna (kecuali laporan yang ditandai bermasalah oleh Admin).
2. **Alur Klaim Barang Ditemukan**
   - Pemilik barang mengajukan klaim dengan deskripsi bukti kepemilikan dan lampiran foto bukti opsional.
   - Pembuat laporan (atau petugas yang ditugaskan) menerima notifikasi, memeriksa bukti, lalu menyetujui atau menolak klaim. Sistem mencegah dua klaim pada barang yang sama disetujui bersamaan melalui transaksi database.
   - Setelah klaim disetujui, tombol **WhatsApp Serah Terima** hanya terbuka bagi pihak terkait.
3. **Alur "Saya Menemukan Barang Ini" (Barang Hilang)**
   - Penemu mengirim lokasi temuan, tanggal, keterangan ciri barang, dan foto bukti opsional.
   - Pembuat laporan mengonfirmasi kecocokan/menolak; nomor WhatsApp terbuka setelah dikonfirmasi cocok.
4. **Penutupan Laporan**
   - Persetujuan klaim/temuan mengubah status laporan menjadi `terverifikasi`. Laporan hanya diubah ke `ditutup` secara manual oleh pihak berwenang setelah barang benar-benar diserahterimakan.
   - Pengajuan sendiri tidak boleh diputuskan oleh pengajunya, termasuk petugas yang kemudian ditugaskan ke laporan tersebut. Admin harus memilih petugas yang tidak memiliki pengajuan menunggu atau disetujui pada laporan itu.
   - Penutupan memerlukan status `terverifikasi`, pengajuan sesuai jenis laporan yang sudah disetujui, dan laporan tanpa flag moderasi. Laporan yang masih menunggu serah terima tidak dapat dihapus oleh pemilik maupun admin.

---

## Fitur Utama

### Aplikasi Flutter (`mobile/`)
- **Pemulihan Password**: Tombol Lupa password mengirim tautan melalui email; SMTP perlu dikonfigurasi untuk pengiriman nyata.
- **Autentikasi & Pengaturan Server**: Login/Register (dengan status menunggu ACC Admin) serta pengaturan custom server URL untuk pengujian perangkat fisik.
- **Beranda**: Search bar, banner CTA *Laporkan Barang* (pilihan Hilang/Ditemukan), kategori cepat, feed terbaru Hilang & Ditemukan, banner error koneksi + *Coba Lagi*, serta badge notifikasi dinamis.
- **Pencarian & Filter**: Pencarian teks, filter tipe (`Semua`, `Hilang`, `Ditemukan`), kategori, lokasi, status (`Aktif`, `Terverifikasi`, `Ditutup`), serta pagination (*infinite scroll* & *Muat Lebih Banyak*).
- **Buat Laporan**: Toggle tipe laporan, opsi *Barang Titipan Petugas* (khusus role `petugas`), dan upload hingga **5 foto** via kamera in-app (`CameraCaptureScreen`) atau galeri.
- **Detail Barang**: Galeri foto, edit & hapus laporan (sesuai hak akses), pengajuan klaim/temuan, verifikasi bukti dengan zoom gambar terproteksi, tombol WhatsApp serah terima, dan penutupan laporan pasca serah terima.
- **Riwayat & Notifikasi**: Tab *Laporan Saya*, *Klaim Saya*, *Temuan Saya*; pusat notifikasi dengan status baca per item dan *Tandai semua dibaca*.
- **Profil**: Statistik aktivitas (`Laporan`, `Klaim`, `Temuan`), **Edit Profil & Nomor WhatsApp** (termasuk avatar), serta **Ubah Password**.

### Backend API & Web Admin Dashboard (`backend/`)
- **REST API (`/api/*`)**: Autentikasi Sanctum, rate limiting pada login/register/klaim, validasi Form Request, otorisasi Policy, `ClaimWorkflowService` dengan transaksi database, dan API Resource yang menyaring data sensitif.
- **Penyimpanan Media Terpisah**: Foto feed barang disimpan di disk `public` (`storage/app/public/items`), sedangkan foto bukti klaim & temuan disimpan **privat** di disk `local` (`storage/app/private/claims` dan `found_reports`) dan disajikan melalui endpoint terotorisasi.
- **Web Admin Dashboard (`/admin`)**: Autentikasi sesi + middleware `role:admin` + proteksi CSRF untuk ringkasan statistik, persetujuan pendaftar baru, manajemen laporan & pemeriksaan bukti privat, kategori & lokasi, serta manajemen pengguna, reset password, dan riwayat audit keputusan/perubahan akses.

---

## Tech Stack

- **Client**: Flutter (Dart `^3.13.3`), `http`, `shared_preferences`, `intl`, `image_picker`, `camera`, `camera_windows`, `url_launcher`
- **Backend & Web Admin**: Laravel 13 (`laravel/framework ^13.17`, PHP `^8.3`), Laravel Sanctum (`^4.5`), Blade Templates
- **Database**: MySQL / SQLite

---

## Panduan Menjalankan Sistem

### 1. Backend Laravel & Web Admin (`backend/`)

```bash
cd backend

# Install dependency PHP
composer install

# Salin konfigurasi environment dan generate app key
cp .env.example .env
php artisan key:generate
```

Sesuaikan koneksi database (`DB_CONNECTION`, `DB_HOST`, `DB_DATABASE`, `DB_USERNAME`, `DB_PASSWORD`) pada `backend/.env`, lalu jalankan:

```bash
# Buat symlink untuk foto publik barang
php artisan storage:link

# Jalankan migrasi skema & migrasi data aman (jangan gunakan migrate:fresh pada DB berisi data)
php artisan migrate
```

#### Menyiapkan Akun Admin / Petugas / Data Contoh
Gunakan perintah Artisan berikut untuk membuat akun Admin atau Petugas secara aman tanpa password bawaan di kode sumber:

```bash
php artisan findit:account admin@findit.ac.id --role=admin --name="Administrator FindIt"
php artisan findit:account petugas@findit.ac.id --role=petugas --name="Petugas Kampus"
```

*(Opsional, khusus lingkungan lokal)* Jika ingin mengisi data contoh beserta akun demo lewat seeder, setel `SEED_DEMO_PASSWORD`, `SEED_ADMIN_PASSWORD`, dan `SEED_PETUGAS_PASSWORD` (minimal 8 karakter) di `backend/.env`, lalu jalankan:

```bash
php artisan db:seed
```

#### Menjalankan Server Laravel

```bash
# Untuk emulator/browser lokal di komputer yang sama:
php artisan serve

# Untuk perangkat fisik / HP di jaringan Wi-Fi yang sama:
php artisan serve --host=0.0.0.0 --port=8000
```

- **Base URL API**: `http://127.0.0.1:8000/api` (atau `http://10.0.2.2:8000/api` dari Android Emulator)
- **Web Admin Dashboard**: `http://127.0.0.1:8000/admin/login`

---

### 2. Aplikasi Flutter (`mobile/`)

```bash
cd mobile

# Unduh dependency Flutter
flutter pub get

# Jalankan di Android / Emulator / Chrome
flutter run
```

> **Catatan Platform & Jaringan:**
> - **Android Emulator**: Otomatis mengarah ke `http://10.0.2.2:8000/api` dengan fallback otomatis ke `http://127.0.0.1:8000/api`.
> - **Chrome / Web**: Otomatis mengarah ke `http://127.0.0.1:8000/api`. Izinkan akses kamera di browser jika menggunakan fitur ambil foto webcam.
> - **Windows Desktop (`flutter run -d windows`)**: Pastikan **Developer Mode** aktif di Windows (`start ms-settings:developers`) karena build plugin Flutter membutuhkan dukungan symlink.
> - **HP Fisik via Wi-Fi**: Jalankan Laravel dengan `--host=0.0.0.0 --port=8000`, lalu atur IP laptop pada tombol pengaturan server di halaman Login aplikasi.

---

## Pengujian (Testing)

### Backend (PHPUnit)
```bash
cd backend
php artisan test
```

Pengujian konkurensi menggunakan MySQL khusus testing, bukan database aplikasi. CI menyiapkan database terpisah. Untuk prosedur backup dan migrasi instalasi berisi data, ikuti panduan operasi internal di `docs/operations.md`.
Suite backend mencakup validasi login/register, alur persetujuan admin, proteksi role admin & petugas, klaim ganda, larangan keputusan pengajuan sendiri, otorisasi bukti privat & kontak WhatsApp, syarat penutupan laporan, perlindungan penghapusan saat serah terima, ubah/reset password, notifikasi, dan penghapusan akun. Tes MySQL juga memeriksa keputusan bersamaan serta penghapusan yang menunggu transaksi persetujuan.

### Mobile (Flutter Analyze & Test)
```bash
cd mobile
flutter analyze
flutter test
```
Mencakup analisis statis (`No issues found!`) dan 35 widget/unit test (endpoint, alur klaim/temuan, izin tindakan dari API, kamera & fallback galeri, profil & notifikasi, serta SafeArea & skalabilitas teks, migrasi secure storage, sesi berakhir, filter kategori ID 1, respons pencarian usang, dan retry pagination).

---

## Struktur Direktori Proyek

```text
project-kelompok/
├── README.md
├── docs/
│   ├── prd.md
│   └── file.md
├── backend/
│   ├── app/
│   │   ├── Console/Commands/ProvisionAccountCommand.php
│   │   ├── Http/
│   │   │   ├── Controllers/Api/     # Auth, Item, Claim, FoundReport, Profile, Notification, Category, Location
│   │   │   ├── Controllers/Web/     # AdminAuthController, AdminDashboardController
│   │   │   ├── Middleware/          # EnsureUserHasRole
│   │   │   ├── Requests/Api/        # Form Requests validasi input & file upload
│   │   │   └── Resources/           # ItemResource, ClaimResource, FoundReportResource
│   │   ├── Models/
│   │   ├── Policies/                # ItemPolicy, ClaimPolicy, FoundReportPolicy
│   │   └── Services/                # ClaimWorkflowService
│   ├── database/
│   │   ├── migrations/
│   │   └── seeders/
│   ├── resources/views/admin/       # Blade UI untuk Admin Dashboard
│   ├── routes/
│   │   ├── api.php
│   │   └── web.php
│   └── tests/Feature/
└── mobile/
    ├── lib/
    │   ├── core/
    │   │   ├── constants/           # AppColors, ApiEndpoints
    │   │   ├── network/             # ApiService
    │   │   └── utils/               # PhotoPickerHelper, WhatsApp launcher
    │   ├── models/                  # UserModel, ItemModel, ClaimModel, FoundReportModel, NotificationModel, dll.
    │   ├── screens/                 # auth, camera, detail, history, home, notification, profile, report, search, splash
    │   └── widgets/
    └── test/
```

Build release menggunakan HTTPS melalui `--dart-define=API_BASE_URL=https://domain-api-kampus/api`. Android memerlukan upload keystore pengelola pada `android/key.properties`; debug signing tidak digunakan untuk release. Detail konfigurasi dan pemulihan backup ada di panduan operasi internal di `docs/operations.md`.

Backend memakai Blade dengan CSS/JavaScript langsung pada template admin, sehingga tidak memerlukan npm atau Vite. Jalankan `composer dev` atau `php artisan serve`. Kode chat internal yang tidak memiliki route telah dihapus; komunikasi serah terima tetap menggunakan WhatsApp. Migrasi lama dipertahankan untuk menjaga riwayat database.
