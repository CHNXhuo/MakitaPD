#!/usr/bin/env bash
# record_case.sh —— 把一次 CLI 执行连同模型身份、时间、原始输出自动写入证据文件
# 赛事「模型兼容性验证记录」自动留证工具
#
# 用法:
#   bash scripts/record_case.sh <厂商> <模型> <版本> <用例编号> <用例名称> <期望产物关键词> -- <命令...>
#
# 示例 (腾讯/混元):
#   bash scripts/record_case.sh 腾讯 混元 Hy T1 "doctor 桥连接" '"connected":true' -- doctor
# 作品定稿后补跑其他模型时，换掉厂商/模型/版本即可（用例与版本须与已记录的一致）:
#   bash scripts/record_case.sh <厂商> <模型> <版本> T1 "doctor 桥连接" '"connected":true' -- doctor
#
# 逻辑: 执行命令 -> 捕获完整 stdout/stderr -> 按关键词判定 PASS/FAIL -> 追加到
#        evidence/<厂商>/<模型>-<版本>.md （同一模型同一用例累计，形成连续记录）

set -u

VENDOR="$1"; MODEL="$2"; VER="$3"; CASE_ID="$4"; CASE_NAME="$5"; EXPECT="$6"
shift 6
[ "${1:-}" = "--" ] && shift
CMD=("$@")

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EV="$ROOT/evidence/$VENDOR"
mkdir -p "$EV"
FILE="$EV/${MODEL}-${VER}.md"

TS="$(date '+%Y-%m-%d %H:%M:%S %z')"
OUT="$(env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS "${CMD[@]}" 2>&1)"
RC=$?

# 判定: 期望关键词出现在输出中 且 退出码为 0
if [ $RC -eq 0 ] && printf '%s' "$OUT" | grep -qF "$EXPECT"; then
  RESULT="PASS"
else
  RESULT="FAIL (exit=$RC, 未匹配期望: $EXPECT)"
fi

# 提取 JSON 短输出用于摘要，长输出整段保留
SUMMARY="$(printf '%s' "$OUT" | grep -aE '"ok"|"connected"|"mode"|"total"|"name"' | head -6 | tr '\n' ' ')"

{
  echo ""
  echo "### [$CASE_ID] $CASE_NAME"
  echo "- 时间: $TS"
  echo "- 厂商/模型/版本: $VENDOR / $MODEL / $VER"
  echo "- 命令: \`lceda-pro ${CMD[*]}\`"
  echo "- 结果: **$RESULT**"
  echo "- 摘要: \`$SUMMARY\`"
  echo "- 原始输出:"
  echo '```text'
  printf '%s\n' "$OUT"
  echo '```'
  echo ""
} >> "$FILE"

echo "[$RESULT] $CASE_ID $CASE_NAME -> evidence/$VENDOR/${MODEL}-${VER}.md"
