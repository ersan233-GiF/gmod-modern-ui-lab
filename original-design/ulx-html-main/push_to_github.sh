#!/usr/bin/env bash
# push_to_github.sh — 一键上传到 GitHub
# 前提: 已安装 gh 并完成 gh auth login
#
# 用法:
#   bash push_to_github.sh            # 自动创建私有仓库并推送
#   bash push_to_github.sh public     # 创建公开仓库

set -e
cd "$(dirname "$0")"

REPO_NAME="ultra-ulx-admin"
VISIBILITY="${1:-private}"

# 1. 检查 gh
if ! command -v gh >/dev/null 2>&1; then
  echo "❌ gh 未安装。请先运行: winget install GitHub.cli"
  exit 1
fi

# 2. 检查认证
if ! gh auth status >/dev/null 2>&1; then
  echo "❌ 未认证。请先运行: gh auth login"
  exit 1
fi

echo "📦 仓库名: $REPO_NAME (${VISIBILITY})"

# 3. 创建 GitHub 仓库（若远端不存在）
if ! git remote get-url origin >/dev/null 2>&1; then
  echo "🆕 创建 GitHub 仓库..."
  gh repo create "$REPO_NAME" --"$VISIBILITY" --source=. --remote=origin --push
  echo "✅ 仓库已创建并推送!"
else
  echo "ℹ️  远端已存在: $(git remote get-url origin)"
  echo "🚀 推送到 GitHub..."
  git push -u origin master
  echo "✅ 推送完成!"
fi

# 4. 显示仓库地址
echo ""
echo "🔗 仓库地址: $(gh repo view --json url -q .url)"
