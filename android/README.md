# Klien Android MusiWatch (Praktik 1)

Proyek Android Studio lengkap: Kotlin, minSdk 24, compileSdk dan targetSdk 36, OkHttp 4.12.

## Menjalankan

1. Jalankan API di laptop: `cd api && uvicorn app.main:app --host 0.0.0.0 --port 8000`.
2. Buka folder `android/` ini di Android Studio, tunggu Gradle Sync, pilih emulator API 36, lalu Run.
   Lewat terminal (JDK 17): `./gradlew installDebug`.
3. Tekan tombol **Muat 50 stasiun x10**, **Uji /v1/flaky 20x TANPA retry**, atau **DENGAN retry**.

Emulator melihat laptop sebagai `10.0.2.2`. HTTP polos hanya diizinkan ke alamat itu
(`res/xml/network_security_config.xml`); izin ini dicabut di Praktik 4a.

## Profil jaringan

Di Linux, dari akar repositori: `sudo scripts/profil_jaringan.sh hsdpa` (atau `edge`), lalu kembalikan dengan
`sudo scripts/profil_jaringan.sh full`. Kolom teks di aplikasi hanya label untuk hasil.

## Uji otomatis

Dengan emulator, aplikasi, dan API berjalan: `python3 scripts/uji_android.py docs/img docs/p1_android.txt`.
Workflow `.github/workflows/p1-android.yml` menjalankan langkah yang sama di GitHub Actions.
