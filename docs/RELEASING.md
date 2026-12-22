# Panduan Rilis

## 1. Langkah rilis

1. Buat branch, lalu pull request ke `main`. Job `test` harus lulus dan perubahan ditinjau minimal satu orang.
2. Tentukan nomor versi: MAJOR bila klien lama rusak, MINOR untuk fitur baru, PATCH untuk perbaikan.
   Selama versi masih 0.x, perubahan yang merusak klien lama menaikkan MINOR dan ditulis jelas di changelog.
3. Pindahkan catatan perubahan ke versi baru di `CHANGELOG.md`, lalu gabungkan pull request.
4. Tunggu job `test`, `build`, dan `staging` di `main` hijau (kriteria di bagian 2).
5. Beri tag pada commit yang sudah lulus, bukan commit lain:

   ```bash
   git fetch origin
   git tag -a v0.5.0 <sha-commit-main> -m "Rilis v0.5.0"
   git push origin v0.5.0
   ```

6. Image yang dirilis adalah `ghcr.io/nauvananta-alp/musiwatch-api:<sha-commit>`. Tag `latest` tidak dipakai.

Push tag `v*` menjalankan pipeline sekali lagi untuk commit yang sama. Pipeline ini belum men-deploy ke produksi,
karena belum ada cluster produksi.

## 2. Kriteria lulus staging

- Rollout database dan API selesai, masing-masing paling lama 180 detik.
- `/health/ready` menjawab 200, artinya API tersambung ke database.
- `/v1/stations` tanpa token menjawab 401.
- Grype tidak menemukan kerentanan Critical yang sudah punya perbaikan.

Bila salah satu gagal, versi tidak dirilis.

## 3. Rollback

Lakukan bila error 5xx atau permintaan lambat melewati batas SLO di `docs/P4b.md`, atau rollout macet.

```bash
kubectl rollout undo deployment/musiwatch-api
kubectl rollout status deployment/musiwatch-api --timeout=180s
kubectl rollout history deployment/musiwatch-api
```

Untuk kembali ke versi tertentu, pakai SHA-nya:
`kubectl set image deployment/musiwatch-api api=ghcr.io/nauvananta-alp/musiwatch-api:<sha>`.

Setelah pulih: periksa `/health/ready` dan dashboard RED, catat kejadiannya, lalu batalkan perubahan di Git dengan
`git revert` agar rilis berikutnya tidak membawa masalah yang sama.

## 4. Migrasi database: expand-contract

Rollback kode tidak mengembalikan skema database. Karena itu setiap perubahan skema dibagi menjadi beberapa rilis:

| Tahap | Yang dilakukan | Bila perlu rollback |
| --- | --- | --- |
| 1. Expand | Tambah kolom baru yang boleh kosong. Kolom lama tetap ada | Aman, kode lama mengabaikan kolom baru |
| 2. Tulis ganda | Kode menulis ke kolom lama dan baru, membaca kolom baru dengan cadangan kolom lama | Aman, kolom lama tetap terisi |
| 3. Backfill | Isi kolom baru untuk data lama, sedikit demi sedikit | Aman, bisa diulang |
| 4. Contract | Hapus kolom lama setelah tidak ada klien yang memakainya | Tidak aman. Buat backup dulu |

Aturan: jangan menghapus atau mengganti nama kolom dalam rilis yang sama dengan perubahan kodenya. Aplikasi Android versi
lama masih beredar di ponsel petugas, jadi tahap 4 menunggu sampai versi itu tidak dipakai lagi.
