# Klien Android MusiWatch (Praktik 1)

Folder ini berisi file sumber yang dimasukkan ke proyek Android Studio. Proyek Gradle lengkap tidak
disertakan; buat sendiri dengan langkah di bawah, lalu salin file dari folder ini.

## 1. Buat proyek

Android Studio > New Project > **Empty Activity**.

| Isian | Nilai |
| --- | --- |
| Name | MusiWatch |
| Package name | `id.unsri.musiwatch` |
| Language | Kotlin |
| Minimum SDK | API 24 |

Setelah proyek jadi, pastikan `compileSdk = 36` dan `targetSdk = 36` di `app/build.gradle.kts`.

## 2. Salin file

| Dari folder ini | Ke proyek Android Studio |
| --- | --- |
| `app/src/main/java/id/unsri/musiwatch/MainActivity.kt` | timpa `MainActivity.kt` bawaan template |
| `app/src/main/java/id/unsri/musiwatch/net/HttpClients.kt` | buat paket `net`, salin ke sana |
| `app/src/main/java/id/unsri/musiwatch/net/RetryInterceptor.kt` | paket `net` |
| `app/src/main/res/xml/network_security_config.xml` | buat folder `res/xml`, salin ke sana |

File `ui/theme/*` bawaan template boleh dibiarkan atau dihapus; `MainActivity.kt` di sini tidak memakainya.

## 3. Dependensi

Tambahkan di blok `dependencies` pada `app/build.gradle.kts`:

    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")

`lifecycle-runtime-ktx`, `activity`, dan `core-ktx` sudah ada di template Empty Activity. Lalu Sync Now.

## 4. Manifest

Di `app/src/main/AndroidManifest.xml`, tambahkan izin di atas `<application>` dan atribut di dalam tag `<application>`:

    <uses-permission android:name="android.permission.INTERNET" />

    <application
        android:networkSecurityConfig="@xml/network_security_config"
        ... >

Konfigurasi ini mengizinkan HTTP polos hanya ke `10.0.2.2` (alamat laptop dilihat dari emulator).
Izin ini dicabut di Praktik 4a saat API dipasang di belakang TLS.

## 5. Jalankan

1. Di laptop, jalankan API: `cd api && uvicorn app.main:app --host 0.0.0.0 --port 8000`.
2. Jalankan emulator image API 36, lalu Run aplikasi.
3. Tombol **Uji /v1/flaky 20x TANPA retry** lalu **DENGAN retry**: tangkap layar ringkasannya.
4. Tombol **Muat 50 stasiun x10** untuk tiap profil jaringan (lihat bagian 6). Isi kolom profil sebelum menekan tombol.

## 6. Profil jaringan emulator

Cara termudah: jalankan emulator dari terminal dengan profil tertentu, satu per satu.

    emulator -avd <nama_avd> -netdelay none -netspeed full
    emulator -avd <nama_avd> -netdelay umts -netspeed hsdpa
    emulator -avd <nama_avd> -netdelay edge -netspeed edge

Nama AVD bisa dilihat dengan `emulator -list-avds`. Alternatifnya, ubah lewat Extended Controls > Cellular
(Network type dan Signal strength) saat emulator berjalan.

## Catatan versi

- Google Play mewajibkan target API 36 sejak 31 Agustus 2026, jadi proyek memakai compileSdk dan targetSdk 36.
- Target API 35 ke atas memaksa tampilan edge-to-edge; `MainActivity` memanggil `enableEdgeToEdge()` dan
  memberi padding dari `WindowInsets` agar tombol tidak tertutup status bar.
- OkHttp 4.12 dipertahankan agar cocok dengan teks modul. Bila Android Studio menyarankan versi pustaka lain,
  catat versi akhir di `docs/P1.md`.
