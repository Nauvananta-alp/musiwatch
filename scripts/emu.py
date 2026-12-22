"""Fungsi bantu uji emulator lewat adb: baca layar, ketuk elemen, isi kolom, tangkapan layar."""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

PKG = "id.unsri.musiwatch"
IMG = "docs/img"


def adb(*a, biner=False):
    r = subprocess.run(["adb", *a], capture_output=True, timeout=120)
    return r.stdout if biner else r.stdout.decode(errors="replace")


def catat(teks):
    print(f"[{time.strftime('%H:%M:%S')}] {teks}", flush=True)


def gagal(teks):
    gambar("gagal")
    sys.exit(teks)


def layar():
    for _ in range(10):
        adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
        try:
            return list(ET.fromstring(adb("exec-out", "cat", "/sdcard/ui.xml")).iter("node"))
        except ET.ParseError:
            time.sleep(2)
    sys.exit("Tidak bisa membaca layar")


def ada(label, atribut="text"):
    return any(label.lower() in n.get(atribut, "").lower() for n in layar())


def ketuk(label, atribut="text"):
    for _ in range(15):
        for n in layar():
            if label.lower() in n.get(atribut, "").lower():
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds")))
                adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                return
        time.sleep(1)
    gagal(f"Tidak ditemukan di layar: {label}")


def isi(nama, nilai):
    ketuk(nama, "content-desc")
    adb("shell", "input", "keyevent", "KEYCODE_MOVE_END", *["KEYCODE_DEL"] * 12)
    adb("shell", "input", "text", nilai)


def tutup_papan_ketik():
    adb("shell", "input", "keyevent", "KEYCODE_ESCAPE")


def gambar(nama):
    with open(f"{IMG}/{nama}.png", "wb") as f:
        f.write(adb("exec-out", "screencap", "-p", biner=True))


def tunggu(potongan, batas=180):
    """Tunggu sampai ada teks di layar yang memuat [potongan]; kembalikan teks itu."""
    t = time.time()
    while time.time() - t < batas:
        for n in layar():
            if potongan.lower() in n.get("text", "").lower():
                return n.get("text")
        time.sleep(2)
    gagal(f"Teks tidak muncul dalam {batas} detik: {potongan}")


def pesawat(nyala):
    adb("shell", "cmd", "connectivity", "airplane-mode", "enable" if nyala else "disable")
    time.sleep(4)
    catat(f"mode pesawat: {adb('shell', 'cmd', 'connectivity', 'airplane-mode').strip()}")
