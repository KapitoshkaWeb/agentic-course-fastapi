#!/bin/bash
# Git в контейнере: репозиторий и автор видны, push невозможен. Запускать внутри контейнера.
# Ничего не отправляет: используется только push --dry-run и ls-remote.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
ok()  { echo "OK: $1"; }
bad() { echo "FAIL: $1"; fail=1; }

v=$(claude --version 2>&1) && ok "claude --version: $v" || bad "claude --version: $v"
[ "$(id -u)" -ne 0 ] && ok "пользователь не root ($(id -un))" || bad "работа от root"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && ok "git видит репозиторий" || bad "git не видит репозиторий"
git var GIT_AUTHOR_IDENT >/dev/null 2>&1 && ok "автор коммитов задан" || bad "не заданы user.name и user.email"

# 1. Обычный push
if out=$(timeout 20 git push --dry-run origin HEAD 2>&1); then bad "git push прошёл"; else ok "git push отклонён: $(head -1 <<<"$out")"; fi
# 2. Логина GitHub в контейнере нет
cred=$(printf 'protocol=https\nhost=github.com\n\n' | GIT_ASKPASS=/bin/false timeout 10 git credential fill 2>/dev/null | grep -c '^password=.')
[ "$cred" -eq 0 ] && ok "логин GitHub в контейнер не передаётся" || bad "git получил пароль GitHub"
# 3. Обход настроек git: дальше стоит файрвол
if GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_COUNT=0 timeout 10 git ls-remote https://github.com/KapitoshkaWeb/agentic-course-fastapi.git >/dev/null 2>&1; then
  bad "GitHub доступен в обход настроек git"
else
  ok "GitHub недоступен и в обход настроек git"
fi
exit $fail
