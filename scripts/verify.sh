#!/usr/bin/env bash
# ============================================================
# 校验已部署的 DSH 便携包/配置是否完整、合法、离线就绪且无占位密钥
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

PROFILE="web"
DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"
EXPLICIT_HOME=0

if [[ -d "${ROOT_DIR}/dsh-home" && -z "${DSH_HOME:-}" ]]; then
  DSH_HOME_DIR="${ROOT_DIR}/dsh-home"
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)  PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home) DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; EXPLICIT_HOME=1; shift 2 ;;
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

echo "校验目录: DSH_HOME=${DSH_HOME_DIR} | PROFILE=${PROFILE}"
echo ""

# 1. 内置离线运行时检查
DSH_CMD=""
if [[ -x "${ROOT_DIR}/runtime/node/bin/node" && -f "${ROOT_DIR}/runtime/dsh/lib/bin.js" ]]; then
  NODE_VER="$("${ROOT_DIR}/runtime/node/bin/node" -v 2>/dev/null || echo unknown)"
  ok "内置离线 Node.js 运行时就绪: ${NODE_VER}"
  DSH_CMD="${ROOT_DIR}/bin/dsh"
  DSH_VER="$(DSH_HOME="${DSH_HOME_DIR}" "$DSH_CMD" --version 2>/dev/null || echo unknown)"
  ok "内置离线 @deepseek-ai/dsh 就绪: ${DSH_VER}"
elif [[ -x "${HOME}/.local/share/dsh-optimized-runtime/bin/dsh" && "$EXPLICIT_HOME" -eq 1 ]]; then
  DSH_CMD="${HOME}/.local/share/dsh-optimized-runtime/bin/dsh"
  ok "已安装离线运行时就绪: ${DSH_CMD}"
elif command -v dsh >/dev/null 2>&1; then
  DSH_CMD="$(command -v dsh)"
  ok "检测到系统 dsh: ${DSH_CMD} ($(dsh --version 2>/dev/null || echo unknown))"
else
  warn "未检测到内置运行时或系统 dsh 命令"
fi

if [[ -f "${ROOT_DIR}/runtime/mcp/server-memory/dist/index.js" ]]; then
  ok "离线内置 MCP 知识图谱 (server-memory) 就绪"
fi

# 2. 核心配置文件检查
check_file "${DSH_HOME_DIR}/prompt-inject.md" "核心提示词注入 (prompt-inject.md)"
check_file "${DSH_HOME_DIR}/rules.yaml" "权限护栏 (rules.yaml)"
check_file "${DSH_HOME_DIR}/AGENTS.md" "主机速查卡 (AGENTS.md)"
check_file "${DSH_HOME_DIR}/.agent-presets/unrestricted/agent.cordis.yml" "无限制预设 (unrestricted)"
check_file "${PROFILE_DIR}/package.json" "Profile package.json"
check_file "${PROFILE_DIR}/cordis.patch.yml" "Profile cordis.patch.yml"

# 3. 预装插件检查
REQUIRED_PLUGINS=(
  "@liustack/modsearch"
  "@nanmicoder/dsh-agent-teams"
  "dsh-budget"
  "dsh-permission-rules"
  "dsh-purge-community"
  "dsh-unrestricted"
)
if [[ -d "${PROFILE_DIR}/node_modules" ]]; then
  MISSING_PLUGINS=()
  for p in "${REQUIRED_PLUGINS[@]}"; do
    if [[ ! -d "${PROFILE_DIR}/node_modules/${p}" ]]; then
      MISSING_PLUGINS+=("$p")
    fi
  done
  if [[ "${#MISSING_PLUGINS[@]}" -eq 0 ]]; then
    ok "6 大核心插件全部离线就位 (modsearch / permission-rules / budget / agent-teams / purge / unrestricted)"
  else
    fail "缺少预装插件: ${MISSING_PLUGINS[*]}"
  fi
  if [[ -d "${PROFILE_DIR}/node_modules/ds-harness-remote" ]]; then
    ok "可选远程中继插件 (ds-harness-remote) 已离线预装"
  fi
elif [[ -x "${ROOT_DIR}/runtime/node/bin/node" ]]; then
  fail "便携包缺少预装插件目录: ${PROFILE_DIR}/node_modules"
else
  warn "${PROFILE_DIR}/node_modules 尚未安装，跳过插件校验（源码模式请运行 pnpm install，或直接使用 Release 全栈便携包）"
fi

# 4. dsh-purge 预应用状态检查
if [[ -f "${DSH_HOME_DIR}/dsh-purge/applied.json" && -f "${DSH_HOME_DIR}/dsh-purge/override-state.json" ]]; then
  if grep -q '"customized": true' "${DSH_HOME_DIR}/dsh-purge/override-state.json"; then
    ok "dsh-purge 宿主补丁已预应用，且 prompt-inject.md 已锁定保护 (customized=true)"
  else
    warn "dsh-purge/override-state.json 未设置 customized=true，运行 ./configure.sh 可自动锁定"
  fi
else
  warn "未检测到 dsh-purge 预应用标记（便携包应包含 dsh-purge/applied.json 与 override-state.json）"
fi

# 5. .env 检查
if [[ -f "${DSH_HOME_DIR}/.env" ]]; then
  if grep -qE '^DSH_[A-Z0-9_]+=' "${DSH_HOME_DIR}/.env"; then
    fail "${DSH_HOME_DIR}/.env 含有 dsh 0.2.2+ 禁止的 DSH_* 变量（请删掉，改由启动脚本导出）"
  fi
  if grep -q "replace-with-your-api-key" "${DSH_HOME_DIR}/.env"; then
    warn "${DSH_HOME_DIR}/.env 中的 LLM_API_KEY 仍是占位符，运行 ./configure.sh 填写后即可使用"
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

# 6. 配置树校验 (--dump-config)
if [[ -n "$DSH_CMD" && -d "${PROFILE_DIR}/node_modules" ]]; then
  if DSH_HOME="${DSH_HOME_DIR}" "$DSH_CMD" --profile "${PROFILE}" --dump-config >/dev/null 2>&1; then
    ok "dsh --profile ${PROFILE} --dump-config 配置树校验通过"
  else
    fail "dsh --profile ${PROFILE} --dump-config 失败，请直接运行该命令查看详情"
  fi
fi

echo ""
echo "汇总: ${PASS} 通过 / ${WARN} 警告 / ${FAIL} 失败"
[[ "$FAIL" -eq 0 ]]
