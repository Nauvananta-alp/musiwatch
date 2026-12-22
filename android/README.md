# Klien Android MusiWatch

Proyek Android Studio lengkap: Kotlin, minSdk 24, compileSdk dan targetSdk 36, OkHttp 4.12.

## Menjalankan

1. Nyalakan server dengan mengikuti README di akar repositori.
2. Pasang `rootCA.pem` (dari `mkcert -CAROOT`) di emulator: Settings > Security > Encryption & credentials >
   Install a certificate > CA certificate.
3. Buka folder `android/` ini di Android Studio, tunggu Gradle Sync, pilih emulator API 36, lalu Run.
   Lewat terminal (JDK 17): `./gradlew installDebug`.
4. Tekan **Masuk / ganti akun**, isi `petugas.ib` dan `musiwatch-lab-1`, lalu buka **Pengukuran lapangan**.

Emulator melihat laptop sebagai `10.0.2.2`, sehingga alamat server di `net/HttpClients.kt` adalah
`https://10.0.2.2:8443`. HTTP polos tidak diizinkan, dan CA buatan sendiri hanya dipercaya pada build debug.

Tombol uji Praktik 1 (muat stasiun dan `/v1/flaky`) tetap ada, tetapi sekarang juga membutuhkan login.
