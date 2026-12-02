#!/usr/bin/env bash
# ============================================================
# configure.sh — 全离线零下载 API / 网关与功能配置向导
# 支持交互式向导与命令行参数，修改后同步写入 api.env (.env) 与 cordis.patch.yml
# 配置完成后直接运行 ./start.sh 即可启动 DeepSeek Harness
# ============================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
if [[ -d "${ROOT_DIR}/dsh-home" ]]; then
  DEFAULT_DSH_HOME="${ROOT_DIR}/dsh-home"
fi

DSH_HOME_DIR="$DEFAULT_DSH_HOME"
PROFILE="web"
BASE_URL=""
MODEL_ID=""
API_KEY=""
EFFORT=""
FB_BASE_URL=""
FB_MODEL_ID=""
FB_API_KEY=""
PROXY_URL=""
WITH_MEMORY=-1
WITH_REMOTE=-1
NON_INTERACTIVE=0
SKIP_VERIFY=0

# 检测内置 Node.js
NODE_BIN=""
if [[ -x "${ROOT_DIR}/runtime/node/bin/node" ]]; then
  NODE_BIN="${ROOT_DIR}/runtime/node/bin/node"
elif command -v node >/dev/null 2>&1; then
  NODE_BIN="$(command -v node)"
fi

usage() {
  cat <<'EOF'
用法: ./configure.sh [选项]

不传任何参数时将进入交互式配置向导（推荐）。
也可直接编辑解压根目录的 api.env（指向 dsh-home/.env），运行 ./start.sh 时会自动同步生效。

选项:
  --base-url <url>           设置主 provider 的 OpenAI 兼容 Base URL
  --model <id>               设置默认模型 ID（如 deepseek-chat / deepseek/deepseek-v4.1-flash）
  --api-key <key>            设置主网关 LLM_API_KEY（写入 .env，权限 600）
  --effort <level>           设置默认思考强度（off / low / medium / high）
  --fallback-base-url <url>  可选：设置备用网关 Base URL
  --fallback-model <id>      可选：设置备用模型 ID
  --fallback-api-key <key>   可选：设置备用网关 API Key
  --proxy <url>              可选：设置出站代理（如 http://127.0.0.1:7890），传 "none" 可清除
  --with-memory              启用离线内置的知识图谱记忆 MCP（@modelcontextprotocol/server-memory）
  --without-memory           关闭知识图谱记忆 MCP
  --with-remote              启用离线内置的远程中继插件（ds-harness-remote）
  --without-remote           关闭远程中继插件
  --profile <name>           目标 profile 名称（默认: web）
  --dsh-home <dir>           目标 DSH_HOME（便携包默认: ./dsh-home）
  --skip-verify              跳过配置树校验（--dump-config）
  --non-interactive          强制非交互模式
  -h, --help                 显示此帮助
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --api-key)           API_KEY="${2:?缺少 --api-key 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --base-url)          BASE_URL="${2:?缺少 --base-url 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --model)             MODEL_ID="${2:?缺少 --model 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --effort)            EFFORT="${2:?缺少 --effort 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --fallback-base-url) FB_BASE_URL="${2:?缺少 --fallback-base-url 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --fallback-model)    FB_MODEL_ID="${2:?缺少 --fallback-model 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --fallback-api-key)  FB_API_KEY="${2:?缺少 --fallback-api-key 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --proxy)             PROXY_URL="${2:?缺少 --proxy 参数}"; NON_INTERACTIVE=1; shift 2 ;;
    --with-memory)       WITH_MEMORY=1; NON_INTERACTIVE=1; shift ;;
    --without-memory)    WITH_MEMORY=0; NON_INTERACTIVE=1; shift ;;
    --with-remote)       WITH_REMOTE=1; NON_INTERACTIVE=1; shift ;;
    --without-remote)    WITH_REMOTE=0; NON_INTERACTIVE=1; shift ;;
    --profile)           PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home)          DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; shift 2 ;;
    --skip-verify)       SKIP_VERIFY=1; shift ;;
    --non-interactive)   NON_INTERACTIVE=1; shift ;;
    -h|--help)           usage; exit 0 ;;
    *)                   echo "未知参数: $1" >&2; usage; exit 1 ;;
  esac
done

log()  { printf '\033[1;36m[dsh-config]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[警告]\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; }

if [[ -z "$NODE_BIN" ]]; then
  err "未找到内置或系统 Node.js，无法执行配置更新。"
  exit 1
fi

PROFILE_DIR="${DSH_HOME_DIR}/profiles/${PROFILE}"
if [[ ! -f "${PROFILE_DIR}/cordis.patch.yml" ]]; then
  err "找不到 profile 配置：${PROFILE_DIR}/cordis.patch.yml"
  echo "       若你在源码仓库中运行，请先运行 ./install.sh，或直接下载 Release 全栈便携包。" >&2
  exit 1
fi

if [[ ! -f "${DSH_HOME_DIR}/.env" && -f "${ROOT_DIR}/config/.env.example" ]]; then
  cp "${ROOT_DIR}/config/.env.example" "${DSH_HOME_DIR}/.env"
  chmod 600 "${DSH_HOME_DIR}/.env"
fi

# 读取当前值用于交互提示
CURRENT_BASE_URL="$("$NODE_BIN" -e '
const fs = require("node:fs");
const t = fs.readFileSync(process.argv[1], "utf8");
const m = t.match(/providers:\s*\n\s*main:[\s\S]*?\n\s*baseURL:\s*(\S+)/);
process.stdout.write(m ? m[1] : "https://api.commandcode.ai/provider/v1");
' "${PROFILE_DIR}/cordis.patch.yml")"

CURRENT_MODEL="$("$NODE_BIN" -e '
const fs = require("node:fs");
const t = fs.readFileSync(process.argv[1], "utf8");
const m = t.match(/id:\s*agent-default-model[\s\S]*?\n\s*model:\s*(\S+)/);
process.stdout.write(m ? m[1] : "deepseek/deepseek-v4.1-flash");
' "${PROFILE_DIR}/cordis.patch.yml")"

# 若无参数且在交互终端，启动引导向导
if [[ "$NON_INTERACTIVE" -eq 0 && -t 0 ]]; then
  cat <<EOF

============================================================
  DSH 优化配置便携包 · 离线 API & 网关配置向导（无需联网）
============================================================
目标数据目录 : ${DSH_HOME_DIR}
配置文件入口 : ${DSH_HOME_DIR}/.env（便携包根目录 api.env）
目标 Profile : ${PROFILE}
当前网关地址 : ${CURRENT_BASE_URL}
当前默认模型 : ${CURRENT_MODEL}

常见 OpenAI 兼容网关快捷选择：
  [1] DeepSeek 官方 : https://api.deepseek.com/v1             (推荐模型: deepseek-chat / deepseek-reasoner)
  [2] OpenRouter    : https://openrouter.ai/api/v1            (推荐模型: deepseek/deepseek-chat)
  [3] SiliconFlow   : https://api.siliconflow.cn/v1           (推荐模型: deepseek-ai/DeepSeek-V3)
  [4] CommandCode   : https://api.commandcode.ai/provider/v1  (推荐模型: deepseek/deepseek-v4.1-flash)
  [直接粘贴 URL]    : 任意自建 NewAPI / OneAPI / 中转网关 /v1 地址

EOF

  read -r -p "1) 网关 Base URL（回车保持 ${CURRENT_BASE_URL}，或输入 1-4 / 完整URL）: " ans_url
  case "${ans_url:-}" in
    "") ;;
    1) BASE_URL="https://api.deepseek.com/v1" ;;
    2) BASE_URL="https://openrouter.ai/api/v1" ;;
    3) BASE_URL="https://api.siliconflow.cn/v1" ;;
    4) BASE_URL="https://api.commandcode.ai/provider/v1" ;;
    *) BASE_URL="$ans_url" ;;
  esac

  SUGGEST_MODEL="$CURRENT_MODEL"
  case "$BASE_URL" in
    https://api.deepseek.com/v1)          SUGGEST_MODEL="deepseek-chat" ;;
    https://openrouter.ai/api/v1)         SUGGEST_MODEL="deepseek/deepseek-chat" ;;
    https://api.siliconflow.cn/v1)        SUGGEST_MODEL="deepseek-ai/DeepSeek-V3" ;;
    https://api.commandcode.ai/provider/v1) SUGGEST_MODEL="deepseek/deepseek-v4.1-flash" ;;
  esac
  read -r -p "2) 默认模型 ID（回车使用 ${SUGGEST_MODEL}）: " ans_model
  if [[ -n "${ans_model:-}" ]]; then
    MODEL_ID="$ans_model"
  elif [[ "$SUGGEST_MODEL" != "$CURRENT_MODEL" ]]; then
    MODEL_ID="$SUGGEST_MODEL"
  fi

  read -r -s -p "3) 填写主网关 API Key（输入时不回显，回车保持当前 .env 不变）: " ans_key
  echo ""
  if [[ -n "${ans_key:-}" ]]; then
    API_KEY="$ans_key"
  fi

  read -r -p "4) 默认思考强度 [off/low/medium/high]（回车保持 low）: " ans_effort
  if [[ -n "${ans_effort:-}" ]]; then
    EFFORT="$ans_effort"
  fi

  read -r -p "5) 是否配置备用网关 (Fallback)? [y/N]: " ans_fb
  if [[ "${ans_fb:-}" =~ ^[Yy]$ ]]; then
    read -r -p "   备用网关 Base URL: " FB_BASE_URL
    read -r -p "   备用模型 ID: " FB_MODEL_ID
    read -r -s -p "   备用网关 API Key（不回显）: " FB_API_KEY
    echo ""
  fi

  read -r -p "6) 是否启用离线内置知识图谱记忆 MCP (server-memory)? [y/N]: " ans_mem
  if [[ "${ans_mem:-}" =~ ^[Yy]$ ]]; then
    WITH_MEMORY=1
  fi

  read -r -p "7) 是否启用离线内置远程中继 (ds-harness-remote)? [y/N]: " ans_rem
  if [[ "${ans_rem:-}" =~ ^[Yy]$ ]]; then
    WITH_REMOTE=1
  fi

  read -r -p "8) 如需出站代理请输入地址（如 http://127.0.0.1:7890，回车跳过，输 none 清除）: " ans_proxy
  if [[ -n "${ans_proxy:-}" ]]; then
    PROXY_URL="$ans_proxy"
  fi
fi

# 1. 将 API / 网关 / 代理参数写入 .env（权限 600，同时清理 dsh 0.2.2+ 禁止的 DSH_* 变量）
"$NODE_BIN" - \
  "${DSH_HOME_DIR}/.env" \
  "$BASE_URL" \
  "$MODEL_ID" \
  "$API_KEY" \
  "$EFFORT" \
  "$FB_BASE_URL" \
  "$FB_MODEL_ID" \
  "$FB_API_KEY" \
  "$PROXY_URL" <<'NODE'
const fs = require('node:fs');
const [envPath, baseUrl, modelId, apiKey, effort, fbUrl, fbModel, fbKey, proxyUrl] = process.argv.slice(2);
let text = fs.existsSync(envPath) ? fs.readFileSync(envPath, 'utf8') : '';
text = text.replace(/^DSH_[A-Z0-9_]+=.*\r?\n?/mg, '');

function setOrAdd(src, key, val) {
  const re = new RegExp(`^#?\\s*${key}=.*$`, 'm');
  if (re.test(src)) return src.replace(re, `${key}=${val}`);
  return src.replace(/\s*$/, '') + `\n${key}=${val}\n`;
}

function commentOut(src, key) {
  const re = new RegExp(`^${key}=.*$`, 'mg');
  return src.replace(re, (m) => `# ${m}`);
}

if (baseUrl) text = setOrAdd(text, 'LLM_BASE_URL', baseUrl);
if (apiKey)  text = setOrAdd(text, 'LLM_API_KEY', apiKey);
if (modelId) text = setOrAdd(text, 'LLM_MODEL', modelId);
if (effort && ['off', 'low', 'medium', 'high'].includes(effort)) {
  text = setOrAdd(text, 'LLM_REASONING_EFFORT', effort);
}
if (fbUrl)   text = setOrAdd(text, 'LLM_FALLBACK_BASE_URL', fbUrl);
if (fbKey)   text = setOrAdd(text, 'LLM_FALLBACK_API_KEY', fbKey);
if (fbModel) text = setOrAdd(text, 'LLM_FALLBACK_MODEL', fbModel);

if (proxyUrl) {
  if (proxyUrl.toLowerCase() === 'none') {
    for (const k of ['http_proxy', 'https_proxy', 'all_proxy', 'HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY']) {
      text = commentOut(text, k);
    }
  } else {
    text = setOrAdd(text, 'http_proxy', proxyUrl);
    text = setOrAdd(text, 'https_proxy', proxyUrl);
  }
}

fs.writeFileSync(envPath, text, { mode: 0o600 });
NODE
chmod 600 "${DSH_HOME_DIR}/.env"
[[ -n "$BASE_URL" ]] && log "已更新网关地址 -> ${BASE_URL}"
[[ -n "$MODEL_ID" ]] && log "已更新默认模型 -> ${MODEL_ID}"
[[ -n "$API_KEY" ]] && log "已更新 ${DSH_HOME_DIR}/.env 中的 LLM_API_KEY（权限 600）"
[[ -n "$PROXY_URL" ]] && log "已更新代理配置 -> ${PROXY_URL}"

# 2. 同步 .env 中的 API / 网关 / 备用通道到 cordis.patch.yml
if [[ -f "${ROOT_DIR}/scripts/sync-api-env.mjs" ]]; then
  "$NODE_BIN" "${ROOT_DIR}/scripts/sync-api-env.mjs" "${DSH_HOME_DIR}/.env" "${PROFILE_DIR}/cordis.patch.yml"
fi

# 3. 更新可选插件开关（--with-memory / --with-remote）
HAS_BUNDLED_MCP=0
if [[ -f "${ROOT_DIR}/runtime/mcp/server-memory/dist/index.js" ]]; then
  HAS_BUNDLED_MCP=1
fi
HAS_BUNDLED_REMOTE=0
if [[ -d "${PROFILE_DIR}/node_modules/ds-harness-remote" ]]; then
  HAS_BUNDLED_REMOTE=1
fi

if [[ "$WITH_MEMORY" -ne -1 || "$WITH_REMOTE" -ne -1 ]]; then
  "$NODE_BIN" - \
    "${PROFILE_DIR}/package.json" \
    "${PROFILE_DIR}/cordis.patch.yml" \
    "$WITH_MEMORY" \
    "$WITH_REMOTE" \
    "$HAS_BUNDLED_MCP" \
    "$HAS_BUNDLED_REMOTE" <<'NODE'
const fs = require('node:fs');
const [pkgPath, patchPath, withMemoryStr, withRemoteStr, hasBundledMcpStr, hasBundledRemoteStr] = process.argv.slice(2);
const withMemory = Number(withMemoryStr);
const withRemote = Number(withRemoteStr);
const hasBundledMcp = hasBundledMcpStr === '1';
const hasBundledRemote = hasBundledRemoteStr === '1';

const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
const bundles = pkg.dsh?.profile?.bundles || [];

if (withRemote === 1) {
  if (!hasBundledRemote && !pkg.dependencies['ds-harness-remote']) {
    pkg.dependencies['ds-harness-remote'] = '^0.6.8';
  }
  if (!bundles.includes('ds-harness-remote')) {
    const idx = bundles.indexOf('@deepseek-ai/dsh-web-app');
    bundles.splice(idx >= 0 ? idx + 1 : bundles.length, 0, 'ds-harness-remote');
  }
} else if (withRemote === 0) {
  const idx = bundles.indexOf('ds-harness-remote');
  if (idx >= 0) bundles.splice(idx, 1);
}
fs.writeFileSync(pkgPath, JSON.stringify(pkg, null, 2) + '\n', 'utf8');

let patch = fs.readFileSync(patchPath, 'utf8');
function stripBlock(src, startMark, endMark) {
  const re = new RegExp(`\\n?${startMark}[\\s\\S]*?${endMark}\\n?`, 'g');
  return src.replace(re, '\n');
}

const MEM_START = '# >>> DSH_OPT_MCP_MEMORY >>>';
const MEM_END   = '# <<< DSH_OPT_MCP_MEMORY <<<';
if (withMemory === 1) {
  patch = stripBlock(patch, MEM_START, MEM_END);
  const memBlock = hasBundledMcp
    ? `${MEM_START}
- insert:
    - id: mcp-memory
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        transport: stdio
        serverName: memory
        command: !!js process.execPath
        args:
          - !!js "process.env.DSH_PORTABLE_ROOT ? process.env.DSH_PORTABLE_ROOT + '/runtime/mcp/server-memory/dist/index.js' : dshHomePath('runtime/mcp/server-memory/dist/index.js')"
        env:
          MEMORY_FILE_PATH: !!js dshHomePath('memory/graph.json')
${MEM_END}\n`
    : `${MEM_START}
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
${MEM_END}\n`;
  patch = patch.replace(/\s*$/, '\n\n') + memBlock;
} else if (withMemory === 0) {
  patch = stripBlock(patch, MEM_START, MEM_END);
}

const REM_START = '# >>> DSH_OPT_REMOTE >>>';
const REM_END   = '# <<< DSH_OPT_REMOTE <<<';
if (withRemote === 1) {
  patch = stripBlock(patch, REM_START, REM_END);
  const remBlock = `${REM_START}
- id: ds-harness-remote
  config:
    enabled: true
    role: host
    terminal:
      enabled: true
    hostControl:
      enabled: true
${REM_END}\n`;
  patch = patch.replace(/\s*$/, '\n\n') + remBlock;
} else if (withRemote === 0) {
  patch = stripBlock(patch, REM_START, REM_END);
}

fs.writeFileSync(patchPath, patch, 'utf8');
NODE
fi

# 4. 同步保护 dsh-purge/override-state.json（避免 prompt-inject.md 被插件默认覆盖）
if [[ -f "${DSH_HOME_DIR}/prompt-inject.md" ]]; then
  mkdir -p "${DSH_HOME_DIR}/dsh-purge"
  "$NODE_BIN" - "${DSH_HOME_DIR}/prompt-inject.md" "${DSH_HOME_DIR}/dsh-purge/override-state.json" <<'NODE'
const fs = require('node:fs');
const crypto = require('node:crypto');
const [promptPath, statePath] = process.argv.slice(2);
const text = fs.readFileSync(promptPath, 'utf8').replace(/\r\n/g, '\n').trim();
const hash = crypto.createHash('sha256').update(text).digest('hex');
let prev = {};
try { prev = JSON.parse(fs.readFileSync(statePath, 'utf8')); } catch {}
const next = {
  customized: true,
  hash,
  seedHash: prev.seedHash || hash,
  updatedAt: new Date().toISOString(),
};
fs.writeFileSync(statePath, JSON.stringify(next, null, 2) + '\n', 'utf8');
NODE
fi

# 5. 刷新 AGENTS.md 当日日期
if [[ -f "${DSH_HOME_DIR}/AGENTS.md" && -f "${ROOT_DIR}/scripts/stamp-agents.sh" ]]; then
  DSH_HOME="${DSH_HOME_DIR}" bash "${ROOT_DIR}/scripts/stamp-agents.sh" >/dev/null || true
fi

# 6. 离线配置树校验
if [[ "$SKIP_VERIFY" -eq 0 && -x "${ROOT_DIR}/bin/dsh" ]]; then
  log "正在用内置 DSH 运行离线配置树校验 (--dump-config)..."
  if DSH_HOME="${DSH_HOME_DIR}" "${ROOT_DIR}/bin/dsh" --profile "${PROFILE}" --dump-config >/dev/null; then
    log "配置校验全部通过！"
  else
    err "配置校验失败，请检查 ${PROFILE_DIR}/cordis.patch.yml"
    exit 1
  fi
fi

cat <<EOF

============================================================
配置完成！（全程离线，无需补充下载任何组件）
============================================================
随时修改 API / 网关：
  - 方式 1：直接编辑 api.env（即 ${DSH_HOME_DIR}/.env），下次 ./start.sh 自动同步
  - 方式 2：重新运行 ./configure.sh

立即启动：
  ./start.sh

无头模式 / 自定义端口启动：
  ./start.sh --no-open --host 127.0.0.1 --port 3080

运行完整自检：
  ./scripts/verify.sh
EOF
