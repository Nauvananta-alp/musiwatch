#!/usr/bin/env python3
"""Checkpoint P3 di emulator: simpan 5 pengukuran saat mode pesawat, tutup aplikasi, nyalakan jaringan lagi,
lalu pastikan kelimanya sampai ke server tanpa duplikat. Setelah itu uji konflik satu baris.

Pemakaian: python3 scripts/p3_uji_android.py docs/img   (API di localhost:8000, aplikasi sudah terpasang)
"""
import json
import re
import subprocess
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET

PKG = "id.unsri.musiwatch"
API = "http://localhost:8000/v1/sync"
IMG = sys.argv[1]


def adb(*a, biner=False):
    r = subprocess.run(["adb", *a], capture_output=True, timeout=120)
    return r.stdout if biner else r.stdout.decode(errors="replace")


def catat(teks):
    print(f"[{time.strftime('%H:%M:%S')}] {teks}", flush=True)


def layar():
    for _ in range(10):
        adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
        try:
            return list(ET.fromstring(adb("exec-out", "cat", "/sdcard/ui.xml")).iter("node"))
        except ET.ParseError:
            time.sleep(2)
    sys.exit("Tidak bisa membaca layar")


def ketuk(label, atribut="text"):
    for _ in range(15):
        for n in layar():
            if label.lower() in n.get(atribut, "").lower():
                x1, y1, x2, y2 = map(int, re.findall(r"\d+", n.get("bounds")))
                adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
                return
        time.sleep(1)
    gambar("gagal")
    sys.exit(f"Tidak ditemukan di layar: {label}")


def isi(nama, nilai):
    ketuk(nama, "content-desc")
    adb("shell", "input", "keyevent", "KEYCODE_MOVE_END", *["KEYCODE_DEL"] * 8)
    adb("shell", "input", "text", nilai)


def gambar(nama):
    with open(f"{IMG}/{nama}.png", "wb") as f:
        f.write(adb("exec-out", "screencap", "-p", biner=True))


def ringkasan():
    return next((n.get("text") for n in layar() if n.get("text", "").startswith("Total ")), "?")


def tunggu_ringkasan(potongan, batas=180):
    t = time.time()
    while time.time() - t < batas:
        r = ringkasan()
        if potongan in r:
            return r
        time.sleep(2)
    gambar("gagal")
    sys.exit(f"Ringkasan tidak memuat '{potongan}': {ringkasan()}")


def pesawat(nyala):
    adb("shell", "cmd", "connectivity", "airplane-mode", "enable" if nyala else "disable")
    time.sleep(4)
    catat(f"mode pesawat: {adb('shell', 'cmd', 'connectivity', 'airplane-mode').strip()}")


def pull(since=0):
    return json.load(urllib.request.urlopen(f"{API}/pull?since={since}&limit=500"))


def push(perubahan):
    req = urllib.request.Request(f"{API}/push", json.dumps({"changes": [perubahan]}).encode(),
                                 {"content-type": "application/json"})
    return json.load(urllib.request.urlopen(req))


def buka():
    adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity")
    time.sleep(2)
    # setelah proses dimatikan, Android membuka lagi layar terakhir; tekan tombol hanya bila masih di layar utama
    if not any(n.get("content-desc") == "input-ph" for n in layar()):
        ketuk("Pengukuran lapangan")
        time.sleep(2)


awal = pull()["next_cursor"]
catat(f"cursor server sebelum uji: {awal}")
pesawat(True)
buka()
DATA = [("7.1", "12"), ("7.3", "15"), ("6.8", "22"), ("6.5", "31"), ("7.0", "18")]
for ph, ntu in DATA:
    isi("input-ph", ph)
    isi("input-ntu", ntu)
    ketuk("Simpan pengukuran")
    time.sleep(1)
adb("shell", "input", "keyevent", "KEYCODE_ESCAPE")
catat("di aplikasi (offline): " + tunggu_ringkasan("menunggu 5"))
gambar("p3_offline")
catat(f"baris baru di server selama offline: {len(pull(awal)['changes'])}")

adb("shell", "input", "keyevent", "KEYCODE_HOME")
time.sleep(3)
adb("shell", "am", "kill", PKG)
time.sleep(2)
catat(f"aplikasi ditutup, pid: '{adb('shell', 'pidof', PKG).strip()}' (kosong = proses mati)")

t0 = time.time()
pesawat(False)
while len(pull(awal)["changes"]) < 5:
    if time.time() - t0 > 600:
        catat(adb("shell", "dumpsys", "jobscheduler", PKG)[-3000:])
        sys.exit("GAGAL: data tidak sampai dalam 10 menit")
    time.sleep(1)
catat(f"5 pengukuran sampai di server {time.time() - t0:.0f} detik setelah mode pesawat dimatikan, aplikasi tidak dibuka")
time.sleep(20)
baris = pull(awal)["changes"]
catat(f"pull: {len(baris)} baris, id unik {len({b['id'] for b in baris})}")
for b in baris:
    print(f"    change_seq={b['change_seq']} id={b['id'][:8]} ph={b['ph']} ntu={b['turbidity_ntu']} version={b['version']}")
buka()
catat("di aplikasi (online): " + tunggu_ringkasan("tersinkron 5"))
gambar("p3_tersinkron")

catat("--- uji konflik: baris yang sama diubah di server dan di ponsel yang offline")
target = next(b for b in baris if float(b["ph"]) == 6.5)
pesawat(True)
ubah = {k: target[k] for k in ("id", "station_id", "officer_id", "turbidity_ntu", "measured_at")}
catat("petugas lain mengubah pH menjadi 6.2 di server: " + json.dumps(push({**ubah, "ph": 6.2, "base_version": target["version"]})))
ketuk("pH 6.5")
isi("input-ph", "6.9")
ketuk("Simpan koreksi")
time.sleep(1)
adb("shell", "input", "keyevent", "KEYCODE_ESCAPE")
catat("di aplikasi (offline, pH dikoreksi menjadi 6.9): " + tunggu_ringkasan("menunggu 1"))
pesawat(False)
catat("setelah online: " + tunggu_ringkasan("konflik 1", 300))
gambar("p3_konflik")
akhir = next(b for b in pull(awal)["changes"] if b["id"] == target["id"])
catat(f"di server tetap ph={akhir['ph']} version={akhir['version']} (tidak tertimpa)")
