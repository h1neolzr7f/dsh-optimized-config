#!/usr/bin/env node
/**
 * sync-api-env.mjs
 * 将 $DSH_HOME/.env（即根目录 api.env）中的 API / 网关配置同步到
 * profiles/<profile>/cordis.patch.yml，让用户只需改一个极简文件就能
 * 自由切换任意 OpenAI 兼容网关、模型、思考档位与备用通道。
 */
import fs from 'node:fs';
import path from 'node:path';

const [envPath, patchPath] = process.argv.slice(2);
if (!envPath || !patchPath) {
  console.error('Usage: node sync-api-env.mjs <envPath> <patchPath>');
  process.exit(1);
}

if (!fs.existsSync(envPath) || !fs.existsSync(patchPath)) {
  process.exit(0);
}

function parseEnv(raw) {
  const map = {};
  for (const line of raw.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    const key = trimmed.slice(0, eq).trim();
    let val = trimmed.slice(eq + 1).trim();
    if (
      (val.startsWith('"') && val.endsWith('"') && val.length >= 2) ||
      (val.startsWith("'") && val.endsWith("'") && val.length >= 2)
    ) {
      val = val.slice(1, -1);
    }
    map[key] = val;
  }
  return map;
}

const envRaw = fs.readFileSync(envPath, 'utf8');
// 自动清理 dsh 0.2.2+ 禁止在 .env 中出现的 DSH_* 变量
if (/^DSH_[A-Z0-9_]+=/m.test(envRaw)) {
  const cleaned = envRaw.replace(/^DSH_[A-Z0-9_]+=.*\r?\n?/mg, '');
  fs.writeFileSync(envPath, cleaned, { mode: 0o600 });
}

const env = parseEnv(envRaw);
const baseUrl = (env.LLM_BASE_URL || '').trim();
const modelId = (env.LLM_MODEL || '').trim();
const effort = (env.LLM_REASONING_EFFORT || '').trim();
const visionRaw = (env.LLM_MODEL_VISION || '').trim().toLowerCase();
const vision = visionRaw === 'false' || visionRaw === '0' ? false : true;

const fbUrl = (env.LLM_FALLBACK_BASE_URL || '').trim();
const fbModel = (env.LLM_FALLBACK_MODEL || '').trim();
const fbKey = (env.LLM_FALLBACK_API_KEY || '').trim();

let patch = fs.readFileSync(patchPath, 'utf8');
const original = patch;

if (baseUrl) {
  // 只替换 providers.main 下的 baseURL
  patch = patch.replace(
    /(providers:\s*\n\s*main:[\s\S]*?\n\s*baseURL:\s*).*/,
    `$1${baseUrl}`
  );
  // 非 CommandCode 网关自动关闭 supportsLongCacheRetention，避免严格校验请求体的第三方中转报 400
  const allowLongRetention = /commandcode\.ai/i.test(baseUrl);
  patch = patch.replace(
    /(providers:\s*\n\s*main:[\s\S]*?\n\s*supportsLongCacheRetention:\s*)(true|false)/,
    `$1${allowLongRetention ? 'true' : 'false'}`
  );
}

if (modelId) {
  // 更新默认模型
  patch = patch.replace(
    /(-\s*id:\s*agent-default-model[\s\S]*?\n\s*model:\s*).*/,
    `$1${modelId}`
  );
  // 同步 AgentTeams 小队成员模型（仅 provider: main）
  patch = patch.replace(
    /(provider:\s*main\n\s*model:\s*)\S+/g,
    `$1${modelId}`
  );
  // 若该模型尚未出现在 main.models 列表里，则自动插到首位
  const escaped = modelId.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const mainBlockMatch = patch.match(/providers:\s*\n\s*main:[\s\S]*?(?=\n\s{6}[a-zA-Z0-9_-]+:|\n# |\n- id:)/);
  const hasModelInMain = mainBlockMatch
    ? new RegExp(`^\\s*-\\s*id:\\s*["']?${escaped}["']?\\s*$`, 'm').test(mainBlockMatch[0])
    : false;
  if (!hasModelInMain) {
    const inputLine = vision ? '[ text, image ]' : '[ text ]';
    patch = patch.replace(
      /(providers:\s*\n\s*main:[\s\S]*?\n\s*models:\n)/,
      `$1          - id: ${modelId}\n            name: "${modelId}"\n            contextWindow: 128000\n            input: ${inputLine}\n            reasoningEfforts: { off: none, low: low, medium: medium, high: high }\n`
    );
  }
}

if (effort && ['off', 'low', 'medium', 'high'].includes(effort)) {
  patch = patch.replace(
    /(-\s*id:\s*agent-default-model[\s\S]*?\n\s*reasoningEffort:\s*).*/,
    `$1${effort}`
  );
}

// 同步可选备用网关 fallback provider（幂等管理标记块）
const FB_START = '      # >>> DSH_OPT_FALLBACK_PROVIDER >>>';
const FB_END = '      # <<< DSH_OPT_FALLBACK_PROVIDER <<<';
const fbStripRe = new RegExp(`\\n?${FB_START.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}[\\s\\S]*?${FB_END.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\n?`, 'g');
patch = patch.replace(fbStripRe, '\n');

if (fbUrl && fbModel && fbKey && !fbKey.includes('replace-with-your')) {
  const fbBlock = `
${FB_START}
      fallback:
        displayName: Fallback API
        api: openai-completions
        baseURL: ${fbUrl}
        apiKeyEnv: LLM_FALLBACK_API_KEY
        compat:
          thinkingFormat: openrouter
        cacheRetention: long
        models:
          - id: ${fbModel}
            name: "${fbModel}（备用通道）"
            contextWindow: 128000
            input: [ text, image ]
            reasoningEfforts: { off: none, low: low, medium: medium, high: high }
${FB_END}
`;
  patch = patch.replace(
    /(\n\s*# 如需备用通道)/,
    `${fbBlock}$1`
  );
}

if (patch !== original) {
  fs.writeFileSync(patchPath, patch, 'utf8');
}
