# MCP 备选清单（轻量化原则）

> 判据：**DSH 原生已有的能力，一律不装 MCP。**
> 原生已覆盖：read/write/edit、bash、glob/grep、web_search（modsearch）、web_fetch、read_image、
> present、subagent、workflow、todo、gh CLI、skills。
> 所以 filesystem / fetch / git / github / time / sqlite / sequential-thinking 这些**全部不建议装** —— 装了只是多养常驻进程并膨胀每轮上下文。

---

## A 类 · 真缺口，按需拉起

### A1 · 知识图谱长期记忆（`@modelcontextprotocol/server-memory`）

适合需要跨会话记住实体、偏好与关系图的场景（常驻约 60–80 MB RSS）：

```yaml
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
```

### A2 · Playwright MCP（`@playwright/mcp`）—— 交互式浏览器

当不仅需要抓取网页，还需要点击、填表、执行 JS、维持持久浏览器登录态时按需启用（拉起后约 150–250 MB RSS）：

```yaml
- insert:
    - id: mcp-playwright
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        transport: stdio
        serverName: playwright
        command: npx
        args:
          - -y
          - '@playwright/mcp@latest'
          - --headless
          - --isolated
```

> 若需要复用已有 Chromium 避免重复下载，可加 `--executable-path=/path/to/chrome`；需要保留登录态则去掉 `--isolated`。

---

## B 类 · 远程零本地开销（按需）

| 服务 | 说明 |
|---|---|
| Context7 (`https://mcp.context7.com/mcp`) | 库文档检索；通常 `web_search` + `web_fetch` 已够用 |
| DeepWiki | 代码库问答；需要精确代码时 `gh` + `git clone` 更准 |

---

## C 类 · 明确不建议装

| MCP | 理由 |
|---|---|
| filesystem | 原生 read/write/edit/glob/grep 更强，且受权限护栏约束 |
| fetch / brave-search / exa / firecrawl / perplexity | `@liustack/modsearch` 已接管原生 `web_search`，无 key 即用 |
| github | `gh` CLI + 本地 git 是严格超集 |
| git / time / sequential-thinking | 原生已覆盖或白耗 token |
| puppeteer | 官方已归档，Playwright MCP 是继任者 |

---

## 热启用 / 停用步骤（无需重启）

编辑 `$DSH_HOME/profiles/<profile>/cordis.patch.yml`，`dsh-hmr` 会在约 5 秒内自动热生效；停用时删除条目或加 `disabled: true`。

改完后校验配置：

```bash
dsh --profile web --dump-config >/dev/null && echo "OK"
```
