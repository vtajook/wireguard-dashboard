#!/usr/bin/env bash
# WireGuard over fake-TCP (phantun) between an Iran relay and its foreign
# relay, inside an existing GRE tunnel. WireGuard, the panel and the client
# configs stay unchanged; only the Iran <-> foreign hop carries TCP-looking
# packets instead of UDP (UDP / WireGuard inside GRE was being throttled).
#
#   foreign relay (e.g. Turkey):  bash phantun-relay.sh server [WG_SERVER_IP]
#   Iran relay:                   bash phantun-relay.sh client
#   WireGuard server (panel):     bash phantun-relay.sh mss
#   any side, check:              bash phantun-relay.sh status
#   any side, undo everything:    bash phantun-relay.sh uninstall
#
# Ports: UDP 51820..51825 (WireGuard)  <->  TCP 4560..4565 (phantun).
# Client: the Iran relay must currently DNAT UDP 5182x to WG_SERVER_IP and
# route WG_SERVER_IP through the GRE tunnel (ip route ... via <gre peer>).
set -uo pipefail

MODE="${1:-}"
WG_IP="${2:-${WG_IP:-}}"
PORTS="${PORTS:-51820 51821 51822 51823 51824 51825}"
TCP_BASE=4560
DIR=/opt/phantun
STATE=$DIR/state.env
MSS="${MSS:-1220}"

say() { printf '\033[1;32m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!! %s\033[0m\n' "$*"; }
die() { printf '\033[1;31mXX %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root"

download() {
  mkdir -p "$DIR"
  if [ -x "$DIR/phantun_client" ] && [ -x "$DIR/phantun_server" ]; then return 0; fi
  apt-get install -y -qq unzip curl >/dev/null 2>&1 || true
  local base=https://github.com/dndx/phantun/releases/latest/download ok=0
  for a in phantun_x86_64-unknown-linux-musl.zip phantun_x86_64-unknown-linux-gnu.zip; do
    if curl -fsSL --max-time 120 -o "$DIR/p.zip" "$base/$a"; then ok=1; break; fi
  done
  [ "$ok" = 1 ] || die "could not download phantun from GitHub"
  (cd "$DIR" && unzip -o -q p.zip && chmod +x phantun_client phantun_server) || die "unzip failed"
  rm -f "$DIR/p.zip"
}

idx_of() { echo $(( $1 - 51820 )); }

# largest GRE inner MTU the path allows: 1476 if a 1500-byte DF ping passes
probe_mtu() {
  local remote="$1"
  if ping -M do -s 1472 -c 3 -W 2 "$remote" >/dev/null 2>&1; then echo 1476; else echo 0; fi
}

write_mtu_unit() {
  # $1 = lines "iface mtu"
  printf '%s\n' "$1" >"$DIR/mtu.list"
  cat >/etc/systemd/system/phantun-mtu.service <<EOF
[Unit]
Description=phantun: GRE MTU
After=network-online.target
Wants=network-online.target
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c 'sleep 5; while read i m; do [ -n "\$i" ] && ip link set "\$i" mtu "\$m" 2>/dev/null; done < $DIR/mtu.list; exit 0'
[Install]
WantedBy=multi-user.target
EOF
}

do_server() {
  [ -n "$WG_IP" ] || WG_IP=141.94.36.27
  download
  echo "net.ipv4.ip_forward=1" >/etc/sysctl.d/99-phantun.conf
  sysctl -qp /etc/sysctl.d/99-phantun.conf
  pkill -f "http.server 8099" 2>/dev/null || true
  # GRE MTU (only raised when the path really allows it)
  local lines="" g remote cur m
  for g in $(ip -o link show type gre 2>/dev/null | awk -F': ' '{print $2}' | cut -d@ -f1); do
    [ "$g" = gre0 ] && continue
    remote=$(ip -d link show "$g" | grep -oE 'remote [0-9.]+' | awk '{print $2}')
    [ -n "$remote" ] || continue
    cur=$(cat /sys/class/net/$g/mtu)
    m=$(probe_mtu "$remote")
    if [ "$m" != 0 ] && [ "$cur" -lt "$m" ]; then
      ip link set "$g" mtu "$m" && lines="$lines$g $m"$'\n'
      say "GRE $g ($remote): mtu $cur -> $m"
    else
      say "GRE $g ($remote): mtu stays $cur"
    fi
  done
  write_mtu_unit "$lines"
  local p i t
  for p in $PORTS; do
    i=$(idx_of "$p"); t=$((TCP_BASE + i))
    cat >/etc/systemd/system/phantun-$p.service <<EOF
[Unit]
Description=phantun server TCP $t -> UDP $WG_IP:$p
After=network-online.target phantun-mtu.service
Wants=network-online.target
[Service]
ExecStartPre=-/bin/sh -c 'iptables -t nat -C PREROUTING -s 10.0.0.0/8 -p tcp --dport $t -j DNAT --to-destination 10.201.$i.2 2>/dev/null || iptables -t nat -I PREROUTING -s 10.0.0.0/8 -p tcp --dport $t -j DNAT --to-destination 10.201.$i.2; iptables -C FORWARD -i phs$i -j ACCEPT 2>/dev/null || iptables -I FORWARD -i phs$i -j ACCEPT; iptables -C FORWARD -o phs$i -j ACCEPT 2>/dev/null || iptables -I FORWARD -o phs$i -j ACCEPT'
ExecStart=$DIR/phantun_server -4 --local $t --remote $WG_IP:$p --tun phs$i --tun-local 10.201.$i.1 --tun-peer 10.201.$i.2
Restart=always
RestartSec=2
LimitNOFILE=1048576
[Install]
WantedBy=multi-user.target
EOF
  done
  ufw allow from 10.0.0.0/8 >/dev/null 2>&1 || true
  echo "MODE=server" >"$STATE"; echo "WG_IP=$WG_IP" >>"$STATE"
  systemctl daemon-reload
  systemctl enable phantun-mtu >/dev/null 2>&1
  for p in $PORTS; do systemctl enable phantun-$p >/dev/null 2>&1; systemctl restart phantun-$p; done
  sleep 2
  do_status
  say "server ready. Now run on the Iran relay:  bash phantun-relay.sh client"
}

do_client() {
  download
  # GRE peer + device from the current route to the WireGuard server
  local wg_ip="$WG_IP"
  if [ -z "$wg_ip" ]; then
    wg_ip=$(iptables -t nat -S PREROUTING | grep -oE 'udp .*--dport 51820 .*--to-destination [0-9.]+' | grep -oE '[0-9.]+$' | head -1)
    [ -n "$wg_ip" ] || wg_ip=$(grep -oE '^WG_IP=.*' "$STATE" 2>/dev/null | cut -d= -f2)
  fi
  [ -n "$wg_ip" ] || die "WireGuard server IP not found (pass it: bash phantun-relay.sh client <IP>)"
  local r peer gdev
  r=$(ip route get "$wg_ip" 2>/dev/null | head -1)
  peer=$(echo "$r" | grep -oE 'via [0-9.]+' | awk '{print $2}')
  gdev=$(echo "$r" | grep -oE 'dev [^ ]+' | awk '{print $2}')
  [ -n "$peer" ] && [ -n "$gdev" ] || die "no GRE route to $wg_ip (expected: ip route ... via <gre peer> dev <gre>)"
  say "WireGuard server $wg_ip via GRE $gdev, foreign relay $peer"
  echo "net.ipv4.ip_forward=1" >/etc/sysctl.d/99-phantun.conf
  sysctl -qp /etc/sysctl.d/99-phantun.conf
  # GRE MTU
  local remote cur m lines=""
  remote=$(ip -d link show "$gdev" | grep -oE 'remote [0-9.]+' | awk '{print $2}')
  cur=$(cat /sys/class/net/$gdev/mtu)
  m=$(probe_mtu "$remote")
  if [ "$m" != 0 ] && [ "$cur" -lt "$m" ]; then
    ip link set "$gdev" mtu "$m" && lines="$gdev $m"
    [ -f /root/tun ] && sed -i "s/mtu $cur\b/mtu $m/" /root/tun
    say "GRE $gdev: mtu $cur -> $m"
  else
    say "GRE $gdev: mtu stays $cur"
  fi
  write_mtu_unit "$lines"
  # stop the plain UDP forward of these ports (the old way), keep the rest
  local p i t
  for p in $PORTS; do
    while iptables -t nat -D PREROUTING -i eth0 -p udp --dport "$p" -j DNAT --to-destination "$wg_ip:$p" 2>/dev/null; do :; done
    while iptables -t nat -D PREROUTING -p udp --dport "$p" -j DNAT --to-destination "$wg_ip:$p" 2>/dev/null; do :; done
  done
  if iptables -t nat -S PREROUTING | grep -qE -- "--dport 5182[0-9] .*--to-destination ${wg_ip//./\\.}:"; then
    warn "an old UDP forward rule for these ports is still there:"
    iptables -t nat -S PREROUTING | grep -E -- "--dport 5182[0-9] .*--to-destination ${wg_ip//./\\.}:"
  fi
  if [ -f /root/iptab ]; then
    cp -n /root/iptab /root/iptab.before-phantun 2>/dev/null || true
    sed -i -E "/PREROUTING .*-p udp --dport 5182[0-9] -j DNAT --to-destination ${wg_ip//./\\.}:/s/^/#phantun# /" /root/iptab
  fi
  for p in $PORTS; do
    i=$(idx_of "$p"); t=$((TCP_BASE + i))
    cat >/etc/systemd/system/phantun-$p.service <<EOF
[Unit]
Description=phantun client UDP $p -> TCP $peer:$t
After=network-online.target phantun-mtu.service
Wants=network-online.target
[Service]
ExecStartPre=-/bin/sh -c 'iptables -t nat -C POSTROUTING -s 10.200.$i.0/24 -o $gdev -j MASQUERADE 2>/dev/null || iptables -t nat -I POSTROUTING -s 10.200.$i.0/24 -o $gdev -j MASQUERADE; iptables -C FORWARD -i phc$i -j ACCEPT 2>/dev/null || iptables -I FORWARD -i phc$i -j ACCEPT; iptables -C FORWARD -o phc$i -j ACCEPT 2>/dev/null || iptables -I FORWARD -o phc$i -j ACCEPT'
ExecStart=$DIR/phantun_client -4 --local 0.0.0.0:$p --remote $peer:$t --tun phc$i --tun-local 10.200.$i.1 --tun-peer 10.200.$i.2
Restart=always
RestartSec=2
LimitNOFILE=1048576
[Install]
WantedBy=multi-user.target
EOF
  done
  ufw allow 51820:51825/udp >/dev/null 2>&1 || true
  { echo "MODE=client"; echo "WG_IP=$wg_ip"; echo "GDEV=$gdev"; } >"$STATE"
  systemctl daemon-reload
  systemctl enable phantun-mtu >/dev/null 2>&1
  for p in $PORTS; do systemctl enable phantun-$p >/dev/null 2>&1; systemctl restart phantun-$p; done
  # existing client flows were DNATed by conntrack; drop them so they reconnect through phantun
  apt-get install -y -qq conntrack >/dev/null 2>&1 || true
  for p in $PORTS; do conntrack -D -p udp --orig-port-dst "$p" >/dev/null 2>&1 || true; done
  sleep 2
  do_status
  say "client ready. WireGuard users now go through phantun (TCP) to $peer."
}

do_mss() {
  # On the WireGuard server: keep TCP inside the tunnel small enough for
  # GRE + phantun (client configs keep MTU 1420; no config change needed).
  cat >/etc/systemd/system/phantun-mss.service <<EOF
[Unit]
Description=TCP MSS clamp for WireGuard behind phantun
After=network-online.target
[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c 'for d in -i -o; do iptables -t mangle -C FORWARD \$d wg+ -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss $MSS 2>/dev/null || iptables -t mangle -I FORWARD \$d wg+ -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss $MSS; done'
ExecStop=/bin/sh -c 'for d in -i -o; do while iptables -t mangle -D FORWARD \$d wg+ -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --set-mss $MSS 2>/dev/null; do :; done; done'
[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable phantun-mss >/dev/null 2>&1
  systemctl restart phantun-mss
  iptables -t mangle -S FORWARD | grep TCPMSS
  say "MSS clamp $MSS active on wg+ (survives reboot)"
}

do_status() {
  local p
  for p in $PORTS; do
    printf '%s: %s\n' "phantun-$p" "$(systemctl is-active phantun-$p 2>/dev/null)"
  done
  ip -br addr 2>/dev/null | grep -E '^ph[cs][0-9]' || true
  for g in $(ip -o link show type gre 2>/dev/null | awk -F': ' '{print $2}' | cut -d@ -f1); do
    [ "$g" = gre0 ] || echo "GRE $g mtu $(cat /sys/class/net/$g/mtu)"
  done
  journalctl -u 'phantun-*' -n 6 --no-pager 2>/dev/null | tail -6
}

do_uninstall() {
  local mode="" wg_ip="" p i t
  [ -f "$STATE" ] && . "$STATE" 2>/dev/null && mode="$MODE" && wg_ip="$WG_IP"
  for p in $PORTS; do
    systemctl disable --now phantun-$p >/dev/null 2>&1
    rm -f /etc/systemd/system/phantun-$p.service
    i=$(idx_of "$p"); t=$((TCP_BASE + i))
    while iptables -t nat -D PREROUTING -s 10.0.0.0/8 -p tcp --dport $t -j DNAT --to-destination 10.201.$i.2 2>/dev/null; do :; done
    for c in phs$i phc$i; do
      while iptables -D FORWARD -i $c -j ACCEPT 2>/dev/null; do :; done
      while iptables -D FORWARD -o $c -j ACCEPT 2>/dev/null; do :; done
    done
  done
  for r in $(iptables -t nat -S POSTROUTING | grep -oE -- '-s 10\.200\.[0-9]+\.0/24 -o [^ ]+ -j MASQUERADE' | tr ' ' '#'); do
    eval "iptables -t nat -D POSTROUTING ${r//#/ }" 2>/dev/null || true
  done
  if [ "$mode" = client ] && [ -n "$wg_ip" ]; then
    for p in $PORTS; do
      iptables -t nat -C PREROUTING -i eth0 -p udp --dport $p -j DNAT --to-destination $wg_ip:$p 2>/dev/null \
        || iptables -t nat -A PREROUTING -i eth0 -p udp --dport $p -j DNAT --to-destination $wg_ip:$p
    done
    [ -f /root/iptab ] && sed -i 's/^#phantun# //' /root/iptab
    apt-get install -y -qq conntrack >/dev/null 2>&1 || true
    for p in $PORTS; do conntrack -D -p udp --orig-port-dst "$p" >/dev/null 2>&1 || true; done
    say "plain UDP forward of $PORTS restored"
  fi
  systemctl disable --now phantun-mss >/dev/null 2>&1; rm -f /etc/systemd/system/phantun-mss.service
  systemctl disable phantun-mtu >/dev/null 2>&1; rm -f /etc/systemd/system/phantun-mtu.service
  systemctl daemon-reload
  rm -f "$STATE"
  say "phantun removed (GRE MTU left as is)"
}

case "$MODE" in
  server) do_server ;;
  client) do_client ;;
  mss) do_mss ;;
  status) do_status ;;
  uninstall) do_uninstall ;;
  *) echo "usage: $0 server [WG_IP] | client [WG_IP] | mss | status | uninstall"; exit 1 ;;
esac
