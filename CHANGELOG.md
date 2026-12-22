# Changelog

Format mengikuti [Keep a Changelog](https://keepachangelog.com/) dan [Semantic Versioning](https://semver.org/).

## [0.5.0] - 2026-12-22

### Added
- Pipeline GitHub Actions: lint dan uji, build dengan pemindaian Grype, SBOM, provenance, lalu staging di kind.
- Log JSON dengan `x-request-id`, metrik Prometheus, dan dashboard Grafana RED.
- Endpoint `GET /v1/stations/{id}/summary`.
- Latihan rollback (`scripts/rollback_demo.sh`), panduan rilis, dan Dependabot.

### Changed
- Manifest Kubernetes memasang kunci JWT dari Secret `jwt-keys`.
- README ditulis ulang agar sistem bisa dijalankan dari nol.

### Fixed
- Kontainer API kini berhenti dengan benar saat dimatikan. Sebelumnya sinyal berhenti tidak sampai ke Uvicorn,
  sehingga pod tertahan sekitar 30 detik di status Terminating.
- PyJWT diperbarui dari 2.9.0 ke 2.15.1 untuk menutup kerentanan critical GHSA-ffc3-869f-jxw9 yang ditemukan gate
  Grype. FastAPI diperbarui ke 0.168.4 (Starlette 1.11.2) untuk tiga kerentanan high.
- Data uji 300.000 baris tidak lagi ikut termuat saat database baru dibuat.

## [0.4.0] - 2026-12-22

### Added
- Login dengan JWT RS256 dan pembatasan akses per wilayah.
- TLS lewat Caddy di port 8443; token di Android dienkripsi dengan kunci Keystore.
- Uji keamanan otomatis dengan pytest.

### Changed
- Tidak kompatibel dengan klien lama: semua endpoint `/v1/*` selain login membutuhkan token, dan port 8000 ditutup.

### Fixed
- Petugas tidak lagi bisa mengubah pengukuran wilayah lain dengan mengirim `id` baris tersebut.

## [0.3.0] - 2026-12-22

### Added
- Sinkronisasi offline: `POST /v1/sync/push` dan `GET /v1/sync/pull`, deteksi konflik, dan tanda hapus.
- Aplikasi Android menyimpan pengukuran di Room dan mengirimnya lewat WorkManager.

### Changed
- `/health/ready` memeriksa koneksi database.

## [0.2.0] - 2026-12-22

### Added
- Image Docker, Docker Compose dengan PostgreSQL, manifest Kubernetes, serta `/health/live` dan `/health/ready`.

## [0.1.0] - 2026-12-22

### Added
- API stasiun dengan paginasi, gzip, dan ETag, serta klien Android dengan timeout dan retry.

### Fixed
- Skrip pengukuran latency berhenti sebelum kondisi ETag karena memakai permintaan HEAD.
