#!/usr/bin/env bash
# vpn-test.sh — запускать на КЛИЕНТЕ с включённым VPN
set -uo pipefail
SERVER="${1:?Укажи IP сервера: bash vpn-test.sh 1.2.3.4}"

bold() { printf '\n\033[1m%s\033[0m\n' "$1"; }
row()  { printf '  %-28s %s\n' "$1" "${2:-—}"; }

bold "1. БАЗОВАЯ ПРОВЕРКА (IP / DNS)"
IP=$(curl -fsS --max-time 6 https://api.ipify.org 2>/dev/null)
row "Внешний IPv4" "${IP:-не определился}"
if [ -n "${IP:-}" ]; then
  row "Страна" "$(curl -fsS --max-time 6 "https://ipapi.co/${IP}/country_name/" 2>/dev/null)"
  row "Провайдер" "$(curl -fsS --max-time 6 "https://ipapi.co/${IP}/org/" 2>/dev/null)"
fi

# DNS: какой резолвер видит Google
if command -v dig &>/dev/null; then
  RES=$(dig +short +time=3 +tries=1 -t TXT o-o.myaddr.l.google.com @ns1.google.com 2>/dev/null | tr -d '"' | head -1)
  row "Видимый DNS-резолвер" "${RES:-не определился}"
fi

bold "2. ПРОПУСКНАЯ СПОСОБНОСТЬ (iperf3)"
# На сервере ДОЛЖЕН быть запущен: iperf3 -s -D
row "TCP Upload (4 потока)" "$(iperf3 -c "$SERVER" -t 15 -P 4 -J 2>/dev/null | jq -r '.end.sum_sent.bits_per_second/1e6 | floor | "\(.) Mbit/s"')"
row "TCP Download (4 потока)" "$(iperf3 -c "$SERVER" -t 15 -P 4 -R -J 2>/dev/null | jq -r '.end.sum_received.bits_per_second/1e6 | floor | "\(.) Mbit/s"')"
row "UDP 100M (потери)" "$(iperf3 -c "$SERVER" -u -b 100M -t 10 -J 2>/dev/null | jq -r '.end.sum.lost_percent // "N/A" | "\(.) %"')"

bold "3. ЗАДЕРЖКА ПОД НАГРУЗКОЙ"
# Запускаем iperf в фоне, одновременно пингуем
iperf3 -c "$SERVER" -t 12 -P 4 &>/dev/null &
IPERF_PID=$!
sleep 2
PING_OUT=$(ping -c 8 -i 0.5 "$SERVER" 2>/dev/null | tail -2 | head -1)
kill $IPERF_PID 2>/dev/null
row "Ping под нагрузкой" "$PING_OUT"

bold "4. НАГРУЗКА НА СЕРВЕРЕ (запусти вручную на сервере)"
echo "  Во время теста пропускной способности на сервере выполни:"
echo "    pidstat -u -r -p \$(pgrep -f 'awg|amnezia' | head -1) 1 10"
echo "  Это покажет %CPU и RSS процесса AmneziaWG."
