# MusiWatch

Repositori praktikum FSK4110 Komputasi Bergerak dan Awan, Universitas Sriwijaya. MusiWatch terdiri dari API
(Python/FastAPI) dan klien Android (Kotlin) untuk petugas pemantau kualitas air Sungai Musi. Repositori ini
dipakai untuk seluruh praktik; setiap praktik dikumpulkan sebagai tag Git (`p1-final`, `p2-final`, dan seterusnya).

## Isi repositori (Praktik 1)

| Path | Isi |
| --- | --- |
| `api/` | API FastAPI: `/v1/stations` (paginasi, gzip, ETag) dan `/v1/flaky` (simulasi server tidak stabil) |
| `android/` | Klien Android: timeout, retry berbatas dengan backoff dan jitter, layar uji |
| `scripts/measure_latency.sh` | Pengukuran latency dengan curl, keluaran CSV |
| `scripts/summarize_latency.py` | Menghitung median dan maksimum dari CSV menjadi tabel Markdown |
| `scripts/profil_jaringan.sh` | Membatasi jaringan ke API setara full, hsdpa, atau edge (`tc netem`) |
| `scripts/uji_android.py` | Menekan tombol aplikasi lewat adb, menyimpan hasil dan tangkapan layar |
| `.github/workflows/p1-android.yml` | Build aplikasi dan uji di emulator API 36 |
| `docs/P1.md` | Lembar kerja Praktik 1; data mentah di `docs/p1_curl.csv` dan `docs/p1_android.txt` |

## Menjalankan Praktik 1 dari nol

Kebutuhan: Python 3.12, curl, bash (Linux, macOS, atau WSL2), Android Studio dengan emulator API 36.

### 1. API

```bash
cd api
python3 -m venv .venv
source .venv/bin/activate          # Windows PowerShell: .venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Cek dari terminal lain: `curl -s "localhost:8000/v1/stations?limit=2"` harus mengembalikan 2 item dan `"next_offset":2`.

### 2. Pengukuran latency (P1.1)

Dari akar repositori, dengan API tetap berjalan:

```bash
chmod +x scripts/measure_latency.sh
BASE=http://localhost:8000 HTTPS_URL=https://unsri.ac.id/ N=10 scripts/measure_latency.sh > docs/p1_curl.csv
python3 scripts/summarize_latency.py docs/p1_curl.csv > docs/p1_tabel_curl.md
```

### 3. Klien Android (P1.1 profil jaringan dan P1.3)

Ikuti `android/README.md`.

## Menjalankan Praktik 2

Kebutuhan tambahan: Docker dengan Compose v2, kind 0.31 atau lebih baru, dan kubectl. Dari akar repositori:

```bash
cp deploy/.env.example deploy/.env       # lalu ganti DB_PASSWORD dengan nilai acak (huruf dan angka)
docker compose -f deploy/docker-compose.yml up -d --build
curl localhost:8000/health/ready
docker compose -f deploy/docker-compose.yml down
scripts/p2_kind.sh                       # deploy ke Kubernetes lokal
```

`scripts/p2_uji.sh` mengulang seluruh pengukuran dan menulis hasilnya ke `docs/p2/`. Lembar kerja: `docs/P2.md`.
Hapus cluster dengan `kind delete cluster --name musiwatch`.

## Menjalankan Praktik 3

Skema database hanya dimuat saat volume kosong, jadi hapus volume Praktik 2 dulu (data lama ikut terhapus):

```bash
docker compose -f deploy/docker-compose.yml down -v
docker compose -f deploy/docker-compose.yml up -d --build
scripts/test_sync.sh
```

Di aplikasi, buka **Pengukuran lapangan (P3)**, simpan data saat mode pesawat, lalu matikan mode pesawat.
Uji otomatis: `python3 scripts/p3_uji_android.py docs/img`. Lembar kerja: `docs/P3.md`.

## Menjalankan Praktik 4a

Kebutuhan tambahan: mkcert dan openssl. Mulai praktik ini API hanya bisa diakses lewat `https://localhost:8443`.

```bash
scripts/gen_keys.sh && scripts/gen_certs.sh
docker compose -f deploy/docker-compose.yml up -d --build
scripts/apply_users.sh
export TOKEN=$(scripts/login.sh petugas.ib musiwatch-lab-1)
scripts/test_sync.sh
```

Uji keamanan: `cd api && pip install -r requirements.txt -r requirements-dev.txt`, lalu
`DATABASE_URL=postgresql://musiwatch:<DB_PASSWORD>@localhost:5432/musiwatch pytest -q`. Akun contoh ada di
`api/db/002_users.sql`. Agar aplikasi memercayai sertifikat, pasang `rootCA.pem` dari `mkcert -CAROOT` di emulator lewat
Settings > Security > Encryption & credentials > Install a certificate. Lembar kerja: `docs/P4a.md`.

## Menjalankan Praktik 4b

Setelah langkah Praktik 4a, stack juga menyalakan Prometheus (http://localhost:9090) dan Grafana
(http://localhost:3000, dashboard **MusiWatch RED**). `scripts/p4b_uji.sh` menjalankan eksperimen E1 sampai E3
(sekitar 15 menit) dan menulis hasilnya ke `docs/p4b/`. Skrip ini menambah 300.000 baris data uji setiap kali
dijalankan; mulai dari volume kosong agar hasilnya sebanding. Lembar kerja: `docs/P4b.md`.

## Catatan perubahan dari modul

- `scripts/measure_latency.sh`: modul mengambil ETag dengan `curl -sI` (permintaan HEAD). FastAPI menjawab HEAD
  dengan 405 tanpa header ETag, sehingga skrip berhenti diam-diam sebelum kondisi c dan d. Skrip ini mengambil
  ETag lewat GET biasa.
- `loadStations` di `HttpClients.kt`: durasi dihitung setelah body selesai dibaca, bukan sebelumnya.
- Profil jaringan memakai `tc netem`, karena pengaturan jaringan emulator 37.x tidak memperlambat koneksi.
- `scripts/summarize_latency.py` dan `android/.../MainActivity.kt` ditambahkan untuk mengolah hasil ukur dan
  menyediakan layar uji.
