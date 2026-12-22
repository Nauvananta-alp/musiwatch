#!/usr/bin/env bash
# Batasi jaringan ke API (port 8000, loopback) agar setara profil seluler emulator Android.
# Dipakai karena -netdelay/-netspeed pada emulator 37.x tidak memperlambat koneksi.
# Pemakaian: sudo scripts/profil_jaringan.sh full|hsdpa|edge     (full = tanpa batas)
set -euo pipefail
case "${1:?profil}" in
  full)  tc qdisc del dev lo root 2>/dev/null || true; exit 0 ;;
  hsdpa) DELAY="117ms 82ms"; UP=5760kbit; DOWN=13980kbit ;;      # umts: jeda 35-200 ms; hsdpa: 5,76/13,98 Mbps
  edge)  DELAY="240ms 160ms"; UP=474kbit; DOWN=474kbit ;;        # edge: jeda 80-400 ms; 473,6 kbps
  *) echo "profil tidak dikenal: $1" >&2; exit 1 ;;
esac
tc qdisc del dev lo root 2>/dev/null || true
tc qdisc add dev lo root handle 1: prio bands 5 priomap 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0
tc qdisc add dev lo parent 1:4 handle 40: netem delay $DELAY rate $UP      # ke server
tc qdisc add dev lo parent 1:5 handle 50: netem rate $DOWN                 # dari server
tc filter add dev lo parent 1: protocol ip u32 match ip protocol 6 0xff match ip dport 8000 0xffff flowid 1:4
tc filter add dev lo parent 1: protocol ip u32 match ip protocol 6 0xff match ip sport 8000 0xffff flowid 1:5
