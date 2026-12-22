#!/usr/bin/env python3
"""Ringkas hasil scripts/measure_latency.sh menjadi tabel Markdown untuk docs/P1.md (butir P1.1).

Pemakaian:
    python3 scripts/summarize_latency.py docs/p1_curl.csv > docs/p1_tabel_curl.md

Kondisi d_https dipecah menurut kolom koneksi_baru:
    d_https_baru   = baris dengan koneksi_baru >= 1 (DNS, TCP, dan TLS dibangun)
    d_https_reuse  = baris dengan koneksi_baru == 0 (koneksi dipakai ulang)
"""
import csv
import statistics
import sys
from collections import defaultdict

KOLOM_WAKTU = ["dns", "conn", "tls", "ttfb", "total"]
LABEL = {
    "a_tanpa_kompresi": "a. Tanpa kompresi (limit=500)",
    "b_kompresi": "b. Kompresi gzip (limit=500)",
    "c_etag": "c. ETag, 304 (limit=50)",
    "d_https_baru": "d. HTTPS koneksi baru",
    "d_https_reuse": "d. HTTPS koneksi dipakai ulang",
}


def baca(path):
    grup = defaultdict(list)
    with open(path, newline="") as f:
        for row in csv.DictReader(f):
            k = row["kondisi"]
            if k == "d_https":
                k = "d_https_baru" if int(row["koneksi_baru"]) >= 1 else "d_https_reuse"
            grup[k].append(row)
    return grup


def ms(x):
    return f"{x * 1000:.2f}"


def ringkas(rows, kol):
    v = [float(r[kol]) for r in rows]
    return statistics.median(v), max(v)


def main(path):
    grup = baca(path)
    urutan = [k for k in LABEL if k in grup]

    print("| Kondisi | n | dns (ms) | conn (ms) | tls (ms) | ttfb (ms) | total (ms) | size (byte) | status |")
    print("|---|---|---|---|---|---|---|---|---|")
    stat = {}
    for k in urutan:
        rows = grup[k]
        sel = []
        stat[k] = {}
        for kol in KOLOM_WAKTU:
            med, mx = ringkas(rows, kol)
            stat[k][kol] = (med, mx)
            sel.append(f"{ms(med)} / {ms(mx)}")
        med_s, mx_s = ringkas(rows, "size")
        stat[k]["size"] = (med_s, mx_s)
        sel.append(f"{med_s:,.0f} / {mx_s:,.0f}".replace(",", "."))
        kode = sorted({r["status"] for r in rows})
        print(f"| {LABEL[k]} | {len(rows)} | " + " | ".join(sel) + f" | {', '.join(kode)} |")
    print()
    print("Setiap sel berisi median / maksimum. Waktu dari curl dalam detik, ditampilkan dalam milidetik.")
    print()

    # Persentase penurunan (memakai median)
    def turun(baru, lama):
        return (1 - baru / lama) * 100 if lama else float("nan")

    if "a_tanpa_kompresi" in stat and "b_kompresi" in stat:
        a, b = stat["a_tanpa_kompresi"], stat["b_kompresi"]
        print(f"- Kompresi (b vs a): size turun {turun(b['size'][0], a['size'][0]):.1f}%, "
              f"total turun {turun(b['total'][0], a['total'][0]):.1f}%.")
    if "a_tanpa_kompresi" in stat and "c_etag" in stat:
        a, c = stat["a_tanpa_kompresi"], stat["c_etag"]
        print(f"- ETag (c vs a): size turun {turun(c['size'][0], a['size'][0]):.1f}%, "
              f"total turun {turun(c['total'][0], a['total'][0]):.1f}%. "
              "Catatan: a memakai limit=500 dan c memakai limit=50, sesuai skrip modul.")
    if "d_https_baru" in stat and "d_https_reuse" in stat:
        n, r = stat["d_https_baru"], stat["d_https_reuse"]
        hemat = n["total"][0] - r["total"][0]
        print(f"- Koneksi dipakai ulang (d): total turun dari {ms(n['total'][0])} ms menjadi "
              f"{ms(r['total'][0])} ms (hemat {hemat * 1000:.1f} ms, {turun(r['total'][0], n['total'][0]):.1f}%). "
              f"Median dns/conn/tls koneksi baru: {ms(n['dns'][0])} / {ms(n['conn'][0])} / {ms(n['tls'][0])} ms.")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Pemakaian: python3 scripts/summarize_latency.py docs/p1_curl.csv")
    main(sys.argv[1])
