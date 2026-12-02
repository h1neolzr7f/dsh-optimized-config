---
name: web-research
description: 联网检索工作流——接到任务先搜现成方案，再按本机环境裁剪。首选原生 web_search（由 @liustack/modsearch 免费接管），配合 web_fetch 与 GitHub API 抓原文读实现。
whenToUse: 需要查资料、找现成项目/库/插件、确认版本与最新写法、判断某个方案是否存在时。任何"从零实现"之前都应先跑一遍本 skill。
---

# 先检索，再动手

## 工具优先级

| 优先级 | 工具 | 说明 |
|---|---|---|
| 1 | **`web_search`**（原生） | 已由 `@liustack/modsearch` 插件接管，引擎 Firecrawl keyless（无需 key）；失败自动切 Keenable |
| 2 | `modsearch search -q "..."` | 同一条链路的 CLI，出结构化 JSON，适合需要明确证据与 URL 时 |
| 3 | `web_fetch` | 抓具体页面原文（受 `~/.dsh/.env` 代理配置控制） |
| 4 | `gh` / GitHub API | 查仓库状态、release 资产与代码搜索 |

```bash
modsearch search -q "关键词" --max-results 5      # 搜索
modsearch search -u "https://..."                  # 抓页面
modsearch search -s web,x -q "..."                 # 同时搜 X（推特）
modsearch doctor                                   # 看引擎与额度状态
modsearch search -e keenable -q "..."              # 临时换引擎
```

## 铁律

**不要凭记忆写版本号、API、配置字段。** 先检索，再动手。顺序：

1. 搜关键词 → 找到候选
2. 抓取候选原文（`web_fetch` / GitHub raw）→ **读实现**，别只看介绍
3. 对照本机资源与依赖裁剪 → 决定方案
4. 只在没有合适现成方案时才自己写

## GitHub 检索与验证

```bash
# 仓库元信息
curl -sS https://api.github.com/repos/<owner>/<repo> | jq '{name,stargazers_count,pushed_at,description}'
# 搜索代码（匿名 60 次/小时，设 GITHUB_TOKEN 可提到 5000 次/小时）
curl -sS "https://api.github.com/search/code?q=<query>" -H "Accept: application/vnd.github+json"
```

**评估候选项目的四个维度**：活跃度（最后提交时间）、社区认可、依赖轻重、代码体积。安装前务必先看源码或安装脚本。

## 汇报要求

搜完明确说明：**找到了什么 + 为什么选它 + 落地代价（体积/内存/依赖）**。
如果候选方案过重（例如强依赖 CUDA、Electron 或 GB 级运行时），直接说明并给出更轻的替代。
