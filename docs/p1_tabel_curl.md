| Kondisi | n | dns (ms) | conn (ms) | tls (ms) | ttfb (ms) | total (ms) | size (byte) | status |
|---|---|---|---|---|---|---|---|---|
| a. Tanpa kompresi (limit=500) | 10 | 0.01 / 0.02 | 0.10 / 0.14 | 0.00 / 0.00 | 5.56 / 6.37 | 5.63 / 6.48 | 133.812 / 133.812 | 200 |
| b. Kompresi gzip (limit=500) | 10 | 0.01 / 0.02 | 0.10 / 0.11 | 0.00 / 0.00 | 6.38 / 6.81 | 6.55 / 6.96 | 6.086 / 6.086 | 200 |
| c. ETag, 304 (limit=50) | 10 | 0.01 / 0.02 | 0.10 / 0.11 | 0.00 / 0.00 | 0.83 / 0.88 | 0.84 / 0.89 | 0 / 0 | 304 |
| d. HTTPS koneksi baru | 10 | 1.02 / 1.73 | 5.84 / 14.68 | 20.45 / 34.73 | 80.55 / 107.50 | 95.14 / 127.87 | 85.818 / 85.818 | 200 |
| d. HTTPS koneksi dipakai ulang | 10 | 0.00 / 0.00 | 0.00 / 0.00 | 0.00 / 0.00 | 48.61 / 97.16 | 61.03 / 107.62 | 85.818 / 85.818 | 200 |

Setiap sel berisi median / maksimum. Waktu dari curl dalam detik, ditampilkan dalam milidetik.

- Kompresi (b vs a): size turun 95.5%, total turun -16.4%.
- ETag (c vs a): size turun 100.0%, total turun 85.1%. Catatan: a memakai limit=500 dan c memakai limit=50, sesuai skrip modul.
- Koneksi dipakai ulang (d): total turun dari 95.14 ms menjadi 61.03 ms (hemat 34.1 ms, 35.8%). Median dns/conn/tls koneksi baru: 1.02 / 5.84 / 20.45 ms.
