# DSH 优化配置开箱即用包（`dsh-optimized-config`）

[![Release](https://img.shields.io/github/v/release/h1neolzr7f/dsh-optimized-config?label=release)](https://github.com/h1neolzr7f/dsh-optimized-config/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

面向 **DeepSeek Harness (`@deepseek-ai/dsh` `0.2.2-rc.5`)** 的**零补充下载、全栈便携开箱即用包**。

从 **`v2.0.0`** 开始，Release 发行包已将 **Node.js v24 运行时 + 已预打补丁的 `@deepseek-ai/dsh` 本体 + 6 大核心插件 + 可选 `ds-harness-remote` + 离线内置 `mcp-server-memory` + 大肥鱼女仆人设与 `prompt-inject.md` + 安全权限护栏 + 预算熔断 + 精选技能** **整套打包**。

> **下载 → 解压 → 填好网关/API Key → 直接运行**，全程**不需要**额外安装 Node.js、pnpm、`@deepseek-ai/dsh`，**不需要**联网拉取 npm/GitHub 插件，也**不需要**进界面手动点 Purge 应用！

---

## 核心亮点

- **真正零补充下载（All-in-One 便携运行时 · Linux x86_64）**
  - 内置 `runtime/node`（Node.js `v24.23.0`，`glibc >= 2.28`）。
  - 内置 `runtime/dsh`（`@deepseek-ai/dsh@0.2.2-rc.5`，已预先应用 `dsh-purge-community@1.7.26` 全部宿主层补丁，且对重复嵌套依赖做无损硬链接去重）。
  - 内置 `dsh-home/profiles/web/node_modules/`（全部核心插件与可选远程中继离线预装，扁平 hoisted 结构、零外网依赖）。
  - 内置 `runtime/mcp/server-memory`（`@modelcontextprotocol/server-memory@2.2.2`，即使启用知识图谱记忆 MCP 也 100% 离线，无需 `npx -y` 联网下载）。
  - 预置 `dsh-home/dsh-purge/{applied.json,installed-rev,override-state.json}`，已锁定保护 `prompt-inject.md`（`customized: true`），启动即生效。
- **原汁原味的人设与提示词注入**
  - `prompt-inject.md`：**大肥鱼女仆**人格设定、「说人话」零外设描写铁律、干活工作流（先勘察再决策 / 先验证再汇报 / 交付物即交付物）、私人终端创作与抗压规则。
  - `cordis.patch.yml`：同步覆写 `system-prompt`、`standard`、`ptc`、`cordis` 与默认 `minimal` 预设，保持前缀稳定以最大化 KV / Prompt Cache 命中率。
  - `.agent-presets/unrestricted/`：内置「无限制模式」独立预设骨架。
- **双破限与完整插件栈（已全部离线预装）**
  - `dsh-purge-community`（`1.7.26`）：宿主层补丁已预应用、`prompt-inject.md` 注入与独立管理面板。
  - `dsh-unrestricted`（`0.2.17`）：按段落幂等融合执行规则，已默认开启并覆写 `minimal` 预设。
  - `@liustack/modsearch`（`^5.10.17`）：免 Key 接管原生 `web_search`（Firecrawl keyless + Keenable 自动降级）。
  - `dsh-permission-rules`（`^0.8.8`）：配合 `rules.yaml` 拦截误删 `.dsh` / 系统目录 / Docker 卷 / 数据库、误杀宿主及打印私钥等危险动作。
  - `dsh-budget`（`^0.4.29`）：会话 / 日 / 月预算护盾，超限自动提示降级模型，带延迟与能耗面板。
  - `@nanmicoder/dsh-agent-teams`（`0.1.31`）：内置 `dev-squad`（实现 / 独立评审 / 独立测试）三人质量门禁小队。
  - `ds-harness-remote`（`0.6.8`，已离线预装，按需通过 `./configure.sh --with-remote` 秒启用）。
- **开箱优化细节**
  - 默认关闭 `otel` / `session-telemetry-otel` 遥测，省内存并保护隐私。
  - 启用 `tool-result-pruner`（超长工具输出自动头尾裁剪）降低上下文膨胀。
  - 内置 5 个通用高频技能（`web-research` / `perf-bench` / `scrape-analyze` / `visual-inspect` / `dsh-config-tips`）与按需 MCP 清单（`mcp-catalog.md`）。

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

**入口 A · 直接编辑根目录 `api.env`（最傻瓜，改 3 行即可）：**

打开解压根目录的 `api.env`（自动链接 `dsh-home/.env`），填好下面 3 行保存即可：

```dotenv
LLM_BASE_URL=https://api.deepseek.com/v1
LLM_API_KEY=sk-你的真实APIKey
LLM_MODEL=deepseek-chat
```

> 支持任意 OpenAI 兼容网关（DeepSeek 官方 / OpenRouter / SiliconFlow / CommandCode / 自建 NewAPI / OneAPI 等），还可在同一文件里选填 `LLM_REASONING_EFFORT`（思考强度）、`LLM_FALLBACK_*`（备用网关）与出站代理。下次运行 `./start.sh` 时会自动同步进 `cordis.patch.yml` 生效！

**入口 B · 交互式向导 `./configure.sh`（一步步问答，也支持首次 `./start.sh` 自动呼出）：**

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

### 第 3 步：一键启动！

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

如果你习惯使用全局 `dsh` / `dsh-optimized` 命令与 `~/.dsh` 目录，可以直接在解压目录执行（同样 **100% 离线，不联网下载任何东西**）：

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

### 3. 切换其他模型网关 / 手动修改配置

编辑 `dsh-home/profiles/web/cordis.patch.yml` 中的 `llm-pi-ai` 段落：

- 声明视觉能力请用 **`input: [ text, image ]`**（不要误写成 `inputModalities`）。
- 声明 **`reasoningEfforts: { off: none, low: low, medium: medium, high: high }`** 才会在输入栏显示思考强度档位。
- 如果上游不识别 `prompt_cache_retention` 字段，删掉 `supportsLongCacheRetention: true` 即可。
- `cordis.patch.yml` 与 `rules.yaml` 修改后约 5 秒内**自动热加载**；只有修改 `.env` 后才需要重启 DSH 进程。

### 4. 纯源码仓库模式（其他平台 / 自定义二次打包）

如果你在 macOS / Windows 或想基于源码二次构建自己的全栈便携包：

```bash
git clone https://github.com/h1neolzr7f/dsh-optimized-config.git
cd dsh-optimized-config
# 若在已安装好 Node + dsh 的 Linux 主机上，可直接复现构建整套全栈便携包：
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
│   ├── dsh/                            # 内置已预打 Purge 补丁的 @deepseek-ai/dsh@0.2.2-rc.5
│   └── mcp/server-memory/              # 内置离线知识图谱 MCP (v2.2.2)
├── dsh-home/
│   ├── .env                            # API Key 与代理配置（权限 600）
│   ├── prompt-inject.md                # 大肥鱼女仆人设与核心提示词注入
│   ├── rules.yaml                      # 安全权限护栏
│   ├── AGENTS.md                       # 主机速查卡（含每日日期哨兵行）
│   ├── mcp-catalog.md                  # 轻量化 MCP 清单
│   ├── dsh-purge/                      # 预应用标记与 override-state.json 锁定保护
│   ├── .agent-presets/unrestricted/    # 无限制模式预设骨架
│   ├── skills/                         # 5 个通用实战技能
│   └── profiles/web/                   # 完整配置 + 离线预装全部插件的 node_modules/
├── scripts/                            # verify.sh / rollback.sh / stamp-agents.sh
└── systemd/                            # 无头常驻服务与每日刷新模板
```

---

## 隐私与安全说明

- 本仓库及 Release 全栈便携包均通过自动化审计，**不包含**任何 API Key、凭据、会话记录、记忆图谱、个人主机名、本机绝对路径或账号信息。
- `.gitignore` 已默认屏蔽 `.env`、`.credentials.yaml`、`sessions/`、`logs/`、`memory/`、`backups/`、`runtime/`、`dsh-home/` 等敏感与构建目录。
- 请勿将填写真实密钥后的 `.env` 推送到公开仓库。
