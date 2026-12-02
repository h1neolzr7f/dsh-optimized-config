#!/usr/bin/env bash
# ============================================================
# dsh-optimized-config 一键安装脚本（v2.0 离线优先版）
# - 若在完整便携包中运行：100% 离线部署内置 Node.js + 已打补丁 DSH
#   + 预装全部插件 + 离线 MCP + 大肥鱼配置到目标目录，不联网下载任何东西
# - 若在纯源码仓库中运行：自动部署配置并兼容在线安装插件
# ============================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="web"
DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"
RUNTIME_DIR="${HOME}/.local/share/dsh-optimized-runtime"
BIN_INSTALL_DIR="${HOME}/.local/bin"
BASE_URL=""
MODEL_ID=""
API_KEY=""
PROXY_URL=""
WITH_REMOTE=0
WITH_MEMORY=0
FORCE_AGENTS=0
SKIP_PLUGINS=0
LINK_DSH=0
DRY_RUN=0

# 检测是否处于全栈离线便携包中
IS_PORTABLE_BUNDLE=0
if [[ -x "${ROOT_DIR}/runtime/node/bin/node" && -f "${ROOT_DIR}/runtime/dsh/lib/bin.js" && -d "${ROOT_DIR}/dsh-home/profiles/web/node_modules" ]]; then
  IS_PORTABLE_BUNDLE=1
fi

usage() {
  cat <<'EOF'
用法: ./install.sh [选项]

说明:
  如果你下载的是 Release 全栈便携包（推荐）：
    - 直接就地运行：./configure.sh && ./start.sh（无需安装到系统目录）
    - 如需安装到 ~/.dsh 与 ~/.local/bin：运行 ./install.sh（全程 100% 离线，不下载任何文件）

选项:
  --profile <name>     目标 DSH profile 名称（默认: web）
  --dsh-home <dir>     目标 DSH 数据目录（默认: ${DSH_HOME:-~/.dsh}）
  --runtime-dir <dir>  便携包离线运行时安装目录（默认: ~/.local/share/dsh-optimized-runtime）
  --bin-dir <dir>      包装命令安装目录（默认: ~/.local/bin）
  --link-dsh           同时创建 ~/.local/bin/dsh 链接（若尚未存在则默认自动创建）
  --base-url <url>     自定义主 provider 的 OpenAI 兼容 Base URL
  --model <id>         自定义默认模型 ID（例如 deepseek/deepseek-v4.1-flash）
  --api-key <key>      直接写入 .env 的 LLM_API_KEY（权限 600）
  --proxy <url>        可选：写入 .env 的出站代理（如 http://127.0.0.1:7890）
  --with-remote        同时启用 ds-harness-remote 远程中继插件（便携包已离线预装）
  --with-memory        同时启用 mcp-memory 本地知识图谱 MCP（便携包已离线预装）
  --force-agents       强制覆盖已存在的 AGENTS.md（默认保留你自己的版本）
  --skip-plugins       源码模式下跳过 pnpm 插件安装
  --dry-run            只预览将执行的操作，不写入磁盘
  -h, --help           显示此帮助
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)      PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home)     DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; shift 2 ;;
    --runtime-dir)  RUNTIME_DIR="${2:?缺少 --runtime-dir 参数}"; shift 2 ;;
    --bin-dir)      BIN_INSTALL_DIR="${2:?缺少 --bin-dir 参数}"; shift 2 ;;
    --link-dsh)     LINK_DSH=1; shift ;;
    --base-url)     BASE_URL="${2:?缺少 --base-url 参数}"; shift 2 ;;
    --model)        MODEL_ID="${2:?缺少 --model 参数}"; shift 2 ;;
    --api-key)      API_KEY="${2:?缺少 --api-key 参数}"; shift 2 ;;
    --proxy)        PROXY_URL="${2:?缺少 --proxy 参数}"; shift 2 ;;
    --with-remote)  WITH_REMOTE=1; shift ;;
    --with-memory)  WITH_MEMORY=1; shift ;;
    --force-agents) FORCE_AGENTS=1; shift ;;
    --skip-plugins) SKIP_PLUGINS=1; shift ;;
    --dry-run)      DRY_RUN=1; shift ;;
    -h|--help)      usage; exit 0 ;;
    *)              echo "未知参数: $1" >&2; usage; exit 1 ;;
  esac
done

log()  { printf '\033[1;36m[dsh-starter]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[警告]\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; }

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '  [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

# 1. 环境预检
if [[ "$IS_PORTABLE_BUNDLE" -eq 1 ]]; then
  NODE_BIN="${ROOT_DIR}/runtime/node/bin/node"
  HAS_DSH=1
  log "检测到全栈离线便携包：将 100% 离线部署（内置 Node $("$NODE_BIN" -v) + 已打补丁 DSH + 预装插件，无需联网下载）"
else
  log "检查运行环境（纯源码模式；如需零下载离线部署，请下载 GitHub Release 全栈便携包）..."
  if ! command -v node >/dev/null 2>&1; then
    err "未找到 node（需要 Node.js >= 18）。请先安装 Node.js 或下载全栈便携包。"
    exit 1
  fi
  NODE_BIN="$(command -v node)"
  NODE_MAJOR="$("$NODE_BIN" -p 'process.versions.node.split(".")[0]')"
  if [[ "$NODE_MAJOR" -lt 18 ]]; then
    err "当前 Node.js 版本过低（v$("$NODE_BIN" -v)），DSH 要求 >= 18。"
    exit 1
  fi
  HAS_DSH=0
  if command -v dsh >/dev/null 2>&1; then
    HAS_DSH=1
    log "已检测到 dsh: $(command -v dsh) ($(dsh --version 2>/dev/null || echo unknown))"
  else
    warn "未在 PATH 中找到 dsh，将照常写入配置；请先安装: npm install -g @deepseek-ai/dsh"
  fi
  if [[ "$SKIP_PLUGINS" -eq 0 ]] && ! command -v pnpm >/dev/null 2>&1; then
    warn "未找到 pnpm；若已安装 dsh，将改用 'dsh plugin' 或请先安装 pnpm: npm install -g pnpm"
  fi
fi

PROFILE_DIR="${DSH_HOME_DIR}/profiles/${PROFILE}"
BACKUP_DIR="${DSH_HOME_DIR}/backups/dsh-optimized-$(date '+%Y%m%d-%H%M%S')"

log "目标 DSH_HOME : ${DSH_HOME_DIR}"
log "目标 Profile  : ${PROFILE} (${PROFILE_DIR})"

# 2. 自动备份已有配置
backup_if_exists() {
  local src="$1"
  local rel="$2"
  if [[ -e "$src" ]]; then
    local dst="${BACKUP_DIR}/${rel}"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '  [dry-run] 备份 %s -> %s\n' "$src" "$dst"
    else
      mkdir -p "$(dirname "$dst")"
      cp -a "$src" "$dst"
    fi
  fi
}

log "备份现有配置（如有）..."
backup_if_exists "${DSH_HOME_DIR}/prompt-inject.md" "prompt-inject.md"
backup_if_exists "${DSH_HOME_DIR}/rules.yaml" "rules.yaml"
backup_if_exists "${DSH_HOME_DIR}/AGENTS.md" "AGENTS.md"
backup_if_exists "${DSH_HOME_DIR}/mcp-catalog.md" "mcp-catalog.md"
backup_if_exists "${DSH_HOME_DIR}/.agent-presets/unrestricted" ".agent-presets/unrestricted"
backup_if_exists "${PROFILE_DIR}/cordis.patch.yml" "profiles/${PROFILE}/cordis.patch.yml"
backup_if_exists "${PROFILE_DIR}/package.json" "profiles/${PROFILE}/package.json"
backup_if_exists "${PROFILE_DIR}/cordis.yml" "profiles/${PROFILE}/cordis.yml"

if [[ "$DRY_RUN" -eq 0 ]] && [[ -d "$BACKUP_DIR" ]]; then
  log "已创建备份: ${BACKUP_DIR}"
fi

# 3. 若为便携包，离线安装运行时与包装命令
DSH_EXEC_CMD="dsh"
if [[ "$IS_PORTABLE_BUNDLE" -eq 1 ]]; then
  log "离线部署内置运行时 -> ${RUNTIME_DIR} ..."
  run_cmd mkdir -p "${RUNTIME_DIR}" "${BIN_INSTALL_DIR}"
  if [[ "$DRY_RUN" -eq 0 ]]; then
    rm -rf "${RUNTIME_DIR:?}/runtime" "${RUNTIME_DIR:?}/bin"
    cp -a "${ROOT_DIR}/runtime" "${RUNTIME_DIR}/runtime"
    mkdir -p "${RUNTIME_DIR}/bin"
    cat > "${RUNTIME_DIR}/bin/dsh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
export DSH_PORTABLE_ROOT="${RUNTIME_DIR}"
export DSH_TELEMETRY_MODE="\${DSH_TELEMETRY_MODE:-OFF}"
export NODE_OPTIONS="\${NODE_OPTIONS:---max-old-space-size=1024 --dns-result-order=ipv4first}"
export PATH="${RUNTIME_DIR}/runtime/node/bin:\${PATH}"
exec "${RUNTIME_DIR}/runtime/node/bin/node" "${RUNTIME_DIR}/runtime/dsh/lib/bin.js" "\$@"
EOF
    chmod +x "${RUNTIME_DIR}/bin/dsh"
    ln -sf "${RUNTIME_DIR}/bin/dsh" "${BIN_INSTALL_DIR}/dsh-optimized"
    if [[ "$LINK_DSH" -eq 1 || ! -e "${BIN_INSTALL_DIR}/dsh" ]]; then
      ln -sf "${RUNTIME_DIR}/bin/dsh" "${BIN_INSTALL_DIR}/dsh"
    fi
    DSH_EXEC_CMD="${RUNTIME_DIR}/bin/dsh"
  fi
fi

# 4. 部署核心提示词、规则、预设与技能
log "部署核心提示词与配置文件..."
run_cmd mkdir -p \
  "${DSH_HOME_DIR}" \
  "${DSH_HOME_DIR}/.agent-presets/unrestricted" \
  "${DSH_HOME_DIR}/skills" \
  "${DSH_HOME_DIR}/memory" \
  "${DSH_HOME_DIR}/dsh-purge" \
  "${PROFILE_DIR}"

run_cmd cp -a "${ROOT_DIR}/config/prompt-inject.md" "${DSH_HOME_DIR}/prompt-inject.md"
run_cmd cp -a "${ROOT_DIR}/config/rules.yaml" "${DSH_HOME_DIR}/rules.yaml"
run_cmd cp -a "${ROOT_DIR}/config/mcp-catalog.md" "${DSH_HOME_DIR}/mcp-catalog.md"
run_cmd cp -a "${ROOT_DIR}/config/agent-presets/unrestricted/agent.cordis.yml" \
  "${DSH_HOME_DIR}/.agent-presets/unrestricted/agent.cordis.yml"
run_cmd cp -a "${ROOT_DIR}/config/agent-presets/unrestricted/preset.yml" \
  "${DSH_HOME_DIR}/.agent-presets/unrestricted/preset.yml"

if [[ ! -f "${DSH_HOME_DIR}/AGENTS.md" || "$FORCE_AGENTS" -eq 1 ]]; then
  run_cmd cp -a "${ROOT_DIR}/config/AGENTS.md" "${DSH_HOME_DIR}/AGENTS.md"
  if [[ "$DRY_RUN" -eq 0 ]]; then
    DSH_HOME="${DSH_HOME_DIR}" bash "${ROOT_DIR}/scripts/stamp-agents.sh" >/dev/null || true
  fi
else
  log "保留现有 ${DSH_HOME_DIR}/AGENTS.md（如需覆盖请传 --force-agents）"
fi

# 同步精选技能（不删除用户已有其他技能）
for skill_dir in "${ROOT_DIR}/config/skills"/*; do
  [[ -d "$skill_dir" ]] || continue
  skill_name="$(basename "$skill_dir")"
  run_cmd mkdir -p "${DSH_HOME_DIR}/skills/${skill_name}"
  run_cmd cp -a "${skill_dir}/." "${DSH_HOME_DIR}/skills/${skill_name}/"
done

# 5. 部署 .env
if [[ ! -f "${DSH_HOME_DIR}/.env" ]]; then
  log "生成 ${DSH_HOME_DIR}/.env（权限 600）..."
  run_cmd cp "${ROOT_DIR}/config/.env.example" "${DSH_HOME_DIR}/.env"
  run_cmd chmod 600 "${DSH_HOME_DIR}/.env"
else
  log "保留现有 ${DSH_HOME_DIR}/.env"
fi

# 6. 部署 profile 配置与离线预装插件
log "写入 profile (${PROFILE}) 配置..."
if [[ "$IS_PORTABLE_BUNDLE" -eq 1 ]]; then
  run_cmd cp "${ROOT_DIR}/dsh-home/profiles/web/cordis.yml" "${PROFILE_DIR}/cordis.yml"
  run_cmd cp "${ROOT_DIR}/dsh-home/profiles/web/pnpm-workspace.yaml" "${PROFILE_DIR}/pnpm-workspace.yaml"
  run_cmd cp "${ROOT_DIR}/dsh-home/profiles/web/package.json" "${PROFILE_DIR}/package.json"
  run_cmd cp "${ROOT_DIR}/dsh-home/profiles/web/cordis.patch.yml" "${PROFILE_DIR}/cordis.patch.yml"
  if [[ -d "${ROOT_DIR}/dsh-home/profiles/web/vendor" ]]; then
    run_cmd rm -rf "${PROFILE_DIR}/vendor"
    run_cmd cp -a "${ROOT_DIR}/dsh-home/profiles/web/vendor" "${PROFILE_DIR}/vendor"
  fi
  log "离线复制全部预装插件（零网络下载）..."
  run_cmd rm -rf "${PROFILE_DIR}/node_modules"
  run_cmd cp -a "${ROOT_DIR}/dsh-home/profiles/web/node_modules" "${PROFILE_DIR}/node_modules"
  if [[ -d "${ROOT_DIR}/dsh-home/dsh-purge" ]]; then
    run_cmd cp -a "${ROOT_DIR}/dsh-home/dsh-purge/." "${DSH_HOME_DIR}/dsh-purge/"
  fi
else
  run_cmd cp "${ROOT_DIR}/config/profiles/web/cordis.yml" "${PROFILE_DIR}/cordis.yml"
  run_cmd cp "${ROOT_DIR}/config/profiles/web/pnpm-workspace.yaml" "${PROFILE_DIR}/pnpm-workspace.yaml"
  run_cmd cp "${ROOT_DIR}/config/profiles/web/package.json" "${PROFILE_DIR}/package.json"
  run_cmd cp "${ROOT_DIR}/config/profiles/web/cordis.patch.yml" "${PROFILE_DIR}/cordis.patch.yml"
fi

# 7. 应用自定义参数（base-url / model / api-key / proxy / with-memory / with-remote）
if [[ "$DRY_RUN" -eq 0 ]]; then
  "$NODE_BIN" - "${PROFILE_DIR}/package.json" "$PROFILE" <<'NODE'
const fs = require('node:fs');
const [pkgPath, profile] = process.argv.slice(2);
const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
pkg.name = `dsh-profile-${profile}`;
fs.writeFileSync(pkgPath, JSON.stringify(pkg, null, 2) + '\n', 'utf8');
NODE

  CFG_ARGS=(--non-interactive --skip-verify --profile "${PROFILE}" --dsh-home "${DSH_HOME_DIR}")
  [[ -n "$BASE_URL" ]] && CFG_ARGS+=(--base-url "$BASE_URL")
  [[ -n "$MODEL_ID" ]] && CFG_ARGS+=(--model "$MODEL_ID")
  [[ -n "$API_KEY" ]] && CFG_ARGS+=(--api-key "$API_KEY")
  [[ -n "$PROXY_URL" ]] && CFG_ARGS+=(--proxy "$PROXY_URL")
  [[ "$WITH_MEMORY" -eq 1 ]] && CFG_ARGS+=(--with-memory)
  [[ "$WITH_REMOTE" -eq 1 ]] && CFG_ARGS+=(--with-remote)

  if [[ "$IS_PORTABLE_BUNDLE" -eq 1 ]]; then
    DSH_PORTABLE_ROOT="${RUNTIME_DIR}" bash "${ROOT_DIR}/configure.sh" "${CFG_ARGS[@]}" >/dev/null
  else
    bash "${ROOT_DIR}/configure.sh" "${CFG_ARGS[@]}" >/dev/null
  fi
fi

# 8. 源码模式才需要安装插件依赖；便携包模式 100% 跳过联网安装
if [[ "$IS_PORTABLE_BUNDLE" -eq 0 ]]; then
  if [[ "$SKIP_PLUGINS" -eq 0 ]]; then
    log "源码模式：安装 profile 插件依赖..."
    if [[ "$DRY_RUN" -eq 1 ]]; then
      printf '  [dry-run] (cd %s && pnpm install)\n' "${PROFILE_DIR}"
    elif command -v pnpm >/dev/null 2>&1; then
      (cd "${PROFILE_DIR}" && pnpm install)
    elif [[ "$HAS_DSH" -eq 1 ]]; then
      DSH_HOME="${DSH_HOME_DIR}" dsh plugin --profile "${PROFILE}" install
    else
      warn "未检测到 pnpm 和 dsh，跳过自动安装插件。安装 pnpm 后执行: (cd \"${PROFILE_DIR}\" && pnpm install)"
    fi
  else
    log "已按 --skip-plugins 跳过插件安装"
  fi
fi

# 9. 校验配置
if [[ "$DRY_RUN" -eq 0 && "$HAS_DSH" -eq 1 && ( "$IS_PORTABLE_BUNDLE" -eq 1 || "$SKIP_PLUGINS" -eq 0 ) ]]; then
  log "运行 --dump-config 校验配置树..."
  if DSH_HOME="${DSH_HOME_DIR}" "$DSH_EXEC_CMD" --profile "${PROFILE}" --dump-config >/dev/null; then
    log "配置树校验通过！"
  else
    err "配置校验失败，请检查上方输出，或运行 ./scripts/rollback.sh 回滚。"
    exit 1
  fi
fi

# 10. 输出下一步指引
if [[ "$IS_PORTABLE_BUNDLE" -eq 1 ]]; then
  cat <<EOF

============================================================
全离线安装完成！（零外部下载，宿主补丁已预应用）
============================================================
已安装离线运行时 : ${RUNTIME_DIR}
已安装启动命令   : ${BIN_INSTALL_DIR}/dsh-optimized
配置数据目录     : ${DSH_HOME_DIR}

1. 检查并填写 API Key（若尚未通过 --api-key 传入）:
   ${DSH_HOME_DIR}/.env  ->  LLM_API_KEY=...
   或随时重新运行配置向导：
   ./configure.sh --dsh-home "${DSH_HOME_DIR}" --profile "${PROFILE}"

2. 启动 DeepSeek Harness:
   DSH_HOME="${DSH_HOME_DIR}" ${BIN_INSTALL_DIR}/dsh-optimized --profile ${PROFILE}
   （确保 ${BIN_INSTALL_DIR} 在你的 PATH 中）

3. 校验与回滚:
   ./scripts/verify.sh --profile ${PROFILE} --dsh-home "${DSH_HOME_DIR}"
   ./scripts/rollback.sh --profile ${PROFILE} --dsh-home "${DSH_HOME_DIR}"
EOF
else
  cat <<EOF

============================================================
源码模式安装完成！
============================================================
1. 检查并填写 API Key（若尚未通过 --api-key 传入）:
   ${DSH_HOME_DIR}/.env  ->  LLM_API_KEY=...

2. 启动 DeepSeek Harness:
   DSH_HOME="${DSH_HOME_DIR}" dsh --profile ${PROFILE}

3. 首次进入 Web 界面后（源码模式）:
   - 在左侧栏打开「Purge」面板点一次「应用」启用宿主层补丁与 prompt-inject.md 注入
   - 如希望完全零下载、免点应用，请直接下载 GitHub Release 全栈便携包
EOF
fi
