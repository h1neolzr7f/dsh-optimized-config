#!/usr/bin/env bash
# ============================================================
# stamp-agents.sh — 把当前日期写进 $DSH_HOME/AGENTS.md 的哨兵行
# 原理：AGENTS.md 会被注入上下文，配合 cron / systemd timer 每日刷新一次，
#       让模型始终知道今天日期且不破坏系统提示词前缀缓存。
# ============================================================
set -euo pipefail

DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"
TARGET="${1:-${DSH_HOME_DIR}/AGENTS.md}"
MARK="<!-- DSH_DATE -->"
TODAY="$(date '+%Y-%m-%d %A')"
LINE="${MARK} 当前日期：${TODAY}（由 stamp-agents 自动刷新；精确时间请运行 \`date\`）"

if [[ ! -f "$TARGET" ]]; then
  echo "stamp-agents: 找不到 ${TARGET}" >&2
  exit 1
fi

TMP_FILE="${TARGET}.stamptmp"
if grep -qF "$MARK" "$TARGET"; then
  awk -v mark="$MARK" -v line="$LINE" '
    index($0, mark) > 0 { print line; next }
    { print }
  ' "$TARGET" > "$TMP_FILE"
  mv "$TMP_FILE" "$TARGET"
else
  printf '\n%s\n' "$LINE" >> "$TARGET"
fi

echo "stamp-agents: 已更新 -> ${LINE}"
