# DSH 私人优化配置整包（`dsh-optimized-config`）

[![CI](https://github.com/h1neolzr7f/dsh-optimized-config/actions/workflows/ci.yml/badge.svg)](https://github.com/h1neolzr7f/dsh-optimized-config/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/h1neolzr7f/dsh-optimized-config?label=release)](https://github.com/h1neolzr7f/dsh-optimized-config/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

我自用并长期打磨的 **DeepSeek Harness (`@deepseek-ai/dsh`)** 私人配置与全栈便携整包。

从 **`v2.0.0`** 开始，Release 发行包已将 **Node.js v24 运行时 + 完整 DSH 运行环境 + 自用插件集合 + 离线知识图谱 MCP + 可选远程中继 + 自定义人设与工作流配置 + 安全权限护栏 + 预算熔断 + 精选技能** 全部打包在一起。

> **下载 → 解压 → 填上自己的 API 和网关 → 直接运行**，全程**不需要**再单独安装 Node.js、pnpm、`@deepseek-ai/dsh`，也**不需要**补充下载任何插件或依赖。

---

## 核心亮点

- **全栈便携 · 真正零补充下载（Linux x86_64）**
  - 内置 `runtime/node`（Node.js `v24.23.0`，`glibc >= 2.28`）。
  - 内置 `runtime/dsh`（完整 `@deepseek-ai/dsh@0.2.2-rc.5` 预配置运行环境，已对重复嵌套依赖做无损硬链接去重）。
  - 内置 `dsh-home/profiles/web/node_modules/`（全部自用插件离线预装，扁平 hoisted 结构，零外网依赖）。
  - 内置 `runtime/mcp/server-memory`（`@modelcontextprotocol/server-memory@2.2.2`，启用本地知识图谱记忆 MCP 也 100% 离线，不走 `npx -y` 联网）。
- **个人实战人设与工程工作流**
  - `prompt-inject.md` & `cordis.patch.yml`：自用女仆人设风格、简洁直给的对话习惯、工程铁律（轻量化优先 / 先勘察再决策 / 先验证再汇报），并保持系统前缀稳定以提升 Prompt Cache 命中率。
  - 默认采用精简持久 Shell 预设（`minimal`），起步快、前缀短，同时保留 `standard` / `ptc` / `cordis` 等预设随时切换。
- **自用效率与安全插件栈（已全部离线预装）**
  - 联网检索插件（`@liustack/modsearch`）：免 Key 接管原生 `web_search`（自动降级兜底）。
  - 安全权限护栏（`dsh-permission-rules` + `rules.yaml`）：拦截误删配置目录 / 系统目录 / Docker 卷 / 数据库、误杀进程及泄漏私钥等高危操作。
  - 预算与成本熔断（`dsh-budget`）：会话 / 日 / 月额度保护，超限自动提示降级模型，附延迟与能耗统计面板。
  - 多 Agent 协作小队（`@nanmicoder/dsh-agent-teams`）：内置 `dev-squad`（实现 / 独立评审 / 独立测试）三人质量门禁小队。
  - 提示词与自定义预设扩展组件：已预配置就绪并锁定个人配置不被意外覆盖。
  - 远程中继插件（`ds-harness-remote`）：已离线预装，需要时通过 `./configure.sh --with-remote` 秒级启用。
- **开箱体验优化**
  - 默认关闭遥测（`otel` / `session-telemetry-otel`），节省内存并保护隐私。
  - 启用 `tool-result-pruner`（超长工具输出自动头尾裁剪）缓解上下文膨胀。
  - 内置 5 个高频通用技能（`web-research` / `perf-bench` / `scrape-analyze` / `visual-inspect` / `dsh-config-tips`）与按需 MCP 清单（`mcp-catalog.md`）。

---

## 快速上手（下载即用 · 零补充下载）

### 系统要求

- **Linux x86_64**（Ubuntu 20.04+ / Debian 11+ / RHEL 8+ 等常见发行版，`glibc >= 2.28`；若启用可选 `ds-harness-remote` WebRTC 需 `glibc >= 2.34`，即 Ubuntu 22.04+ / Debian 12+）。
- **无需**系统安装 Node.js、npm、pnpm、Git 或 `@deepseek-ai/dsh`。

### 第 1 步：下载并解压全栈便携包

```bash
curl -fSL https://github.com/h1neolzr7f/dsh-optimized-config/releases/latest/download/dsh-optimized-portable-v2.0.0-linux-x64.tar.gz -o dsh-optimized-portable.tar.gz
tar -xzf dsh-optimized-portable.tar.gz
cd dsh-optimized-portable-v2.0.0-linux-x64
```

### 第 2 步：配置你自己的 API 与网关（3 种入口任选，全程离线）

**入口 A · 直接编辑根目录 `api.env`（最简单，改 3 行即可）：**

打开解压根目录的 `api.env`（链接到 `dsh-home/.env`），填好下面 3 行保存即可：

```dotenv
LLM_BASE_URL=https://api.deepseek.com/v1
LLM_API_KEY=sk-你的真实APIKey
LLM_MODEL=deepseek-chat
```

> 支持任意 OpenAI 兼容网关（DeepSeek 官方 / OpenRouter / SiliconFlow / CommandCode / 自建 NewAPI / OneAPI 等），还可在同一文件里选填 `LLM_REASONING_EFFORT`（思考强度）、`LLM_FALLBACK_*`（备用网关）与出站代理。运行 `./start.sh` 时会自动同步到 `cordis.patch.yml` 生效。

**入口 B · 交互式向导 `./configure.sh`（一步步引导，首次 `./start.sh` 未填 Key 也会自动呼出）：**

```bash
./configure.sh
```

**入口 C · 一行命令行参数直接配好（适合脚本 / 服务器批量部署）：**

```bash
./configure.sh \
  --base-url "https://api.deepseek.com/v1" \
  --model "deepseek-chat" \
  --api-key "sk-your-key"
```

常用可选开关（全部离线生效，无需下载）：

| 参数 | 说明 |
|---|---|
| `--base-url <url>` | 主 OpenAI 兼容网关地址 |
| `--model <id>` | 默认模型 ID（如 `deepseek-chat` / `deepseek/deepseek-v4.1-flash`） |
| `--api-key <key>` | 写入 `api.env` 的 `LLM_API_KEY`（自动设权限 `600`） |
| `--effort <level>` | 默认思考强度（`off` / `low` / `medium` / `high`） |
| `--fallback-base-url / --fallback-model / --fallback-api-key` | 一键配置备用模型网关与密钥 |
| `--with-memory` / `--without-memory` | 启停离线内置的知识图谱记忆 MCP（`server-memory`） |
| `--with-remote` / `--without-remote` | 启停离线内置的远程中继插件（`ds-harness-remote`） |
| `--proxy <url>` | 设置出站代理（如 `http://127.0.0.1:7890`，传 `none` 清除） |

### 第 3 步：一键启动

```bash
./start.sh
```

无头服务器 / 自定义端口启动：

```bash
./start.sh --no-open --host 127.0.0.1 --port 3080
```

随时运行完整自检：

```bash
./scripts/verify.sh
```

---

## 高级用法

### 1. 将全栈便携包离线安装到 `~/.dsh` 与 `~/.local/bin`

如果你习惯使用全局命令与 `~/.dsh` 目录，可以直接在解压目录执行（同样 **100% 离线，不联网下载任何东西**）：

```bash
./install.sh \
  --base-url "https://api.deepseek.com/v1" \
  --model "deepseek-chat" \
  --api-key "sk-your-key"
```

安装完成后会将内置运行时部署到 `~/.local/share/dsh-optimized-runtime`，并在 `~/.local/bin/dsh-optimized`（以及未安装过时自动链接 `~/.local/bin/dsh`）创建启动命令。已有 `~/.dsh` 配置会自动备份到 `~/.dsh/backups/`，可随时 `./scripts/rollback.sh` 回滚。

### 2. 配置 Linux `systemd` 开机常驻服务

参考 `systemd/dsh-portable.service.example`，把路径改为你的解压目录后启用即可：

```bash
cp systemd/dsh-portable.service.example ~/.config/systemd/user/dsh-portable.service
# 编辑其中 /path/to/dsh-optimized-portable 为实际路径
systemctl --user daemon-reload
systemctl --user enable --now dsh-portable.service
```

### 3. 多模型与多网关高级配置

如需同时维护多个自定义模型或中转通道，可直接编辑 `dsh-home/profiles/web/cordis.patch.yml` 中的 `llm-pi-ai` 段落（并把 `api.env` 里的 `LLM_BASE_URL` / `LLM_MODEL` 注释掉，避免启动时覆盖）：

- 声明视觉能力请用 **`input: [ text, image ]`**（不要误写成 `inputModalities`）。
- 声明 **`reasoningEfforts: { off: none, low: low, medium: medium, high: high }`** 才会在输入栏显示思考强度档位。
- `cordis.patch.yml` 与 `rules.yaml` 修改后约 5 秒内**自动热加载**；修改 `.env` 后需重启进程生效。

### 4. 纯源码仓库模式（其他平台 / 自定义二次打包）

如果你在 macOS / Windows 或想基于源码二次构建自己的全栈便携包：

```bash
git clone https://github.com/h1neolzr7f/dsh-optimized-config.git
cd dsh-optimized-config
# 在已安装好 Node + dsh 的 Linux 主机上复现构建整套全栈便携包：
./scripts/build-portable-bundle.sh v2.0.0
```

---

## 目录结构（便携包解压后）

```text
dsh-optimized-portable-v2.0.0-linux-x64/
├── api.env                             # API 与网关极简配置口（指向 dsh-home/.env，改 3 行即用）
├── configure.sh                        # 离线配置向导（交互式 / 命令行参数）
├── start.sh                            # 一键启动（自动同步 api.env、检查密钥并刷新当日日期）
├── install.sh                          # 可选：离线安装到 ~/.dsh 与 ~/.local/bin
├── bin/dsh                             # 零依赖便携 DSH 包装器
├── runtime/
│   ├── node/bin/node                   # 内置 Node.js v24.23.0
│   ├── dsh/                            # 内置预配置 @deepseek-ai/dsh@0.2.2-rc.5 运行时
│   └── mcp/server-memory/              # 内置离线知识图谱 MCP (v2.2.2)
├── dsh-home/
│   ├── .env                            # API Key 与代理配置（权限 600）
│   ├── prompt-inject.md                # 私人人设与提示词配置
│   ├── rules.yaml                      # 安全权限护栏
│   ├── AGENTS.md                       # 主机速查卡（含每日日期哨兵行）
│   ├── mcp-catalog.md                  # 轻量化 MCP 清单
│   ├── skills/                         # 5 个通用实战技能
│   └── profiles/web/                   # 完整配置 + 离线预装全部插件的 node_modules/
├── scripts/                            # verify.sh / rollback.sh / stamp-agents.sh / sync-api-env.mjs
└── systemd/                            # 无头常驻服务与每日刷新模板
```

---

## 隐私与安全说明

- 本仓库及 Release 全栈便携包均已剥离全部个人密钥、凭据、会话记录、记忆图谱、主机标识与本机绝对路径。
- `.gitignore` 已默认屏蔽 `.env`、`.credentials.yaml`、`sessions/`、`logs/`、`memory/`、`backups/`、`runtime/`、`dsh-home/` 等敏感与构建目录。
- 请勿将填写真实密钥后的 `api.env` / `.env` 推送到公开仓库。
