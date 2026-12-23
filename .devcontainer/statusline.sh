#!/usr/bin/env bash
# Статусная строка Claude Code:  путь │ git-ветка │ модель · effort │ полоска контекста, % · токены │ время сессии
# Подключается в ~/.claude/settings.json: "statusLine": {"type":"command","command":"bash /workspace/.devcontainer/statusline.sh"}
input=$(cat)
# Последний JSON от Claude Code — для отладки: jq . /tmp/claude-statusline-input.json
printf '%s' "$input" > /tmp/claude-statusline-input.json 2>/dev/null

IFS=$'\x1f' read -r dir model pct size used dur effort < <(jq -r '[
  (.workspace.current_dir // .cwd // ""),
  (.model.display_name // .model.id // "?"),
  (.context_window.used_percentage // ""),
  (.context_window.context_window_size // 0),
  ((.context_window.current_usage // {}) | ((.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0))),
  (.cost.total_duration_ms // 0),
  ((if (.effort | type) == "object" then (.effort.level // .effort.name) else .effort end)
     // .effort_level // .model.effort // "")
] | map(tostring) | join("\u001f")' <<<"$input")

sep='\033[2m │ \033[0m'

# Git-ветка папки (или короткий хеш, если HEAD отсоединён). Без признака «есть изменения»:
# git status на смонтированной с Windows папке идёт ~9 с. timeout 1 — страховка от подвисания.
branch=""
if [[ -n "$dir" ]] && timeout 1 git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(timeout 1 git -C "$dir" branch --show-current 2>/dev/null)
  [[ -z "$branch" ]] && branch=$(timeout 1 git -C "$dir" rev-parse --short HEAD 2>/dev/null)
fi
gitpart=""; [[ -n "$branch" ]] && gitpart="${sep}\033[32m⎇ ${branch}\033[0m"

# Путь: полный; $HOME -> ~. Сокращённый вид (/w/m/3/3.1-install) — STATUSLINE_SHORT_PATH=1
[[ "$dir" == "$HOME"* ]] && dir="~${dir#"$HOME"}"
short=$dir
if [[ "${STATUSLINE_SHORT_PATH:-0}" == 1 ]]; then
  IFS=/ read -ra parts <<<"$dir"
  short=""
  for i in "${!parts[@]}"; do
    p=${parts[$i]}
    if (( i < ${#parts[@]} - 1 )) && [[ -n "$p" && "$p" != "~" ]]; then p=${p:0:1}; fi
    short+="$p"; (( i < ${#parts[@]} - 1 )) && short+="/"
  done
fi

# Effort: из JSON строки, иначе CLAUDE_CODE_EFFORT_LEVEL, иначе effortLevel из settings.json
if [[ -z "$effort" ]]; then effort=${CLAUDE_CODE_EFFORT_LEVEL:-}; fi
if [[ -z "$effort" ]]; then
  effort=$(jq -r '.effortLevel // empty' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json" 2>/dev/null)
fi
case "$effort" in
  low) ei="○" ;; medium) ei="◐" ;; high) ei="●" ;; xhigh|max) ei="◉" ;; *) ei="" ;;
esac
eff=""; [[ -n "$effort" ]] && eff=" \033[2m·\033[0m \033[35m${ei:+$ei }${effort}\033[0m"

# Заполненность контекста, %
if [[ -z "$pct" && "$size" -gt 0 ]]; then pct=$(( used * 100 / size )); fi
pct=${pct%%.*}; pct=${pct:-0}
# Токены в контексте: 950, 46k, 1.2M
if [[ "$used" -eq 0 && "$size" -gt 0 ]]; then used=$(( pct * size / 100 )); fi
if   (( used >= 1000000 )); then tok="$(( used / 1000000 )).$(( used % 1000000 / 100000 ))M"
elif (( used >= 1000 ));    then tok="$(( used / 1000 ))k"
else tok="$used"; fi
width=10; filled=$(( (pct * width + 50) / 100 )); (( filled > width )) && filled=$width
bar=""
for ((i = 0; i < width; i++)); do (( i < filled )) && bar+="█" || bar+="░"; done
if   (( pct >= 80 )); then bc='\033[31m'
elif (( pct >= 50 )); then bc='\033[33m'
else bc='\033[32m'; fi

# Длительность сессии
s=$(( dur / 1000 ))
if   (( s >= 3600 )); then t="$(( s / 3600 ))h$(( s % 3600 / 60 ))m"
elif (( s >= 60 ));   then t="$(( s / 60 ))m"
else t="${s}s"; fi

printf "\033[1m%s\033[0m${gitpart}${sep}\033[36m%s\033[0m${eff}${sep}${bc}%s\033[0m \033[2m%s%% · %s\033[0m${sep}\033[2m%s\033[0m" \
  "$short" "$model" "$bar" "$pct" "$tok" "$t"
