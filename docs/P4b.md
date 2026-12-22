# Lembar Kerja Praktik 4b - Observability dan Uji Beban (P4.2)

Nama / NIM: Nauvananta Alphariz / 09011282328041
Tag Git: `p4b-final`
Lingkungan uji: runner GitHub Actions (4 vCPU); PostgreSQL 16, API (limit 0,5 CPU), Caddy, Prometheus 2.54.1, dan Grafana 11.2.0 lewat Docker Compose; k6 2.4.0. Dijalankan `scripts/p4b_uji.sh` lewat workflow `.github/workflows/p4b-observability.yml`. Keluaran utuh ada di `docs/p4b/`.

---

## 1. Bukti observability

### 1.1 Log terstruktur dengan request ID

| Permintaan | `x-request-id` di header respons | `rid` di log |
|---|---|---|
| `S-001/summary` | `058e2dc9-b47a-451b-9908-7d5819617bc8` | sama |
| `S-003/summary` | `958fd504-0843-44a3-9ca2-65c5bd5c9560` | sama |
| `S-005/summary` | `e0020764-6adc-42b4-a71b-468b7b821870` | sama |

```json
{"rid": "058e2dc9-b47a-451b-9908-7d5819617bc8", "method": "GET", "path": "/v1/stations/S-001/summary", "status": 200, "duration_ms": 555.2}
{"rid": "958fd504-0843-44a3-9ca2-65c5bd5c9560", "method": "GET", "path": "/v1/stations/S-003/summary", "status": 200, "duration_ms": 548.6}
{"rid": "e0020764-6adc-42b4-a71b-468b7b821870", "method": "GET", "path": "/v1/stations/S-005/summary", "status": 200, "duration_ms": 551.7}
```

Bila pengguna melaporkan masalah beserta `x-request-id`, barisnya bisa langsung dicari di log. Log tidak memuat token
maupun isi data. Endpoint `/metrics` menjawab 404 dari luar, sedangkan Prometheus membacanya lewat jaringan internal
(status `up`). Log: [p4b/log.txt](p4b/log.txt).

### 1.2 Dashboard RED

![Dashboard RED](img/p4b_red.png)

Tiga lereng pada panel pertama adalah E1, E2, dan E3. Pada E1, rate tertahan di sekitar 3 permintaan per detik karena
server jenuh. Setelah indeks dibuat, rate naik menjadi sekitar 20. Error ratio 0% selama uji.

**Keterbatasan panel p95.** Pustaka `prometheus-fastapi-instrumentator` hanya membagi durasi per endpoint pada batas
0,1, 0,5, dan 1 detik. Akibatnya nilai di atas 1 detik tampil sebagai 1 detik, dan semua yang di bawah 0,1 detik tampil
sekitar 95 ms. Panel ini cukup untuk melihat ada masalah atau tidak, tetapi angka p95 di bagian 2 diambil dari k6.
Perbaikannya: menambah batas yang lebih rapat, misalnya 0,01, 0,025, 0,05, 2,5, dan 5 detik.

Dashboard dimuat otomatis dari `deploy/observability/grafana/dashboards/red.json`.

---

## 2. Hasil eksperimen E1 sampai E3

Beban sama untuk ketiganya: naik ke 20 pengguna dalam 1 menit, bertahan 3 menit, turun 30 detik. Data 300.000 baris.

| | E1: satu query per hari, tanpa indeks | E2: E1 + indeks | E3: satu query `GROUP BY` + indeks |
|---|---|---|---|
| Throughput | 2,90 req/s | 16,47 req/s | 16,64 req/s |
| p50 | 5.359,0 ms | 13,2 ms | 5,0 ms |
| p95 | 6.065,8 ms | 18,3 ms | 6,6 ms |
| p99 | 6.384,6 ms | 21,4 ms | 8,1 ms |
| Error rate | 0% | 0% | 0% |
| CPU database (median) | 394% | 13% | 1% |
| CPU API (median) | 3% | 10% | 4% |
| Threshold k6 (p95 < 800 ms, error < 1%) | GAGAL | LULUS | LULUS |

CPU 394% berarti hampir keempat inti terpakai penuh. Throughput E2 dan E3 hampir sama karena dibatasi skenario: 20
pengguna masing-masing menunggu 1 detik di antara permintaan, sehingga paling banyak sekitar 20 permintaan per detik.
Angka ini bukan batas kemampuan server.

Ringkasan k6: [E1](p4b/e1.txt), [E2](p4b/e2.txt), [E3](p4b/e3.txt); JSON lengkap di folder yang sama.

---

## 3. Diagnosis

**E1: waktu habis di database.** Satu permintaan `/summary?days=30` menjalankan 30 query, satu per hari. Tanpa indeks,
setiap query membaca seluruh tabel:

```text
Parallel Seq Scan on measurements ... (actual time=9.237..15.049 rows=1 loops=3)
  Rows Removed by Filter: 99999
Execution Time: 23.072 ms
```

Tiga proses masing-masing membuang 99.999 baris, jadi 300.000 baris dibaca untuk mendapat 3 baris. Tanpa beban lain,
satu permintaan butuh sekitar 550 ms (lihat log di 1.1), sesuai dengan 30 query sekitar 18 ms. Dengan 20 pengguna,
CPU database penuh dan permintaan saling menunggu, sehingga p95 menjadi 6 detik. CPU API hanya 3%, jadi menambah
instans API tidak akan membantu.

**E2: indeks menghilangkan pembacaan seluruh tabel.** Indeks `(station_id, measured_at DESC)` langsung menuju baris
yang dicari:

```text
Index Scan using idx_meas_station_time ... (actual time=0.035..0.043 rows=3 loops=1)
Execution Time: 0.120 ms
```

Satu query turun dari 23,07 ms menjadi 0,12 ms, sekitar 190 kali lebih cepat. Jumlah query tetap 30 per permintaan.

**E3: 30 query menjadi satu.** Satu query `GROUP BY` mengambil 84 baris sekaligus dalam 0,55 ms. Yang hilang adalah 29
kali bolak-balik antara API dan database, sehingga p95 turun dari 18,3 ms menjadi 6,6 ms dan CPU database dari 13%
menjadi 1%.

**Perbaikan yang paling berpengaruh: indeks (E2).** p95 turun 99,7%, dari 6.065,8 ms menjadi 18,3 ms. E3 menurunkan lagi
64%, tetapi dalam angka hanya 11,7 ms. E3 tetap berguna karena beban database jauh lebih ringan, dan selisihnya akan
lebih terasa bila database berada di server lain dengan jarak jaringan lebih jauh.

EXPLAIN ANALYZE utuh: [p4b/explain.txt](p4b/explain.txt).

---

## 4. Usulan SLO dan alert

| | Usulan |
|---|---|
| SLI | Persentase permintaan `GET /v1/stations/{id}/summary` yang dijawab tanpa 5xx dan selesai di bawah 500 ms |
| Target | 99,5% |
| Periode | 30 hari berjalan |
| Error budget | 0,5%. Pada 100.000 permintaan per bulan, paling banyak 500 permintaan boleh gagal atau lambat |

Batas 500 ms dipilih karena pengguna di jaringan seluler masih menunggu tambahan waktu jaringan, dan sesuai dengan
salah satu batas pengukuran yang tersedia di Prometheus. E2 dan E3 memenuhinya dengan jarak aman, E1 tidak.

**Aturan alert (berbasis gejala):** kirim peringatan bila lebih dari 5% permintaan lebih lambat dari 500 ms, atau lebih
dari 5% gagal, dihitung selama 10 menit. Laju itu 10 kali lebih cepat dari yang diperbolehkan, sehingga jatah 30 hari habis dalam 3 hari.

```promql
# permintaan lebih lambat dari 500 ms
1 - (
  sum(rate(http_request_duration_seconds_bucket{handler="/v1/stations/{station_id}/summary",le="0.5"}[10m]))
  / sum(rate(http_request_duration_seconds_count{handler="/v1/stations/{station_id}/summary"}[10m]))
) > 0.05
or
# permintaan gagal
  sum(rate(http_requests_total{handler="/v1/stations/{station_id}/summary",status="5xx"}[10m]))
  / sum(rate(http_requests_total{handler="/v1/stations/{station_id}/summary"}[10m])) > 0.05
```

Keduanya dihitung terpisah karena metrik durasi dari pustaka ini tidak menyimpan kode status.

Alert tidak dipasang pada CPU database, karena CPU tinggi belum tentu dirasakan pengguna.

---

## 5. Perilaku `/health/live` dan `/health/ready`

| Kondisi database | `/health/live` | `/health/ready` |
|---|---|---|
| Hidup | 200 `alive` | 200 `ready` |
| Dihentikan | 200 `alive` | 503 `not-ready` |
| Dinyalakan lagi | 200 `alive` | 200 `ready`, setelah 2 detik |

Prosesnya tetap sehat, sehingga tidak perlu di-restart. Yang berubah hanya kesiapan menerima permintaan, dan API pulih
sendiri tanpa dinyalakan ulang. Log: [p4b/health.txt](p4b/health.txt).

---

## 6. Kendala dan bagian yang belum selesai

- Batas durasi di Prometheus terlalu kasar (bagian 1.2) dan belum diperbaiki.
- Aturan alert baru berupa usulan, belum dipasang di Prometheus dan belum diuji.
- Berkas SQL eksperimen dari paket berada di `api/db/`, sehingga 300.000 baris ikut termuat setiap kali database baru
  dibuat. Dipindahkan ke `api/db/p4b/` agar hanya berjalan bila diminta.
- k6, API, dan database berjalan di mesin yang sama, sehingga hasilnya tidak memuat waktu jaringan dan ketiganya
  berbagi CPU.

---

## 7. Sumber dan bantuan

- Modul Praktikum FSK4110 Revisi 2, Praktik 4b; Bahan Ajar FSK4110 Revisi 2, Pertemuan 12.
- Paket kode `musiwatch-praktikum`, folder `p4b-observability`, termasuk versi `GROUP BY` di `measurements.py`.
- Perkakas: Prometheus, Grafana, k6, `prometheus-fastapi-instrumentator`.
- Bantuan AI generatif: Claude (Anthropic) dipakai untuk menulis `scripts/p4b_uji.sh`, dashboard, dan workflow;
  menjalankan eksperimen di GitHub Actions; serta menyusun draf analisis dan lembar kerja ini.
