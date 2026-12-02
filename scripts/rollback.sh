#!/usr/bin/env bash
# ============================================================
# rollback.sh — 从 install.sh 生成的最近一次备份恢复 DSH 配置
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

PROFILE="web"
DSH_HOME_DIR="${DSH_HOME:-$HOME/.dsh}"
if [[ -d "${ROOT_DIR}/dsh-home" && -z "${DSH_HOME:-}" ]]; then
  DSH_HOME_DIR="${ROOT_DIR}/dsh-home"
fi
BACKUP_PATH=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)  PROFILE="${2:?缺少 --profile 参数}"; shift 2 ;;
    --dsh-home) DSH_HOME_DIR="${2:?缺少 --dsh-home 参数}"; shift 2 ;;
    --backup)   BACKUP_PATH="${2:?缺少 --backup 参数}"; shift 2 ;;
    -h|--help)
      echo "用法: $0 [--profile <name>] [--dsh-home <dir>] [--backup <dir>]"
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$BACKUP_PATH" ]]; then
  if [[ -d "${DSH_HOME_DIR}/backups" ]]; then
    BACKUP_PATH="$(find "${DSH_HOME_DIR}/backups" -maxdepth 1 -mindepth 1 -type d -name 'dsh-optimized-*' 2>/dev/null | sort -r | head -n 1 || true)"
  fi
fi

if [[ -z "$BACKUP_PATH" || ! -d "$BACKUP_PATH" ]]; then
  echo "未找到可回滚的备份目录（检查 ${DSH_HOME_DIR}/backups/）" >&2
  exit 1
fi

echo "正在从备份恢复: ${BACKUP_PATH}"
cp -a "${BACKUP_PATH}/." "${DSH_HOME_DIR}/"

DSH_CMD=""
if [[ -x "${ROOT_DIR}/bin/dsh" && -x "${ROOT_DIR}/runtime/node/bin/node" ]]; then
  DSH_CMD="${ROOT_DIR}/bin/dsh"
elif command -v dsh >/dev/null 2>&1; then
  DSH_CMD="$(command -v dsh)"
fi

if [[ -n "$DSH_CMD" ]]; then
  if DSH_HOME="${DSH_HOME_DIR}" "$DSH_CMD" --profile "${PROFILE}" --dump-config >/dev/null; then
    echo "配置校验通过，回滚完成！"
  else
    echo "警告：配置已还原，但 dsh --dump-config 校验未通过，请手动检查。" >&2
    exit 1
  fi
else
  echo "文件已还原（未检测到 dsh 命令，已跳过校验）。"
fi
