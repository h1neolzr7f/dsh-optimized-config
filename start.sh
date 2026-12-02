#!/usr/bin/env bash
# ============================================================
# start.sh — 一键启动便携版 DeepSeek Harness（零外部依赖）
# 启动前自动将 api.env (.env) 中的网关 / 模型配置同步进 cordis.patch.yml
# ============================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
if [[ -d "${ROOT_DIR}/dsh-home" ]]; then
  DEFAULT_DSH_HOME="${ROOT_DIR}/dsh-home"
fi

DSH_HOME_DIR="$DEFAULT_DSH_HOME"
PROFILE="web"
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)   PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home)  DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; shift 2 ;;
    -h|--help)
      cat <<'EOF'
用法: ./start.sh [--profile <name>] [--dsh-home <dir>] [其他 dsh 参数...]

示例:
  ./start.sh
  ./start.sh --no-open --host 127.0.0.1 --port 3080
  ./start.sh --port 3090

API 与网关配置：
  直接编辑根目录 api.env（指向 dsh-home/.env）或运行 ./configure.sh 即可。
EOF
      exit 0
      ;;
    *)
      EXTRA_ARGS+=("$1")
      shift
      ;;
  esac
done

PROFILE_DIR="${DSH_HOME_DIR}/profiles/${PROFILE}"
if [[ ! -f "${PROFILE_DIR}/cordis.patch.yml" ]]; then
  echo "[错误] 找不到 profile: ${PROFILE_DIR}" >&2
  echo "       请先运行 ./configure.sh（便携包）或 ./install.sh（源码仓）。" >&2
  exit 1
fi

# 首次未填 API Key 且处于交互终端时，主动引导运行 configure.sh
if [[ -f "${DSH_HOME_DIR}/.env" ]] && grep -q "replace-with-your-api-key" "${DSH_HOME_DIR}/.env"; then
  if [[ -t 0 && -x "${ROOT_DIR}/configure.sh" ]]; then
    echo "[首次启动引导] 检测到尚未填写 LLM_API_KEY（api.env）。"
    read -r -p "是否现在进入交互式向导配置你的 API 和网关? [Y/n]: " ans_cfg
    if [[ ! "${ans_cfg:-Y}" =~ ^[Nn]$ ]]; then
      bash "${ROOT_DIR}/configure.sh" --dsh-home "${DSH_HOME_DIR}" --profile "${PROFILE}"
    fi
  else
    echo "[提示] 检测到 ${DSH_HOME_DIR}/.env 中的 LLM_API_KEY 仍是占位符。" >&2
    echo "       请编辑 api.env（${DSH_HOME_DIR}/.env）或运行 ./configure.sh 填写你的 API Key 与网关。" >&2
  fi
fi

# 自动将 api.env (.env) 中的 LLM_BASE_URL / LLM_MODEL / LLM_FALLBACK_* 同步到 cordis.patch.yml
NODE_BIN=""
if [[ -x "${ROOT_DIR}/runtime/node/bin/node" ]]; then
  NODE_BIN="${ROOT_DIR}/runtime/node/bin/node"
elif command -v node >/dev/null 2>&1; then
  NODE_BIN="$(command -v node)"
fi
if [[ -n "$NODE_BIN" && -f "${ROOT_DIR}/scripts/sync-api-env.mjs" && -f "${DSH_HOME_DIR}/.env" ]]; then
  "$NODE_BIN" "${ROOT_DIR}/scripts/sync-api-env.mjs" "${DSH_HOME_DIR}/.env" "${PROFILE_DIR}/cordis.patch.yml"
fi

if [[ -f "${DSH_HOME_DIR}/AGENTS.md" && -f "${ROOT_DIR}/scripts/stamp-agents.sh" ]]; then
  DSH_HOME="${DSH_HOME_DIR}" bash "${ROOT_DIR}/scripts/stamp-agents.sh" >/dev/null 2>&1 || true
fi

export DSH_HOME="${DSH_HOME_DIR}"
export DSH_PORTABLE_ROOT="${ROOT_DIR}"
export DSH_TELEMETRY_MODE="${DSH_TELEMETRY_MODE:-OFF}"

exec "${ROOT_DIR}/bin/dsh" --profile "${PROFILE}" "${EXTRA_ARGS[@]}"
