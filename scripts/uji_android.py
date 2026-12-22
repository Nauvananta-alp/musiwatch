#!/usr/bin/env python3
"""Jalankan uji P1 di emulator lewat adb: tekan tombol aplikasi, tunggu selesai, simpan teks dan tangkapan layar.

Prasyarat: emulator menyala, aplikasi terpasang, API berjalan di port 8000 laptop/runner.
Pemakaian: python3 scripts/uji_android.py docs/img docs/p1_android.txt
"""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PKG = "id.unsri.musiwatch"
PROFIL = ("full", "hsdpa", "edge")   # parameter ada di scripts/profil_jaringan.sh


def adb(*a, biner=False):
    r = subprocess.run(["adb", *a], capture_output=True, timeout=120)
    return r.stdout if biner else r.stdout.decode(errors="replace")


def layar():
    """Daftar (teks, bounds) semua elemen di layar."""
    for _ in range(10):
        adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
        try:
            akar = ET.fromstring(adb("exec-out", "cat", "/sdcard/ui.xml"))
            return [(n.get("text", ""), n.get("bounds", "")) for n in akar.iter("node")]
        except ET.ParseError:
            time.sleep(2)
    sys.exit("Tidak bisa membaca layar emulator")


def tekan(label):
    for _ in range(15):
        for teks, b in layar():
            if label.lower() in teks.lower():
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", b))
                adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                return
            if teks.lower() == "wait":  # dialog "isn't responding" milik sistem
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", b))
                adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
        time.sleep(2)
    sys.exit(f"Tombol tidak ditemukan: {label}")


def uji(profil, tombol, penanda, gambar):
    subprocess.run(["sudo", "scripts/profil_jaringan.sh", profil], check=True)
    cek = subprocess.run(["curl", "-s", "-o", "/dev/null", "-w", "conn %{time_connect} s, total %{time_total} s",
                          "http://127.0.0.1:8000/v1/stations?limit=50"], capture_output=True, text=True).stdout
    print(f"[cek jaringan {profil}] {cek}", flush=True)
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity", "--es", "profil", profil)
    time.sleep(3)
    tekan(tombol)
    batas = time.time() + 240
    while time.time() < batas:
        time.sleep(3)
        for teks, _ in layar():
            if penanda in teks:
                with open(gambar, "wb") as f:
                    f.write(adb("exec-out", "screencap", "-p", biner=True))
                return teks.strip()
    with open(gambar, "wb") as f:
        f.write(adb("exec-out", "screencap", "-p", biner=True))
    return f"TIDAK SELESAI dalam 240 detik: {profil} {tombol}"


def main(dir_gambar, berkas):
    hasil = []
    # pemanasan, tidak dicatat: panggilan pertama setelah emulator menyala dipengaruhi pemuatan kelas aplikasi
    uji("full", "Muat 50 stasiun", "-> median", "/tmp/pemanasan.png")
    for p in PROFIL:
        hasil.append(uji(p, "Muat 50 stasiun", "-> median", f"{dir_gambar}/p1_{p}.png"))
    hasil.append(uji("full", "TANPA retry", "Ringkasan TANPA", f"{dir_gambar}/p1_flaky_tanpa_retry.png"))
    hasil.append(uji("full", "DENGAN retry", "Ringkasan DENGAN", f"{dir_gambar}/p1_flaky_dengan_retry.png"))
    with open(berkas, "w") as f:
        f.write("\n\n".join(hasil) + "\n")
    print("\n\n".join(hasil))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
