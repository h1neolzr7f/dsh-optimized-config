---
name: dsh-config-tips
description: DeepSeek Harness (DSH) 模型配置、思考档位、热加载与插件排障速查——包含 input 字段踩坑、reasoningEfforts 写法、前缀缓存优化与配置校验命令。
whenToUse: 需要修改 cordis.patch.yml、新增模型或 provider、排查"模型不支持图像输入"、思考强度开关不显示、热加载不生效或配置报错时。
---

# DSH 配置避坑速查

## 1. 视觉能力字段是 `input`，不是 `inputModalities`

`dsh-llm-pi-ai` 校验时字段名为 `input`，误写成 `inputModalities` 会被宽松校验静默忽略，`--dump-config` 仍返回 0，但调用 `read_image` 会报错 `does not declare image input`。

正确写法：

```yaml
- id: deepseek/deepseek-v4.1-flash
  name: "DeepSeek V4.1 Flash（1M·视觉）"
  contextWindow: 1000000
  input: [text, image]
  reasoningEfforts: { off: none, low: low, medium: medium, high: high }
```

## 2. 思考强度选择器依赖 `reasoningEfforts`

不声明 `reasoningEfforts` 时，界面输入栏不会显示思考强度档位。
兼容 OpenRouter / 大多数 OpenAI 聚合网关时，在 provider 下声明：

```yaml
compat:
  thinkingFormat: openrouter
cacheRetention: long
```

如果上游网关不接受 OpenAI 的 `prompt_cache_retention` 字段，去掉 `supportsLongCacheRetention: true`，只保留 `cacheRetention: long`。

## 3. 哪些改完热加载，哪些需要重启

| 文件 | 生效方式 |
|---|---|
| `$DSH_HOME/profiles/<profile>/cordis.patch.yml` | **热加载**（`dsh-hmr` 监听，约 5 秒生效） |
| `$DSH_HOME/rules.yaml` | **热加载**（立即生效） |
| `$DSH_HOME/prompt-inject.md` | 下次请求即时读取 |
| `$DSH_HOME/.env` | **进程启动时冻结**，改完必须重启 DSH 进程 |

## 4. 改完必跑配置校验

```bash
dsh --profile web --dump-config >/dev/null && echo "OK"
```

若改坏了配置，立即用备份回滚后再校验。

## 5. 前缀缓存优化建议

- 保持 `personaPrefix` 与工具列表内容稳定，不要把每秒变化的时间戳、实时内存数值写进系统提示词头部。
- 会变化的信息放到末尾或通过工具按需查询，最大化提示词前缀缓存命中率。
