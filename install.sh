#!/usr/bin/env bash
# ============================================================
# dsh-optimized-config 一键安装脚本
# 部署大肥鱼女仆人设 + prompt-inject.md + 权限护栏 + 预算保护
# + 双破限插件（dsh-purge-community / dsh-unrestricted）+ 精选技能
# ============================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="web"
DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"
BASE_URL=""
MODEL_ID=""
API_KEY=""
WITH_REMOTE=0
WITH_MEMORY=0
FORCE_AGENTS=0
SKIP_PLUGINS=0
DRY_RUN=0

usage() {
  cat <<'EOF'
用法: ./install.sh [选项]

选项:
  --profile <name>     目标 DSH profile 名称（默认: web，可选 remote / desktop 等）
  --dsh-home <dir>     目标 DSH 数据目录（默认: ${DSH_HOME:-~/.dsh}）
  --base-url <url>     自定义主 provider 的 OpenAI 兼容 Base URL
  --model <id>         自定义默认模型 ID（例如 deepseek/deepseek-v4.1-flash）
  --api-key <key>      直接写入 .env 的 LLM_API_KEY（权限 600）
  --with-remote        同时启用 ds-harness-remote 远程中继插件（适合无头主机）
  --with-memory        同时启用 mcp-memory 本地知识图谱 MCP
  --force-agents       强制覆盖已存在的 AGENTS.md（默认保留你自己的版本）
  --skip-plugins       跳过 pnpm 插件安装（仅部署配置文件与提示词）
  --dry-run            只预览将执行的操作，不写入磁盘
  -h, --help           显示此帮助
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)      PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home)     DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; shift 2 ;;
    --base-url)     BASE_URL="${2:?缺少 --base-url 参数}"; shift 2 ;;
    --model)        MODEL_ID="${2:?缺少 --model 参数}"; shift 2 ;;
    --api-key)      API_KEY="${2:?缺少 --api-key 参数}"; shift 2 ;;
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
log "检查运行环境..."
if ! command -v node >/dev/null 2>&1; then
  err "未找到 node（需要 Node.js >= 18）。请先安装 Node.js。"
  exit 1
fi

NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
if [[ "$NODE_MAJOR" -lt 18 ]]; then
  err "当前 Node.js 版本过低（v$(node -v)），DSH 要求 >= 18。"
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

# 3. 部署核心提示词、规则、预设与技能
log "部署核心提示词与配置文件..."
run_cmd mkdir -p \
  "${DSH_HOME_DIR}" \
  "${DSH_HOME_DIR}/.agent-presets/unrestricted" \
  "${DSH_HOME_DIR}/skills" \
  "${DSH_HOME_DIR}/memory" \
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

# 4. 部署 .env
if [[ ! -f "${DSH_HOME_DIR}/.env" ]]; then
  log "生成 ${DSH_HOME_DIR}/.env（权限 600）..."
  run_cmd cp "${ROOT_DIR}/config/.env.example" "${DSH_HOME_DIR}/.env"
  run_cmd chmod 600 "${DSH_HOME_DIR}/.env"
else
  log "保留现有 ${DSH_HOME_DIR}/.env"
fi

if [[ -n "$API_KEY" ]]; then
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '  [dry-run] 写入 LLM_API_KEY 到 %s/.env\n' "${DSH_HOME_DIR}"
  else
    node - "${DSH_HOME_DIR}/.env" "$API_KEY" <<'NODE'
const fs = require('node:fs');
const [envPath, key] = process.argv.slice(2);
let text = fs.readFileSync(envPath, 'utf8');
if (/^LLM_API_KEY=/m.test(text)) {
  text = text.replace(/^LLM_API_KEY=.*/m, `LLM_API_KEY=${key}`);
} else {
  text += `\nLLM_API_KEY=${key}\n`;
}
fs.writeFileSync(envPath, text, { mode: 0o600 });
NODE
    chmod 600 "${DSH_HOME_DIR}/.env"
    log "已写入 LLM_API_KEY 到 ${DSH_HOME_DIR}/.env"
  fi
fi

# 5. 生成 profile 配置
log "写入 profile (${PROFILE}) 配置..."
run_cmd cp "${ROOT_DIR}/config/profiles/web/cordis.yml" "${PROFILE_DIR}/cordis.yml"
run_cmd cp "${ROOT_DIR}/config/profiles/web/pnpm-workspace.yaml" "${PROFILE_DIR}/pnpm-workspace.yaml"
run_cmd cp "${ROOT_DIR}/config/profiles/web/package.json" "${PROFILE_DIR}/package.json"
run_cmd cp "${ROOT_DIR}/config/profiles/web/cordis.patch.yml" "${PROFILE_DIR}/cordis.patch.yml"

if [[ "$DRY_RUN" -eq 0 ]]; then
  node - "${PROFILE_DIR}/package.json" "${PROFILE_DIR}/cordis.patch.yml" \
    "$PROFILE" "$WITH_REMOTE" "$WITH_MEMORY" "$BASE_URL" "$MODEL_ID" <<'NODE'
const fs = require('node:fs');
const [pkgPath, patchPath, profile, withRemoteStr, withMemoryStr, baseUrl, modelId] = process.argv.slice(2);
const withRemote = withRemoteStr === '1';
const withMemory = withMemoryStr === '1';

const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
pkg.name = `dsh-profile-${profile}`;
if (withRemote) {
  pkg.dependencies['ds-harness-remote'] = '^0.6.8';
  const bundles = pkg.dsh.profile.bundles;
  if (!bundles.includes('ds-harness-remote')) {
    const idx = bundles.indexOf('@deepseek-ai/dsh-web-app');
    bundles.splice(idx >= 0 ? idx + 1 : bundles.length, 0, 'ds-harness-remote');
  }
}
fs.writeFileSync(pkgPath, JSON.stringify(pkg, null, 2) + '\n', 'utf8');

let patch = fs.readFileSync(patchPath, 'utf8');

if (baseUrl) {
  patch = patch.replace(
    /^(\s*baseURL:\s*).*$/m,
    `$1${baseUrl}`
  );
}

if (modelId) {
  patch = patch.replace(
    /(-\s*id:\s*agent-default-model[\s\S]*?\n\s*model:\s*).*/,
    `$1${modelId}`
  );
  patch = patch.replace(
    /(provider:\s*main\n\s*model:\s*)deepseek\/deepseek-v4\.1-flash/g,
    `$1${modelId}`
  );
  if (!patch.includes(`id: ${modelId}`)) {
    patch = patch.replace(
      /(models:\n)/,
      `$1          - id: ${modelId}\n            name: "${modelId}"\n            input: [ text, image ]\n            reasoningEfforts: { off: none, low: low, medium: medium, high: high }\n`
    );
  }
}

if (withMemory) {
  patch += `
# 已通过 --with-memory 启用本地知识图谱记忆 MCP
- insert:
    - id: mcp-memory
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        transport: stdio
        serverName: memory
        command: npx
        args:
          - -y
          - '@modelcontextprotocol/server-memory'
        env:
          MEMORY_FILE_PATH: !!js dshHomePath('memory/graph.json')
`;
}

if (withRemote) {
  patch += `
# 已通过 --with-remote 启用远程中继宿主
- id: ds-harness-remote
  config:
    enabled: true
    role: host
    terminal:
      enabled: true
    hostControl:
      enabled: true
`;
}

fs.writeFileSync(patchPath, patch, 'utf8');
NODE
fi

# 6. 安装插件依赖
if [[ "$SKIP_PLUGINS" -eq 0 ]]; then
  log "安装 profile 插件依赖（modsearch / permission-rules / budget / agent-teams / purge / unrestricted）..."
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

# 7. 校验配置
if [[ "$DRY_RUN" -eq 0 && "$HAS_DSH" -eq 1 && "$SKIP_PLUGINS" -eq 0 ]]; then
  log "运行 dsh --profile ${PROFILE} --dump-config 校验配置..."
  if DSH_HOME="${DSH_HOME_DIR}" dsh --profile "${PROFILE}" --dump-config >/dev/null; then
    log "配置树校验通过！"
  else
    err "配置校验失败，请检查上方输出，或运行 ./scripts/rollback.sh 回滚。"
    exit 1
  fi
fi

# 8. 输出下一步指引
cat <<EOF

============================================================
安装完成！
============================================================
1. 检查并填写 API Key（若尚未通过 --api-key 传入）:
   ${DSH_HOME_DIR}/.env  ->  LLM_API_KEY=...
   如需修改网关地址或默认模型，编辑:
   ${PROFILE_DIR}/cordis.patch.yml

2. 启动 DeepSeek Harness:
   DSH_HOME="${DSH_HOME_DIR}" dsh --profile ${PROFILE}

3. 首次进入 Web 界面后（可选但推荐）:
   - 在左侧栏打开「Purge」面板，点一次「应用」以启用 74 条宿主补丁与 prompt-inject.md 注入
   - 新建会话默认使用精简大肥鱼预设（minimal），也可随时切换 standard / ptc / cordis / 无限制模式

4. 校验与维护命令:
   ./scripts/verify.sh --profile ${PROFILE} --dsh-home "${DSH_HOME_DIR}"
   ./scripts/rollback.sh --profile ${PROFILE} --dsh-home "${DSH_HOME_DIR}"
EOF
