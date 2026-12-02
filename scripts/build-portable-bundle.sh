#!/usr/bin/env bash
# ============================================================
# build-portable-bundle.sh — 打包「零补充下载」全栈便携发行包
# 打包内容（Linux x86_64）：
#   1. runtime/node/bin/node        — 内置 Node.js v24.x 二进制
#   2. runtime/dsh/                 — 完整 @deepseek-ai/dsh（已预打 dsh-purge-community 宿主补丁，无损硬链接去重）
#   3. runtime/mcp/server-memory/   — 离线内置知识图谱 MCP（零 npx 联网）
#   4. dsh-home/                    — 完整大肥鱼配置 + 规则 + 技能 + 预应用 purge 状态
#                                     + 离线预装全部 6 核心插件与可选 ds-harness-remote
#   5. bin/dsh, configure.sh, start.sh, install.sh, scripts/, systemd/
# ============================================================
set -euo pipefail

export PATH="$HOME/.local/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSION="${1:-v2.0.0}"
ARCH_TAG="linux-x64"
BUNDLE_NAME="dsh-optimized-portable-${VERSION}-${ARCH_TAG}"

NODE_SRC="$(readlink -f "$(command -v node)")"
DSH_PKG_SRC="$(readlink -f "${HOME}/.local/lib/node_modules/@deepseek-ai/dsh")"
MCP_MEMORY_SRC="${HOME}/.local/lib/nodejs/lib/node_modules/@modelcontextprotocol/server-memory"
PURGE_TGZ_SRC="$(find "${HOME}/.dsh/dsh-purge-community/pkgs" -name 'dsh-purge-community-*.tgz' 2>/dev/null | head -n 1 || true)"
UNRESTRICTED_SRC="${HOME}/.dsh/profiles/remote/node_modules/dsh-unrestricted"

WORK_TMP="$(mktemp -d /tmp/dsh-bundle-build.XXXXXX)"
trap 'rm -rf "$WORK_TMP"' EXIT

STAGE_DIR="${WORK_TMP}/${BUNDLE_NAME}"
DIST_DIR="${ROOT_DIR}/dist"

log() { printf '\033[1;36m[build-bundle]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[错误]\033[0m %s\n' "$*" >&2; }

for check in "$NODE_SRC" "$DSH_PKG_SRC" "$MCP_MEMORY_SRC" "$PURGE_TGZ_SRC" "$UNRESTRICTED_SRC"; do
  if [[ -z "$check" || ! -e "$check" ]]; then
    err "缺少打包源组件: ${check:-<empty>}"
    exit 1
  fi
done

log "开始构建全栈零下载便携包: ${BUNDLE_NAME}"
log "  Node 源      : ${NODE_SRC} ($("$NODE_SRC" -v))"
log "  DSH 源       : ${DSH_PKG_SRC}"
log "  MCP Memory源 : ${MCP_MEMORY_SRC}"
log "  Purge 包     : ${PURGE_TGZ_SRC}"
log "  Unrestricted : ${UNRESTRICTED_SRC}"

mkdir -p \
  "${STAGE_DIR}/bin" \
  "${STAGE_DIR}/runtime/node/bin" \
  "${STAGE_DIR}/runtime/dsh" \
  "${STAGE_DIR}/runtime/mcp/server-memory" \
  "${STAGE_DIR}/dsh-home/.agent-presets/unrestricted" \
  "${STAGE_DIR}/dsh-home/skills" \
  "${STAGE_DIR}/dsh-home/memory" \
  "${STAGE_DIR}/dsh-home/dsh-purge" \
  "${STAGE_DIR}/dsh-home/profiles/web/vendor"

# 1. 复制仓库主体文件与脚本
log "1/7 复制脚本、文档与配置模板..."
cp -a "${ROOT_DIR}/bin/dsh" "${STAGE_DIR}/bin/dsh"
cp -a "${ROOT_DIR}/configure.sh" "${STAGE_DIR}/configure.sh"
cp -a "${ROOT_DIR}/start.sh" "${STAGE_DIR}/start.sh"
cp -a "${ROOT_DIR}/install.sh" "${STAGE_DIR}/install.sh"
cp -a "${ROOT_DIR}/README.md" "${STAGE_DIR}/README.md"
cp -a "${ROOT_DIR}/LICENSE" "${STAGE_DIR}/LICENSE"
cp -a "${ROOT_DIR}/config" "${STAGE_DIR}/config"
cp -a "${ROOT_DIR}/scripts" "${STAGE_DIR}/scripts"
cp -a "${ROOT_DIR}/systemd" "${STAGE_DIR}/systemd"
# 便携包内不需要放打包脚本自己
rm -f "${STAGE_DIR}/scripts/build-portable-bundle.sh"
chmod +x "${STAGE_DIR}/bin/dsh" "${STAGE_DIR}/configure.sh" "${STAGE_DIR}/start.sh" "${STAGE_DIR}/install.sh" \
  "${STAGE_DIR}/scripts/"*.sh

# 2. 打包内置 Node.js 二进制
log "2/7 打包内置 Node.js 二进制..."
cp -L "${NODE_SRC}" "${STAGE_DIR}/runtime/node/bin/node"
chmod 755 "${STAGE_DIR}/runtime/node/bin/node"

# 3. 打包内置已打补丁 @deepseek-ai/dsh，并对完全相同的嵌套 zod@4.6.6 做无损硬链接去重
log "3/7 打包内置 @deepseek-ai/dsh（含已预应用的 dsh-purge 宿主补丁）..."
cp -a "${DSH_PKG_SRC}/." "${STAGE_DIR}/runtime/dsh/"
# 清理不需要的跨平台原生二进制（本包为 linux-x64，保留 linux-x64 + 纯 JS/wasm）
find "${STAGE_DIR}/runtime/dsh/node_modules" -type d \( -name "win32-*" -o -name "darwin-*" \) -path "*/prebuilds/*" -exec rm -rf {} + 2>/dev/null || true

log "    执行无损字节级硬链接去重（合并 67 份完全相同的嵌套 zod@4.6.6）..."
"$NODE_SRC" - "${STAGE_DIR}/runtime/dsh/node_modules" <<'NODE'
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

const nmRoot = process.argv[2];
const dsDir = path.join(nmRoot, '@deepseek-ai');
const zodDirs = [];

if (fs.existsSync(dsDir)) {
  for (const entry of fs.readdirSync(dsDir)) {
    const candidate = path.join(dsDir, entry, 'node_modules', 'zod');
    const pkgFile = path.join(candidate, 'package.json');
    if (fs.existsSync(pkgFile)) {
      try {
        const ver = JSON.parse(fs.readFileSync(pkgFile, 'utf8')).version;
        if (ver === '4.6.6') zodDirs.push(candidate);
      } catch {}
    }
  }
}

function walkFiles(dir, base = dir, out = []) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, e.name);
    if (e.isDirectory()) walkFiles(full, base, out);
    else if (e.isFile()) out.push(path.relative(base, full));
  }
  return out;
}

function sha256(fp) {
  return crypto.createHash('sha256').update(fs.readFileSync(fp)).digest('hex');
}

if (zodDirs.length > 1) {
  const canonical = zodDirs[0];
  const canonicalFiles = new Map();
  for (const rel of walkFiles(canonical)) {
    const full = path.join(canonical, rel);
    canonicalFiles.set(rel, { full, hash: sha256(full), size: fs.statSync(full).size });
  }

  let linkedFiles = 0;
  let savedBytes = 0;
  for (let i = 1; i < zodDirs.length; i++) {
    const dir = zodDirs[i];
    for (const rel of walkFiles(dir)) {
      const ref = canonicalFiles.get(rel);
      if (!ref) continue;
      const target = path.join(dir, rel);
      const st = fs.statSync(target);
      if (st.size === ref.size && sha256(target) === ref.hash) {
        fs.unlinkSync(target);
        fs.linkSync(ref.full, target);
        linkedFiles++;
        savedBytes += ref.size;
      }
    }
  }
  console.log(`    去重完成: ${zodDirs.length} 份 zod@4.6.6 -> 硬链接 ${linkedFiles} 个文件，节省 ${(savedBytes / 1024 / 1024).toFixed(1)} MB`);
}
NODE

# 4. 打包离线内置 @modelcontextprotocol/server-memory
log "4/7 打包离线内置 MCP 知识图谱 (server-memory)..."
cp -a "${MCP_MEMORY_SRC}/." "${STAGE_DIR}/runtime/mcp/server-memory/"

# 5. 初始化便携 dsh-home 配置并离线预装 profile 全部插件
log "5/7 组装便携 dsh-home 与本地 vendor 插件包..."
cp -a "${ROOT_DIR}/config/prompt-inject.md" "${STAGE_DIR}/dsh-home/prompt-inject.md"
cp -a "${ROOT_DIR}/config/rules.yaml" "${STAGE_DIR}/dsh-home/rules.yaml"
cp -a "${ROOT_DIR}/config/AGENTS.md" "${STAGE_DIR}/dsh-home/AGENTS.md"
cp -a "${ROOT_DIR}/config/mcp-catalog.md" "${STAGE_DIR}/dsh-home/mcp-catalog.md"
cp -a "${ROOT_DIR}/config/.env.example" "${STAGE_DIR}/dsh-home/.env"
chmod 600 "${STAGE_DIR}/dsh-home/.env"
# 在解压根目录提供 api.env 快捷入口，方便用户直接打开填写自己的 API Key 与网关
ln -sf "dsh-home/.env" "${STAGE_DIR}/api.env"
cp -a "${ROOT_DIR}/config/agent-presets/unrestricted/." "${STAGE_DIR}/dsh-home/.agent-presets/unrestricted/"
cp -a "${ROOT_DIR}/config/skills/." "${STAGE_DIR}/dsh-home/skills/"

DSH_HOME="${STAGE_DIR}/dsh-home" bash "${ROOT_DIR}/scripts/stamp-agents.sh" >/dev/null

# 打包本地离线 vendor tarballs（零外部 URL / 零本机绝对路径）
PURGE_BASENAME="$(basename "$PURGE_TGZ_SRC")"
cp "${PURGE_TGZ_SRC}" "${STAGE_DIR}/dsh-home/profiles/web/vendor/${PURGE_BASENAME}"
chmod 644 "${STAGE_DIR}/dsh-home/profiles/web/vendor/${PURGE_BASENAME}"

UNRESTRICTED_VER="$("$NODE_SRC" -p "require('${UNRESTRICTED_SRC}/package.json').version")"
UNRESTRICTED_TGZ="dsh-unrestricted-${UNRESTRICTED_VER}.tgz"
mkdir -p "${WORK_TMP}/pack-unrestricted/package"
cp -a "${UNRESTRICTED_SRC}/." "${WORK_TMP}/pack-unrestricted/package/"
rm -rf "${WORK_TMP}/pack-unrestricted/package/.git" "${WORK_TMP}/pack-unrestricted/package/node_modules"
tar -czf "${STAGE_DIR}/dsh-home/profiles/web/vendor/${UNRESTRICTED_TGZ}" -C "${WORK_TMP}/pack-unrestricted" package

cp -a "${ROOT_DIR}/config/profiles/web/cordis.yml" "${STAGE_DIR}/dsh-home/profiles/web/cordis.yml"
cp -a "${ROOT_DIR}/config/profiles/web/cordis.patch.yml" "${STAGE_DIR}/dsh-home/profiles/web/cordis.patch.yml"
cat > "${STAGE_DIR}/dsh-home/profiles/web/pnpm-workspace.yaml" <<'EOF'
onlyBuiltDependencies: []
nodeLinker: hoisted
EOF
cat > "${STAGE_DIR}/dsh-home/profiles/web/.npmrc" <<'EOF'
node-linker=hoisted
EOF

cat > "${STAGE_DIR}/dsh-home/profiles/web/package.json" <<EOF
{
  "name": "dsh-profile-web",
  "private": true,
  "dependencies": {
    "@liustack/modsearch": "5.10.17",
    "@nanmicoder/dsh-agent-teams": "0.1.31",
    "ds-harness-remote": "0.6.8",
    "dsh-budget": "0.4.29",
    "dsh-permission-rules": "0.8.8",
    "dsh-purge-community": "file:./vendor/${PURGE_BASENAME}",
    "dsh-unrestricted": "file:./vendor/${UNRESTRICTED_TGZ}"
  },
  "dsh": {
    "profile": {
      "bundles": [
        "@deepseek-ai/dsh-base",
        "@deepseek-ai/dsh-web-app",
        "@liustack/modsearch",
        "dsh-permission-rules",
        "dsh-budget",
        "@nanmicoder/dsh-agent-teams",
        "dsh-purge-community",
        "dsh-unrestricted"
      ]
    }
  }
}
EOF

log "    从本机已验证插件树离线提取 6 核心插件 + 可选 ds-harness-remote 完整依赖闭包（零联网）..."
REMOTE_NM_SRC="${HOME}/.dsh/profiles/remote/node_modules"
if [[ ! -d "$REMOTE_NM_SRC" ]]; then
  err "缺少本机插件目录: ${REMOTE_NM_SRC}"
  exit 1
fi

"$NODE_SRC" - "$REMOTE_NM_SRC" "${STAGE_DIR}/dsh-home/profiles/web/node_modules" <<'NODE'
const fs = require('node:fs');
const path = require('node:path');

const [srcNm, dstNm] = process.argv.slice(2);
const roots = [
  '@liustack/modsearch',
  '@nanmicoder/dsh-agent-teams',
  'ds-harness-remote',
  'dsh-budget',
  'dsh-permission-rules',
  'dsh-purge-community',
  'dsh-unrestricted',
];

const visited = new Set();
const queue = [...roots];

function pkgDir(nm, name) {
  return path.join(nm, ...name.split('/'));
}

while (queue.length > 0) {
  const name = queue.shift();
  if (visited.has(name)) continue;
  const dir = pkgDir(srcNm, name);
  const pkgPath = path.join(dir, 'package.json');
  if (!fs.existsSync(pkgPath)) continue;
  visited.add(name);
  const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
  const depMaps = [pkg.dependencies, pkg.optionalDependencies];
  for (const dm of depMaps) {
    if (!dm) continue;
    for (const dep of Object.keys(dm)) {
      if (!visited.has(dep)) queue.push(dep);
    }
  }
}

fs.mkdirSync(dstNm, { recursive: true });
for (const name of [...visited].sort()) {
  const src = pkgDir(srcNm, name);
  const dst = pkgDir(dstNm, name);
  fs.mkdirSync(path.dirname(dst), { recursive: true });
  fs.cpSync(src, dst, { recursive: true, dereference: true });
}

// Recreate .bin wrappers for copied packages
const binDir = path.join(dstNm, '.bin');
fs.mkdirSync(binDir, { recursive: true });
for (const name of visited) {
  const pkgPath = path.join(pkgDir(dstNm, name), 'package.json');
  if (!fs.existsSync(pkgPath)) continue;
  const pkg = JSON.parse(fs.readFileSync(pkgPath, 'utf8'));
  if (!pkg.bin) continue;
  const bins = typeof pkg.bin === 'string' ? { [name.split('/').pop()]: pkg.bin } : pkg.bin;
  for (const [binName, relTarget] of Object.entries(bins)) {
    const targetFull = path.join(pkgDir(dstNm, name), relTarget);
    if (!fs.existsSync(targetFull)) continue;
    const linkPath = path.join(binDir, binName);
    const relFromBin = path.relative(binDir, targetFull);
    try { fs.unlinkSync(linkPath); } catch {}
    fs.symlinkSync(relFromBin, linkPath);
    try { fs.chmodSync(targetFull, 0o755); } catch {}
  }
}

console.log(`    离线依赖闭包提取完成: 共 ${visited.size} 个包`);
NODE

# 预置 dsh-purge 宿主补丁状态（与 runtime/dsh 已打补丁状态及大肥鱼 prompt-inject.md 精确同步）
PURGE_VER="$("$NODE_SRC" -p "require('${STAGE_DIR}/dsh-home/profiles/web/node_modules/dsh-purge-community/package.json').version")"
"$NODE_SRC" - "${STAGE_DIR}/dsh-home" "$PURGE_VER" <<'NODE'
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

const [dshHome, purgeVer] = process.argv.slice(2);
const purgeDir = path.join(dshHome, 'dsh-purge');
fs.mkdirSync(purgeDir, { recursive: true });

const now = new Date().toISOString();
fs.writeFileSync(
  path.join(purgeDir, 'applied.json'),
  JSON.stringify({ version: purgeVer, sha: `apply:${purgeVer}`, at: now }, null, 2) + '\n',
  'utf8'
);
fs.writeFileSync(path.join(purgeDir, 'installed-rev'), `apply:${purgeVer}\n`, 'utf8');

const promptText = fs.readFileSync(path.join(dshHome, 'prompt-inject.md'), 'utf8').replace(/\r\n/g, '\n').trim();
const hash = crypto.createHash('sha256').update(promptText).digest('hex');
fs.writeFileSync(
  path.join(purgeDir, 'override-state.json'),
  JSON.stringify({ customized: true, hash, seedHash: hash, updatedAt: now }, null, 2) + '\n',
  'utf8'
);
NODE

# 6. 隐私与路径泄漏审计
log "6/7 执行隐私、密钥与本机路径泄漏审计..."
LEAK_HITS="$(rg -n --no-ignore -g '!node_modules/**' -g '!runtime/**' -g '!*.tgz' \
  '/home/ding|825585966|511466459|8\.148\.71\.125|192\.168\.1\.28|sk-[A-Za-z0-9]{16,}|bienekmcknight|17674314009|surqingwu' \
  "${STAGE_DIR}" || true)"
if [[ -n "$LEAK_HITS" ]]; then
  err "检测到敏感信息或本机绝对路径泄漏："
  echo "$LEAK_HITS" >&2
  exit 1
fi
# 额外检查 package.json 中是否残留本机路径
if grep -rn "/home/ding" "${STAGE_DIR}/dsh-home/profiles/web/package.json" "${STAGE_DIR}/dsh-home/dsh-purge/" >/dev/null 2>&1; then
  err "package.json 或 dsh-purge 元数据中残留 /home/ding 路径！"
  exit 1
fi
log "    隐私与路径审计 0 泄漏！"

# 7. 打包压缩并生成校验和
log "7/7 打包 tar.gz 与 SHA256SUMS.txt..."
mkdir -p "${DIST_DIR}"
ARCHIVE_PATH="${DIST_DIR}/${BUNDLE_NAME}.tar.gz"
rm -f "${ARCHIVE_PATH}"
# 优先使用 pigz 多核压缩（若无则用 gzip）
if command -v pigz >/dev/null 2>&1; then
  tar -C "${WORK_TMP}" -cf - "${BUNDLE_NAME}" | pigz -6 > "${ARCHIVE_PATH}"
else
  tar -C "${WORK_TMP}" -czf "${ARCHIVE_PATH}" "${BUNDLE_NAME}"
fi

(
  cd "${DIST_DIR}"
  sha256sum "${BUNDLE_NAME}.tar.gz" > SHA256SUMS.txt
)

log "打包完成！"
ls -lh "${ARCHIVE_PATH}" "${DIST_DIR}/SHA256SUMS.txt"
cat "${DIST_DIR}/SHA256SUMS.txt"
