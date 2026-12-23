#!/bin/bash
# Сеть контейнера: разрешённое доступно, остальное (включая GitHub) нет. Запускать внутри контейнера.
set -uo pipefail
fail=0
policy=$(sudo -n iptables -L OUTPUT 2>/dev/null | head -1)
[[ "$policy" == *"policy DROP"* ]] && echo "OK: исходящий трафик закрыт по умолчанию" || { echo "FAIL: файрвол не включён ($policy)"; fail=1; }

open()   { if curl -sS --max-time 10 -o /dev/null "https://$1" 2>/dev/null; then echo "OK: $1 доступен"; else echo "FAIL: $1 недоступен"; fail=1; fi; }
closed() { if curl -sS --max-time 5 -o /dev/null "https://$1" 2>/dev/null; then echo "FAIL: $1 доступен"; fail=1; else echo "OK: $1 заблокирован"; fi; }
open api.anthropic.com
open pypi.org
closed example.com
closed github.com
closed api.github.com
exit $fail
