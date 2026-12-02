# 本机速查卡（按需填入你的机器事实）

> 行为铁律（轻量化优先 / 先检索再动手 / 先勘察再决策 / 先验证再汇报）已在**系统提示词**里，
> 本文件只放本机事实与路径，避免重复占用上下文。

## 硬件与系统

| 项目 | 数值 |
|---|---|
| 系统 | 现查 `uname -a` / `cat /etc/os-release` |
| CPU | 现查 `nproc` |
| 内存 | 现查 `free -h` |
| 磁盘 | 现查 `df -h /` |
| GPU | 现查 `nvidia-smi` 或 `lspci \| grep -i vga` |

## 常用工具与路径

- 优先复用本机已安装的现代 CLI：`rg`、`fd`、`bat`、`jq`、`yq`、`gh`、`uv`、`pnpm`、`ffmpeg`
- 个人常用脚本、虚拟环境、代理端口或 Docker 容器清单可补充在此处，方便模型少走弯路

## DSH 热加载速记

- **热加载（无需重启）**：修改 `profiles/<profile>/cordis.patch.yml` 或 `~/.dsh/rules.yaml` 后几秒内自动生效。
- **需重启生效**：修改 `~/.dsh/.env` 后需重启 DSH 进程。
- **配置校验**：修改完 profile 后建议运行 `dsh --profile <profile> --dump-config >/dev/null`。

## 常用勘察

```bash
free -h; df -h /; ss -tlnp 2>/dev/null | head -20
ps -eo pid,rss,cmd --sort=-rss | head -15
```

<!-- DSH_DATE --> 当前日期：未初始化（可运行 scripts/stamp-agents.sh 自动刷新；精确时间请运行 `date`）
