---
name: perf-bench
description: 性能测试与优化工作流——用 hyperfine 做命令基准、py-spy 做 Python 火焰图、/usr/bin/time 测内存峰值、docker stats 与 ps/procs 看资源，提供可复现的对比数据。
whenToUse: 需要测量某个操作有多快/多占内存、比较两个实现、定位性能瓶颈、验证优化是否有用、评估新服务对主机资源的影响时。
---

# 性能测试与优化

## 原则

**没有数字就没有优化。** 每次改动前后都要有可复现的测量，汇报时给出对比表。

```bash
export LC_ALL=C
```

## 一、命令级基准：hyperfine

```bash
hyperfine 'rg pattern .' 'grep -r pattern .'       # 对比两个命令
hyperfine --warmup 3 --runs 20 'python3 a.py'      # 预热 + 多次采样
hyperfine -N --shell=none 'command'                # 去掉 shell 启动开销
hyperfine --prepare 'git checkout .' 'make build'  # 每次跑前重置状态
hyperfine --export-json result.json 'cmd1' 'cmd2'  # 导出结构化结果
```

## 二、内存峰值

```bash
/usr/bin/time -v <命令> 2>&1 | grep -E "Maximum resident|Elapsed|User time|System time"
```

`Maximum resident set size` 即峰值 RSS（KB）。

## 三、Python 性能分析

```bash
py-spy top --pid <PID>
py-spy record -o profile.svg --pid <PID>
py-spy record -o profile.svg -- python3 script.py
```

代码内轻量内存追踪：

```python
import tracemalloc
tracemalloc.start()
# ... 目标代码 ...
cur, peak = tracemalloc.get_traced_memory()
print(f"current={cur/1e6:.1f}MB peak={peak/1e6:.1f}MB")
tracemalloc.stop()
```

## 四、系统与容器资源勘察

```bash
free -h; df -h /
ps -eo pid,%cpu,%mem,rss,cmd --sort=-rss | head -15
docker stats --no-stream 2>/dev/null || true
```

## 五、高收益优化方向

1. **减少常驻进程**：先按 RSS 排序揪出内存大户，能按需启动就不常驻。
2. **大表换 DuckDB**：分析数十万行以上 CSV/JSONL/Parquet 时，DuckDB 比 Pandas 省 3–10 倍内存。
3. **原生二进制替代解释器**：`rg` / `fd` 替代 `grep -r` / `find`。
4. **大文件流式处理**：逐行或分块读写，避免一次性 `read()` 全量进内存。
5. **受限 `/dev/shm` 环境用线程池**：容器或受限沙箱里 `/dev/shm` 不可写时，`multiprocessing` 会报错，优先用 `ThreadPoolExecutor`。
6. **Node 服务控堆**：必要时用 `NODE_OPTIONS="--max-old-space-size=1024"` 防止 V8 堆无限膨胀。

## 汇报格式

```markdown
| 指标 | 改前 | 改后 | 变化 |
|---|---|---|---|
| 耗时 | 2.34s | 0.81s | -65% |
| 峰值内存 | 420MB | 180MB | -57% |
```

必须写明：**样本次数、测试条件、可能的误差来源**。
