#!/usr/bin/env python3
"""Uji P4a di emulator: login salah, login benar lewat TLS, penyimpanan token, wilayah lain ditolak, dan
sesi yang ditolak server (kunci JWT diganti) tanpa kehilangan data offline.

Prasyarat: emulator (image google_apis, bisa adb root), CA mkcert terpasang, aplikasi terpasang,
stack Compose P4a berjalan. Jalankan dari akar repositori: python3 scripts/p4a_uji_android.py
"""
import subprocess
import time
from emu import PKG, ada, adb, catat, gagal, gambar, isi, ketuk, pesawat, tunggu, tutup_papan_ketik


def sh(cmd):
    subprocess.run(cmd, shell=True, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def login(sandi):
    isi("input-nama", "petugas.ib")
    isi("input-sandi", sandi)
    tutup_papan_ketik()
    ketuk("Masuk sekarang")


def simpan(stasiun, ph):
    isi("input-stasiun", stasiun)
    isi("input-ph", ph)
    ketuk("Simpan pengukuran")
    time.sleep(1)
    tutup_papan_ketik()


adb("logcat", "-c")
adb("shell", "am", "start", "-W", "-n", f"{PKG}/.MainActivity")
time.sleep(3)
ketuk("Masuk / ganti akun")
time.sleep(2)
login("salah")
catat("login dengan kata sandi salah: " + tunggu("salah"))
gambar("p4a_login_salah")
login("musiwatch-lab-1")
time.sleep(5)
if ada("Masuk sekarang"):
    gagal("Login benar tidak menutup layar masuk")
catat("login petugas.ib lewat https://10.0.2.2:8443 berhasil")

ketuk("Pengukuran lapangan")
time.sleep(2)
simpan("S-001", "7.2")
catat("S-001 (wilayah sendiri): " + tunggu("tersinkron 1"))
simpan("S-002", "7.5")
catat("S-002 (wilayah lain): " + tunggu("ditolak").replace("\n", " "))
gambar("p4a_wilayah")

catat("--- penyimpanan token")
prefs = adb("shell", "cat", f"/data/data/{PKG}/shared_prefs/auth.xml")
nilai = prefs.split('name="access_token">')[1].split("<")[0]
catat(f"isi shared_prefs/auth.xml: {nilai[:24]}... ({len(nilai)} karakter)")
catat(f"berisi JWT polos (diawali 'eyJ')? {'eyJ' in prefs}")
log = adb("logcat", "-d")
catat(f"baris logcat yang memuat 'eyJ' atau 'Bearer': {sum('eyJhbGci' in b or 'Bearer ' in b for b in log.splitlines())}")

catat("--- sesi ditolak server saat ada data offline")
pesawat(True)
simpan("S-003", "6.9")
simpan("S-005", "7.0")
catat("offline: " + tunggu("menunggu 2"))
sh("rm -f deploy/secrets/*.pem; scripts/gen_keys.sh; docker compose -f deploy/docker-compose.yml restart api")
time.sleep(8)
catat("kunci JWT server diganti, token lama tidak berlaku lagi")
pesawat(False)
catat("tombol di aplikasi: " + tunggu("Sesi berakhir"))
catat("outbox tetap ada: " + tunggu("menunggu 2"))
gambar("p4a_sesi_berakhir")
ketuk("Sesi berakhir")
time.sleep(2)
login("musiwatch-lab-1")
catat("setelah masuk lagi: " + tunggu("tersinkron 3"))
gambar("p4a_masuk_lagi")
