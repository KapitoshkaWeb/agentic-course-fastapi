#!/bin/bash
# init-firewall.sh - default-deny outbound + minimal whitelist для Claude Code container.
# Запускається при старті контейнера (command у docker-compose.yml) і ще раз у postStartCommand devcontainer.
# Потребує capabilities NET_ADMIN і NET_RAW (cap_add у Docker Compose або runArgs у devcontainer).
#
# Захист:
# - IPv4 (iptables) і IPv6 (ip6tables) обидва default-deny на OUTPUT
# - DNS обмежений до nameserver з /etc/resolv.conf (захист від DNS rebinding через arbitrary resolver)
# - Self-validation у кінці перевіряє що whitelist працює і default-deny не зламано

set -euo pipefail

# Два запуски одночасно (command і postStartCommand) не мають заважати один одному
exec 9>/run/init-firewall.lock
flock 9

# 1. Скинути попередні правила, поставити default policy на IPv4 і IPv6
iptables -F OUTPUT
iptables -F INPUT
iptables -P OUTPUT DROP
iptables -P INPUT DROP
iptables -P FORWARD DROP

ip6tables -F OUTPUT
ip6tables -F INPUT
ip6tables -P OUTPUT DROP
ip6tables -P INPUT DROP
ip6tables -P FORWARD DROP

# 2. Loopback завжди дозволений
iptables  -A INPUT  -i lo -j ACCEPT
iptables  -A OUTPUT -o lo -j ACCEPT
ip6tables -A INPUT  -i lo -j ACCEPT
ip6tables -A OUTPUT -o lo -j ACCEPT

# 3. Уже встановлені з'єднання - ACCEPT
iptables  -A INPUT  -m state --state ESTABLISHED,RELATED -j ACCEPT
iptables  -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
ip6tables -A INPUT  -m state --state ESTABLISHED,RELATED -j ACCEPT
ip6tables -A OUTPUT -m state --state ESTABLISHED,RELATED -j ACCEPT

# 4. DNS обмежений до nameserver з /etc/resolv.conf (а не всі сервери на 53/udp).
#    Це захист від обходу whitelist через підставу довільного DNS-резолвера.
DNS_SERVERS=$(awk '/^nameserver / {print $2}' /etc/resolv.conf | sort -u)
if [ -z "$DNS_SERVERS" ]; then
  echo "WARN: /etc/resolv.conf без nameserver - використовую 127.0.0.11 (Docker embedded DNS)"
  DNS_SERVERS="127.0.0.11"
fi
for dns in $DNS_SERVERS; do
  if [[ "$dns" == *:* ]]; then
    ip6tables -A OUTPUT -p udp -d "$dns" --dport 53 -j ACCEPT
    ip6tables -A OUTPUT -p tcp -d "$dns" --dport 53 -j ACCEPT
  else
    iptables  -A OUTPUT -p udp -d "$dns" --dport 53 -j ACCEPT
    iptables  -A OUTPUT -p tcp -d "$dns" --dport 53 -j ACCEPT
  fi
done

# 5. Whitelist через ipset (динамічне резолювання доменів у IP)
ipset destroy claude-allowed   2>/dev/null || true
ipset destroy claude-allowed-6 2>/dev/null || true
ipset create  claude-allowed   hash:net family inet  hashsize 1024 maxelem 65536
ipset create  claude-allowed-6 hash:net family inet6 hashsize 1024 maxelem 65536

# GitHub тут НЕМАЄ навмисно: з контейнера неможливі ні push, ні fetch. Вони лише з Windows.
# Список має збігатися з sandbox.network.allowedDomains у .claude/settings.json (make verify).
ALLOWED_DOMAINS=(
  "api.anthropic.com"
  "statsig.anthropic.com"
  "sentry.io"
  "claude.ai"
  "platform.claude.com"
  "downloads.claude.ai"
  "pypi.org"
  "files.pythonhosted.org"
)

for domain in "${ALLOWED_DOMAINS[@]}"; do
  # IPv4 (A records)
  ips4=$(getent ahostsv4 "$domain" 2>/dev/null | awk '/STREAM/ {print $1}' | sort -u || true)
  for ip in $ips4; do
    ipset add claude-allowed "$ip" 2>/dev/null || true
  done
  # IPv6 (AAAA records) - якщо є
  ips6=$(getent ahostsv6 "$domain" 2>/dev/null | awk '/STREAM/ {print $1}' | sort -u || true)
  for ip in $ips6; do
    ipset add claude-allowed-6 "$ip" 2>/dev/null || true
  done
  if [ -z "$ips4" ] && [ -z "$ips6" ]; then
    echo "WARN: не вдалось зрезолвити $domain - пропускаємо"
  fi
done

# 6. ACCEPT для всіх IP/CIDR з whitelist на портах 80/443 (IPv4 і IPv6)
iptables  -A OUTPUT -p tcp -m set --match-set claude-allowed   dst --dport 443 -j ACCEPT
iptables  -A OUTPUT -p tcp -m set --match-set claude-allowed   dst --dport 80  -j ACCEPT
ip6tables -A OUTPUT -p tcp -m set --match-set claude-allowed-6 dst --dport 443 -j ACCEPT
ip6tables -A OUTPUT -p tcp -m set --match-set claude-allowed-6 dst --dport 80  -j ACCEPT

# 7. Self-validation
echo "=== Firewall self-validation ==="

# Без -f: будь-яка відповідь HTTP (навіть 404) означає, що з'єднання є.
if curl -sS --max-time 10 https://api.anthropic.com -o /dev/null; then
  echo "OK: api.anthropic.com доступний"
else
  echo "FAIL: api.anthropic.com недоступний - whitelist зламаний"
  exit 1
fi

if curl -sS --max-time 5 https://github.com -o /dev/null 2>&1; then
  echo "FAIL: github.com доступний - push з контейнера не заблокований"
  exit 1
else
  echo "OK: github.com заблокований (push лише з Windows)"
fi

# example.com має fail. Перевіряємо що НІ IPv4 НІ IPv6 не пройде.
if curl -fsS --max-time 5 https://example.com -o /dev/null 2>&1; then
  echo "FAIL: example.com має бути заблокований - default-deny зламаний"
  exit 1
else
  echo "OK: example.com заблокований (як і має бути)"
fi

# IPv6 sanity check - якщо ipv6.google.com резолвиться, спроба коннекту має fail
if getent ahostsv6 ipv6.google.com >/dev/null 2>&1; then
  if curl -6 -fsS --max-time 5 https://ipv6.google.com -o /dev/null 2>&1; then
    echo "FAIL: ipv6.google.com доступний по IPv6 - ip6tables default-deny зламаний"
    exit 1
  else
    echo "OK: IPv6 default-deny працює"
  fi
fi

echo "=== Firewall ready ==="
