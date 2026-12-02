---
name: scrape-analyze
description: 爬虫抓取与数据分析工作流——静态抓取、JS 渲染、反爬绕过、流式落地、DuckDB/Pandas 分析，遵循轻量优先与并发受控原则。
whenToUse: 需要抓取网页/接口/媒体、批量下载数据、解析 HTML/JSON、把抓取结果做统计分析或导出表格时。
---

# 爬虫与数据分析

## 决策顺序（从轻到重）

1. **有公开 API** → 直接打接口拿 JSON，最轻最快。
2. **服务端渲染 HTML** → `requests` / `httpx` + `bs4` / `lxml`。先用 `curl` 看返回是不是纯骨架。
3. **JS 渲染 / 需要交互** → Playwright 无头浏览器。
4. **强反爬（TLS 指纹 / Cloudflare）** → `curl_cffi`（`impersonate="chrome"`）。
5. **需要登录态复用** → Playwright 持久化 `user_data_dir`。

## 并发与内存约束

- 轻任务优先用 `ThreadPoolExecutor(max_workers=8)`；在 `/dev/shm` 受限环境避免 `multiprocessing`。
- Playwright 启动参数建议始终带上 `--disable-dev-shm-usage`，防止容器或受限环境崩掉：

```python
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b = p.chromium.launch(headless=True, args=["--no-sandbox", "--disable-dev-shm-usage"])
    pg = b.new_page()
    pg.goto(url, wait_until="networkidle", timeout=30000)
    html = pg.content()
    b.close()
```

## 落地与去重

抓取结果**立即追加写入 JSONL**，不要全部堆在内存：

```python
import json
with open("out.jsonl", "a", encoding="utf-8") as f:
    f.write(json.dumps(item, ensure_ascii=False) + "\n")
```

> 数据量超过几十万条时，用 DuckDB 做去重与聚合，避免把全量塞进 RAM。

## 分析（DuckDB 优先）

```python
import duckdb
con = duckdb.connect()
con.sql("CREATE TABLE t AS SELECT * FROM read_json_auto('out.jsonl')")
print(con.sql("SELECT domain, count(*) c FROM t GROUP BY 1 ORDER BY c DESC LIMIT 20"))
```

## 礼貌与合规

- 先看 `robots.txt` 与站点条款；尊重速率限制（单站并发 ≤ 4，加适当随机间隔）。
- 只抓取公开或已获授权的数据。

## 输出要求

- 分析任务给出：**数据量 + 维度分布 + 关键结论 + 产物路径**。
- 抓取任务给出：**成功/失败数 + 去重后条数 + 耗时 + 存储位置**。
