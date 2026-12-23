#!/usr/bin/env bash
# Выполняется один раз при создании контейнера (postCreateCommand или make up).
set -u
cd /workspace || exit 1

# Дождаться файрвола, иначе pip может попасть на момент его настройки
sudo /usr/local/bin/init-firewall.sh || exit 1

pip install -q --disable-pip-version-check -e '.[dev]' || { echo "FAIL: зависимости Python не установились"; exit 1; }

# Личные настройки (~/.claude, том). Свои значения не перетираются.
dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; mkdir -p "$dir"
f="$dir/settings.json"; [ -s "$f" ] || echo '{}' > "$f"
if jq '{"$schema":"https://json.schemastore.org/claude-code-settings.json","autoUpdatesChannel":"stable","statusLine":{"type":"command","command":"bash /workspace/.devcontainer/statusline.sh"}} + .' "$f" > "$f.tmp"; then
  mv "$f.tmp" "$f"; echo "OK: $f"
else
  rm -f "$f.tmp"; echo "WARN: $f не разобрался как JSON, не трогаю"
fi

# Ctrl+E: открыть промпт во вкладке VS Code
kb="$dir/keybindings.json"
if [ ! -s "$kb" ]; then
  echo '{"bindings":[{"context":"Chat","bindings":{"ctrl+e":"chat:externalEditor"}}]}' | jq . > "$kb"; echo "OK: $kb"
fi
