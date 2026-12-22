# Lembar Kerja Praktik 4a - Keamanan (P4.1)

Nama / NIM: Nauvananta Alphariz / 09011282328041
Tag Git: `p4a-final`
Lingkungan uji: runner GitHub Actions; API, PostgreSQL 16, dan Caddy lewat Docker Compose; pytest dengan Python 3.12; aplikasi di emulator Android 16 (API 36). Dijalankan oleh workflow `.github/workflows/p4a-security.yml`.

---

## 1. Threat model STRIDE

Batas kepercayaan: aplikasi dan jaringan seluler dianggap tidak dapat dipercaya, sehingga semua keputusan akses
dilakukan di server.

| Kategori | Endpoint | Ancaman | Kontrol yang diterapkan | Bukti |
|---|---|---|---|---|
| Spoofing | semua `/v1/*` | Orang luar membuat token sendiri, atau mengirim `officer_id` milik petugas lain | Token RS256 diperiksa tanda tangan, `exp`, `iss`, `aud`; algoritma dibatasi `RS256`; `officer_id` diambil dari token, isi dari klien diabaikan | `test_alg_none_ditolak`, `test_audiens_salah_ditolak` |
| Tampering | `sync/push` | Nilai pH diubah di jaringan, atau petugas mengubah data wilayah lain | TLS 1.3 lewat Caddy; batas nilai di server dan database; wilayah diperiksa pada stasiun yang dikirim **dan** pada baris yang sudah ada | `tls.txt`, `test_push_ubah_baris_wilayah_lain_ditolak` |
| Repudiation | `sync/push` | Petugas menyangkal pernah mengirim data | `officer_id` diisi server dari klaim `sub`, disertai versi dan `change_seq` | `api/app/sync.py` |
| Information disclosure | `sync/pull`, `stations/{id}/measurements` | Petugas membaca data wilayah lain dengan mengganti ID atau lewat pull | Pemeriksaan wilayah per stasiun; pull hanya mengembalikan stasiun di wilayah pengguna; `Cache-Control: private` | `test_wilayah_lain_403`, `test_pull_hanya_wilayah_sendiri` |
| Denial of service | `sync/push`, `sync/pull` | Kiriman sangat besar menghabiskan memori | Maksimal 500 perubahan per kiriman, `limit` maksimal 500, limit CPU dan memori kontainer | `PushBatch`, `docker-compose.yml` |
| Elevation of privilege | semua `/v1/*` | Petugas mengubah `role` di token menjadi `admin` | Tanda tangan tidak cocok lagi, sehingga ditolak 401 | `test_payload_diubah_ditolak` |

---

## 2. Hasil pytest sebelum dan sesudah

| Uji | Kode akhir P3 | Kode P4a |
|---|---|---|
| `test_tanpa_token_401` | gagal (404) | lulus |
| `test_wilayah_lain_403` | gagal (404) | lulus |
| `test_wilayah_sendiri_200` | gagal (404) | lulus |
| `test_alg_none_ditolak` | gagal (200) | lulus |
| `test_audiens_salah_ditolak` | gagal (200) | lulus |
| `test_token_kedaluwarsa_ditolak` | gagal (200) | lulus |
| `test_push_wilayah_lain_ditolak` | gagal (422) | lulus |
| `test_push_ubah_baris_wilayah_lain_ditolak` | gagal | lulus |
| `test_pull_hanya_wilayah_sendiri` | lulus (lihat catatan) | lulus |
| `test_payload_diubah_ditolak` | gagal (200) | lulus |
| **Total** | **9 gagal, 1 lulus** | **10 lulus** |

Tiga uji pertama gagal dengan 404 karena endpoint pengukuran per stasiun belum ada di P3. Uji pull lulus di P3
karena persiapannya (menulis data wilayah lain) ditolak lebih dulu, jadi kelulusan itu tidak berarti P3 aman: di P3
siapa pun bisa menarik semua data tanpa token.

**Celah tambahan yang ditemukan.** Kode P4a dari paket hanya memeriksa `station_id` yang dikirim klien. Petugas
ilir-barat dapat mengirim `id` pengukuran milik seberang-ulu disertai `station_id` wilayahnya sendiri, lalu mengubah
atau menghapus baris itu. Uji pada kode tersebut membuktikannya (1 gagal, 9 lulus):

```text
FAILED test_push_ubah_baris_wilayah_lain_ditolak - AssertionError: assert 'updated' == 'forbidden'
```

Perbaikannya di `api/app/sync.py`: wilayah stasiun pada baris yang sudah ada ikut diperiksa sebelum diubah.

Log: [sebelum](p4a/pytest_sebelum.txt), [celah push](p4a/pytest_celah_push.txt), [sesudah](p4a/pytest_sesudah.txt).
Uji lewat API sungguhan (login salah 401, tanpa token 401, wilayah sendiri 200, wilayah lain 403):
[p4a/otorisasi.txt](p4a/otorisasi.txt).

---

## 3. Bukti TLS

```text
$ curl -v --cacert "$(mkcert -CAROOT)/rootCA.pem" https://localhost:8443/health/live
* SSL connection using TLSv1.3 / TLS_AES_128_GCM_SHA256 / x25519 / RSASSA-PSS
*   subjectAltName: "localhost" matches cert's "localhost"
* SSL certificate verified via OpenSSL.
< HTTP/2 200
{"status":"alive"}

$ curl http://localhost:8000/health/live
curl: (7) Failed to connect to localhost port 8000 after 0 ms: Could not connect to server
```

API hanya bisa dijangkau lewat Caddy di port 8443. Di aplikasi, izin HTTP polos dicabut
(`cleartextTrafficPermitted="false"`), dan CA mkcert hanya dipercaya pada build debug. Log: [p4a/tls.txt](p4a/tls.txt).

---

## 4. Bukti secret

```text
$ git log --all --oneline -- deploy/secrets deploy/certs deploy/.env
(kosong)
```

- Pencarian blok kunci privat di seluruh riwayat Git juga kosong.
- Kunci JWT dibuat `scripts/gen_keys.sh` di `deploy/secrets/`, yang tercantum di `.gitignore`, lalu dipasang ke kontainer
  sebagai folder baca-saja `/run/secrets/jwt`. Percobaan menulis ke sana ditolak: `Read-only file system`.
- Lokasinya diberikan lewat `JWT_PRIVATE_KEY_FILE` dan `JWT_PUBLIC_KEY_FILE`. Tidak ada kunci di dalam image.
- `api/db/002_users.sql` memuat kata sandi tiga akun contoh dari modul. Akun ini khusus lab dan tidak boleh dipakai
  di sistem sungguhan.

Log: [p4a/secret.txt](p4a/secret.txt).

---

## 5. Token di perangkat

Dijalankan `scripts/p4a_uji_android.py` di emulator, dengan API diakses lewat `https://10.0.2.2:8443`:

| Uji | Hasil |
|---|---|
| Login dengan kata sandi salah | Ditolak, pesannya sama untuk nama atau sandi yang salah |
| Login `petugas.ib` | Berhasil |
| Simpan di S-001 (wilayah sendiri) | Tersinkron |
| Simpan di S-002 (wilayah lain) | Ditolak server, ditandai di aplikasi |
| Isi `shared_prefs/auth.xml` | Teks terenkripsi, bukan JWT polos |
| Token di Logcat | Tidak ada |
| Token ditolak server saat ada 2 data offline | Aplikasi meminta masuk lagi, kedua data tetap ada |
| Masuk lagi | Kedua data terkirim |

| Wilayah lain ditolak | Sesi berakhir, data tetap ada | Setelah masuk lagi |
|---|---|---|
| ![wilayah](img/p4a_wilayah.png) | ![sesi](img/p4a_sesi_berakhir.png) | ![masuk](img/p4a_masuk_lagi.png) |

Token dienkripsi AES-GCM dengan kunci yang dibuat di Android Keystore (`auth/TokenStore.kt`). Saat server menjawab 401,
`SyncWorker` berhenti tanpa mencoba ulang dan baris PENDING tidak disentuh. Log: [p4a/android.txt](p4a/android.txt).

---

## 6. Pemetaan ke MASVS dan risiko tersisa

| Kelompok | Kontrol |
|---|---|
| MASVS-STORAGE | Token terenkripsi dengan kunci Keystore; kata sandi tidak disimpan; `allowBackup="false"`; token tidak ditulis ke log |
| MASVS-NETWORK | Semua trafik lewat TLS; HTTP polos diblokir; sertifikat diperiksa |
| MASVS-AUTH | Token berlaku 15 menit; diperiksa server di setiap permintaan; hak akses per wilayah ditegakkan di server |

**Risiko yang masih tersisa.** Token yang dicuri tetap bisa dipakai sampai 15 menit, karena belum ada cara
mencabutnya. Selain itu, login mengirim kata sandi langsung dari aplikasi ke API. Pola ini tidak boleh dipakai untuk
sistem sungguhan menurut RFC 9700; penggantinya Authorization Code dengan PKCE lewat penyedia identitas. Percobaan
login juga belum dibatasi, sehingga kata sandi bisa ditebak berulang kali.

---

## 7. Kendala dan bagian yang belum selesai

- Tantangan opsional (refresh token yang dirotasi) tidak dikerjakan. Pengguna login ulang setiap 15 menit.
- Data pengukuran di database lokal belum dienkripsi; hanya token yang dienkripsi.
- Di emulator uji, CA mkcert dipasang lewat adb, bukan lewat menu Settings.
- Skrip Praktik 1 sampai 3 yang mengakses `http://localhost:8000` hanya berlaku pada tag praktik masing-masing.

---

## 8. Sumber dan bantuan

- Modul Praktikum FSK4110 Revisi 2, Praktik 4a; Bahan Ajar FSK4110 Revisi 2, Pertemuan 10.
- Paket kode `musiwatch-praktikum`, folder `p4a-security`.
- OWASP MASVS, OWASP API Security Top 10 (BOLA), RFC 9700.
- Pustaka: PyJWT, bcrypt, pytest, OkHttp; perkakas: Caddy, mkcert.
- Bantuan AI generatif: Claude (Anthropic) dipakai untuk menemukan dan menutup celah pada `sync/push`, menambah tiga
  uji, menulis `LoginActivity.kt`, `auth/Sesi.kt`, skrip uji, dan workflow, menjalankan uji di GitHub Actions, serta
  menyusun draf lembar kerja ini.
