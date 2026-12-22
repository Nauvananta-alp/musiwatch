# MusiWatch

Sistem pemantauan kualitas air Sungai Musi untuk praktikum FSK4110 Komputasi Bergerak dan Awan, Universitas Sriwijaya.
Petugas mencatat pengukuran di aplikasi Android walau tanpa sinyal, lalu data dikirim ke server saat jaringan kembali.

| Bagian | Teknologi | Folder |
| --- | --- | --- |
| API | Python 3.12, FastAPI, PostgreSQL 16 | `api/` |
| Aplikasi | Kotlin, Room, WorkManager, OkHttp | `android/` |
| Deployment | Docker Compose, Caddy (TLS), Kubernetes (kind), Prometheus, Grafana | `deploy/` |
| Pipeline | GitHub Actions: test, build dan pindai, staging | `.github/workflows/ci-cd.yml` |

## Menjalankan dari nol

### 1. Kebutuhan

- Linux, macOS, atau WSL2 di Windows, dengan `bash`, `git`, `curl`, `openssl`, dan `python3`
- Docker dengan Compose v2 (`docker compose version`)
- mkcert. Ubuntu: `sudo apt install mkcert libnss3-tools`. macOS: `brew install mkcert`
- Port 8443, 5432, 9090, dan 3000 tidak sedang dipakai

### 2. Ambil kode dan siapkan rahasia

```bash
git clone https://github.com/Nauvananta-alp/musiwatch.git
cd musiwatch
```

<!-- uji -->
```bash
echo "DB_PASSWORD=$(openssl rand -hex 16)" > deploy/.env
scripts/gen_keys.sh
scripts/gen_certs.sh
```

`gen_certs.sh` meminta kata sandi komputer untuk memasang CA lokal. File `deploy/.env`, `deploy/secrets/`, dan
`deploy/certs/` tidak ikut di-commit.

### 3. Nyalakan

<!-- uji -->
```bash
docker compose -f deploy/docker-compose.yml up -d --build --wait db
docker compose -f deploy/docker-compose.yml up -d
sleep 10
curl -s --cacert "$(mkcert -CAROOT)/rootCA.pem" https://localhost:8443/health/ready
```

Hasil yang benar: `{"status":"ready"}`.

### 4. Coba

<!-- uji -->
```bash
export TOKEN=$(scripts/login.sh petugas.ib musiwatch-lab-1)
scripts/test_sync.sh
```

Hasil yang benar berurutan: `created`, `duplicate`, `updated`, `conflict`, `updated`. Token berlaku 15 menit.
Akun contoh (khusus lab) ada di `api/db/002_users.sql`. Grafana: http://localhost:3000, dashboard **MusiWatch RED**.

### 5. Uji otomatis

Butuh Python 3.12.

```bash
cd api
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
ruff check .
export DATABASE_URL="postgresql://musiwatch:$(cut -d= -f2 ../deploy/.env)@localhost:5432/musiwatch"
pytest -q
```

### 6. Aplikasi Android

Buka folder `android/` di Android Studio dan jalankan di emulator API 36. Pasang `rootCA.pem` dari `mkcert -CAROOT` di
emulator lewat Settings > Security > Encryption & credentials > Install a certificate. Rincian di `android/README.md`.

### 7. Matikan

```bash
docker compose -f deploy/docker-compose.yml down       # tambahkan -v untuk menghapus data
```

## Bila ada masalah

| Gejala | Penyebab dan solusi |
| --- | --- |
| `isi DB_PASSWORD di file .env` | Langkah 2 belum dijalankan |
| `password authentication failed` | `deploy/.env` diganti setelah database dibuat. Jalankan `down -v`, lalu ulangi langkah 3 (data terhapus) |
| Login gagal atau tabel `users` tidak ada | Database dibuat oleh versi lama. Jalankan `scripts/apply_users.sh` |
| `mkcert: command not found` | Pasang mkcert (langkah 1) |

## Kubernetes dan rollback

Butuh kind 0.31 atau lebih baru dan kubectl. `scripts/rollback_demo.sh` membuat cluster, men-deploy versi baik lalu
versi rusak, dan melakukan rollback. Hapus dengan `kind delete cluster --name musiwatch-rb`.

## Dokumen

| Praktik | Lembar kerja | Tag |
| --- | --- | --- |
| P1 API dan latency | `docs/P1.md` | `p1-final` |
| P2 Kontainer dan Kubernetes | `docs/P2.md` | `p2-final` |
| P3 Sinkronisasi offline | `docs/P3.md` | `p3-final` |
| P4a Keamanan | `docs/P4a.md` | `p4a-final` |
| P4b Observability dan uji beban | `docs/P4b.md` | `p4b-final` |
| P5 CI/CD | `docs/P5.md` | `p5-final` |

README ini berlaku untuk versi terbaru. Untuk mengulang satu praktik, buka tag-nya dan ikuti README pada tag itu.
Riwayat versi ada di `CHANGELOG.md`, dan cara merilis ada di `docs/RELEASING.md`.
