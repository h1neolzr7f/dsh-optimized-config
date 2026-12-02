#!/usr/bin/env bash
# ============================================================
# 校验已部署的 DSH 配置是否完整、合法且无占位密钥
# ============================================================
set -euo pipefail

PROFILE="web"
DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)  PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home) DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; shift 2 ;;
    -h|--help)
      echo "用法: $0 [--profile <name>] [--dsh-home <dir>]"
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

PROFILE_DIR="${DSH_HOME_DIR}/profiles/${PROFILE}"
PASS=0
WARN=0
FAIL=0

ok()   { printf '\033[1;32m[OK]\033[0m   %s\n' "$*"; PASS=$((PASS + 1)); }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; WARN=$((WARN + 1)); }
fail() { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*"; FAIL=$((FAIL + 1)); }

check_file() {
  local path="$1"
  local label="$2"
  if [[ -s "$path" ]]; then
    ok "${label}: ${path}"
  else
    fail "缺失或为空: ${label} (${path})"
  fi
}

check_file "${DSH_HOME_DIR}/prompt-inject.md" "核心提示词注入 (prompt-inject.md)"
check_file "${DSH_HOME_DIR}/rules.yaml" "权限护栏 (rules.yaml)"
check_file "${DSH_HOME_DIR}/AGENTS.md" "主机速查卡 (AGENTS.md)"
check_file "${DSH_HOME_DIR}/.agent-presets/unrestricted/agent.cordis.yml" "无限制预设 (unrestricted)"
check_file "${PROFILE_DIR}/package.json" "Profile package.json"
check_file "${PROFILE_DIR}/cordis.patch.yml" "Profile cordis.patch.yml"

if [[ -f "${DSH_HOME_DIR}/.env" ]]; then
  if grep -q "replace-with-your-api-key" "${DSH_HOME_DIR}/.env"; then
    warn "${DSH_HOME_DIR}/.env 中的 LLM_API_KEY 仍是占位符，启动前请替换"
  else
    ok ".env 已配置非占位 API Key"
  fi
  PERM="$(stat -c '%a' "${DSH_HOME_DIR}/.env" 2>/dev/null || stat -f '%Lp' "${DSH_HOME_DIR}/.env" 2>/dev/null || echo unknown)"
  if [[ "$PERM" == "600" ]]; then
    ok ".env 文件权限安全 (600)"
  else
    warn ".env 权限为 ${PERM}，建议执行: chmod 600 \"${DSH_HOME_DIR}/.env\""
  fi
else
  fail "缺失 ${DSH_HOME_DIR}/.env"
fi

if command -v dsh >/dev/null 2>&1; then
  if [[ -d "${PROFILE_DIR}/node_modules" ]]; then
    if DSH_HOME="${DSH_HOME_DIR}" dsh --profile "${PROFILE}" --dump-config >/dev/null 2>&1; then
      ok "dsh --profile ${PROFILE} --dump-config 校验通过"
    else
      fail "dsh --profile ${PROFILE} --dump-config 失败，请直接运行该命令查看详情"
    fi
  else
    warn "${PROFILE_DIR}/node_modules 尚未安装，跳过 --dump-config（请运行 pnpm install）"
  fi
else
  warn "未检测到 dsh 命令，跳过 --dump-config"
fi

echo ""
echo "汇总: ${PASS} 通过 / ${WARN} 警告 / ${FAIL} 失败"
[[ "$FAIL" -eq 0 ]]
