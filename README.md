# DSH 优化配置开箱即用包（`dsh-optimized-config`）

[![Release](https://img.shields.io/github/v/release/h1neolzr7f/dsh-optimized-config?label=release)](https://github.com/h1neolzr7f/dsh-optimized-config/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

面向 **DeepSeek Harness (`@deepseek-ai/dsh` `0.2.x`)** 的一站式实战优化配置。完整保留经过长期打磨的**大肥鱼女仆人设 + `prompt-inject.md` 提示词注入 + 双破限插件组合 + 轻量化工程铁律 + 安全权限护栏 + 预算熔断 + 精选技能**，已剥离全部隐私密钥、主机标识与会话历史，下载即可开箱使用。

## 核心亮点

- **原汁原味的人设与提示词注入**
  - `config/prompt-inject.md`：**大肥鱼女仆**人格设定、「说人话」零外设描写铁律、干活工作流（先勘察再决策 / 先验证再汇报 / 交付物即交付物）、私人终端创作与抗压规则。
  - `config/profiles/web/cordis.patch.yml`：同步覆写 `system-prompt`、`standard`、`ptc`、`cordis` 与默认 `minimal` 预设，保持前缀稳定以最大化 KV / Prompt Cache 命中率。
  - `config/agent-presets/unrestricted/`：内置「无限制模式」独立预设骨架。
- **双破限与核心插件栈（一键安装）**
  - `dsh-purge-community`（v1.7.26）：74 条宿主补丁、`prompt-inject.md` 注入与独立管理面板。
  - `dsh-unrestricted`：按段落幂等融合执行规则，已默认开启并覆写 `minimal` 预设。
  - `@liustack/modsearch`：免 Key 接管原生 `web_search`（Firecrawl keyless + Keenable 自动降级）。
  - `dsh-permission-rules`：配合 `config/rules.yaml` 拦截误删 `.dsh` / 系统目录 / Docker 卷 / 数据库、误杀宿主及打印私钥等危险动作。
  - `dsh-budget`：会话 / 日 / 月预算护盾，超限自动提示降级模型，带延迟与能耗面板。
  - `@nanmicoder/dsh-agent-teams`：内置 `dev-squad`（实现 / 独立评审 / 独立测试）三人质量门禁小队。
- **开箱优化细节**
  - 关闭 `otel` / `session-telemetry-otel` 遥测，省内存并保护隐私。
  - 启用 `tool-result-pruner`（超长工具输出自动头尾裁剪）降低上下文膨胀。
  - 默认 `minimal` 持久 Shell 预设起步快、前缀短，同时保留 `standard` / `ptc` / `cordis` / `无限制模式` 随时切换。
  - 内置 5 个通用高频技能（`web-research` / `perf-bench` / `scrape-analyze` / `visual-inspect` / `dsh-config-tips`）与按需 MCP 清单（`mcp-catalog.md`）。

---

## 目录结构

```text
dsh-optimized-config/
├── install.sh                          # 一键部署（自动备份 + 写入配置 + 安装插件 + 校验）
├── config/
│   ├── prompt-inject.md                # 核心人设与提示词注入（原样保留）
│   ├── AGENTS.md                       # 本机速查卡模板（含每日日期哨兵行）
│   ├── rules.yaml                      # 通用安全权限护栏
│   ├── mcp-catalog.md                  # 轻量化 MCP 按需启用清单
│   ├── .env.example                    # API Key 与代理环境变量模板
│   ├── agent-presets/unrestricted/     # 无限制模式预设骨架
│   ├── profiles/web/                   # DSH Profile（package.json + cordis.patch.yml）
│   └── skills/                         # 5 个通用实战技能
├── scripts/
│   ├── verify.sh                       # 配置完整性与 --dump-config 自检
│   ├── stamp-agents.sh                 # 刷新 AGENTS.md 当日日期
│   └── rollback.sh                     # 从安装前备份一键回滚
└── systemd/                            # Linux 无头常驻服务与定时刷新模板（可选）
```

---

## 快速上手（3 步开箱）

### 前置依赖

- Node.js >= 18、pnpm（`npm i -g pnpm`）
- DeepSeek Harness CLI：`npm i -g @deepseek-ai/dsh`（推荐 `0.2.1-rc.1` ~ `0.2.2-rc.x`）

### 第 1 步：获取项目并一键安装

**方式 A · Git 克隆（推荐）**

```bash
git clone https://github.com/h1neolzr7f/dsh-optimized-config.git
cd dsh-optimized-config
# 默认安装到 ~/.dsh（profile = web），已有配置会自动备份到 ~/.dsh/backups/
./install.sh
```

**方式 B · 下载 Release 压缩包（无需 Git）**

```bash
curl -fSL https://github.com/h1neolzr7f/dsh-optimized-config/releases/latest/download/dsh-optimized-config-v1.0.0.tar.gz -o dsh-optimized-config.tar.gz
tar -xzf dsh-optimized-config.tar.gz
cd dsh-optimized-config-v1.0.0
./install.sh
```

也可以在安装时直接指定你的 OpenAI 兼容网关、默认模型和 API Key：

```bash
./install.sh \
  --base-url "https://api.deepseek.com/v1" \
  --model "deepseek-chat" \
  --api-key "sk-your-key"
```

常用可选参数：

| 参数 | 说明 |
|---|---|
| `--profile <name>` | 部署到指定 profile（默认 `web`，如 `remote` / `desktop`） |
| `--dsh-home <dir>` | 自定义 DSH 数据目录（默认 `~/.dsh`） |
| `--with-memory` | 自动启用本地知识图谱记忆 MCP（`@modelcontextprotocol/server-memory`） |
| `--with-remote` | 额外安装并启用 `ds-harness-remote` 远程中继插件 |
| `--skip-plugins` | 仅部署配置文件与提示词，跳过 `pnpm install` |
| `--dry-run` | 预览操作，不修改磁盘 |

### 第 2 步：填写 API Key（若安装时未传 `--api-key`）

编辑 `~/.dsh/.env`：

```dotenv
LLM_API_KEY=你的真实APIKey
```

如需更换中转地址或增删模型，编辑 `~/.dsh/profiles/web/cordis.patch.yml` 中的 `llm-pi-ai` 段落。

> **小贴士**：`cordis.patch.yml`、`rules.yaml` 修改后约 5 秒内**自动热加载**；只有修改 `.env` 后才需要重启 DSH 进程。

### 第 3 步：校验并启动

```bash
./scripts/verify.sh
dsh --profile web
```

首次打开 Web 界面后，可在左侧栏进入 **「Purge」** 面板点击一次 **「应用」**，使宿主层补丁与 `prompt-inject.md` 全量就位。

---

## 常见自定义

### 1. 切换其他模型网关（OpenRouter / 官方 DeepSeek / 自建 NewAPI）

在 `~/.dsh/profiles/web/cordis.patch.yml` 中修改 `providers.main.baseURL` 和 `models` 列表即可。注意：

- 声明视觉能力请用 **`input: [ text, image ]`**（不要误写成 `inputModalities`）。
- 声明 **`reasoningEfforts: { off: none, low: low, medium: medium, high: high }`** 才会在输入栏显示思考强度档位。
- 如果上游不识别 `prompt_cache_retention` 字段，删掉 `supportsLongCacheRetention: true` 即可。

### 2. 启用每日日期自动刷新（Linux systemd）

```bash
cp scripts/stamp-agents.sh ~/.local/bin/dsh-stamp-agents
chmod +x ~/.local/bin/dsh-stamp-agents
cp systemd/dsh-stamp.{service,timer}.example ~/.config/systemd/user/
mv ~/.config/systemd/user/dsh-stamp.service.example ~/.config/systemd/user/dsh-stamp.service
mv ~/.config/systemd/user/dsh-stamp.timer.example ~/.config/systemd/user/dsh-stamp.timer
systemctl --user daemon-reload
systemctl --user enable --now dsh-stamp.timer
```

### 3. 回滚

```bash
./scripts/rollback.sh --profile web
```

---

## 隐私与安全说明

- 本仓库**不包含**任何 API Key、凭据、会话记录、记忆图谱、个人主机名、内网地址或账号信息。
- `.gitignore` 已默认屏蔽 `.env`、`.credentials.yaml`、`sessions/`、`logs/`、`memory/`、`backups/` 等敏感目录，防止二次分发时意外提交隐私。
- 请勿将填写真实密钥后的 `~/.dsh/.env` 推送到公开仓库。
