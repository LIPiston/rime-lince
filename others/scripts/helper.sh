#!/bin/sh
# 2026-12-15 猞猁拼音修改自 iDvel/rime-ice，适配安装路径和随附许可。
# 2026-12-28 升级彩色交互界面、环境自检（--status）与 ONNX 重排模型下载（--rerank）。
# 支持 Android/MT 管理器、Linux、macOS、Git Bash；也可通过 curl | sh 运行。
# 用一个完整的复合命令读取脚本，避免更新 helper 自身时影响尚未执行的代码。
(
set -eu

REPO=${RIME_REPO:-LIPiston/rime-lince}
BRANCH=${RIME_BRANCH:-main}
RIME_DIR=${RIME_DIR:-$PWD}
RERANK_DIR_DEFAULT="${XDG_DATA_HOME:-$HOME/.local/share}/rime-rerankd"
WORK=''
STATE='.rime-lince-installed-revision'
LEGACY_STATE='.rime-ice-installed-revision'
API_URL=${RIME_API_URL:-https://api.github.com/repos/$REPO/commits/$BRANCH}
ATOM_URL=${RIME_ATOM_URL:-https://github.com/$REPO/commits/$BRANCH.atom}
ARCHIVE_BASE_URL=${RIME_ARCHIVE_BASE_URL:-https://github.com/$REPO/archive}

# ---------- 彩色输出与日志工具 ----------
USE_COLOR=0
if [ "${FORCE_COLOR:-0}" = "1" ]; then
  USE_COLOR=1
elif [ "${RIME_NO_COLOR:-0}" != "1" ] && [ -z "${NO_COLOR:-}" ] && [ -t 1 ] && [ "${TERM:-dumb}" != "dumb" ]; then
  USE_COLOR=1
fi

if [ "$USE_COLOR" = 1 ]; then
  ESC=$(printf '\033')
  C_RESET="${ESC}[0m"
  C_BOLD="${ESC}[1m"
  C_DIM="${ESC}[2m"
  C_RED="${ESC}[31m"
  C_GREEN="${ESC}[32m"
  C_YELLOW="${ESC}[33m"
  C_BLUE="${ESC}[34m"
  C_MAGENTA="${ESC}[35m"
  C_CYAN="${ESC}[36m"
  C_BGREEN="${ESC}[1;32m"
  C_BCYAN="${ESC}[1;36m"
  C_BYELLOW="${ESC}[1;33m"
  C_BMAGENTA="${ESC}[1;35m"
  C_BRED="${ESC}[1;31m"
else
  C_RESET=''
  C_BOLD=''
  C_DIM=''
  C_RED=''
  C_GREEN=''
  C_YELLOW=''
  C_BLUE=''
  C_MAGENTA=''
  C_CYAN=''
  C_BGREEN=''
  C_BCYAN=''
  C_BYELLOW=''
  C_BMAGENTA=''
  C_BRED=''
fi

hr() {
  printf '%s────────────────────────────────────────────────────────────%s\n' "$C_DIM" "$C_RESET"
}

info() { printf '%s[•]%s %s\n' "$C_BCYAN" "$C_RESET" "$*"; }
step() { printf '%s[→]%s %s%s%s\n' "$C_BMAGENTA" "$C_RESET" "$C_BOLD" "$*" "$C_RESET"; }
ok()   { printf '%s[✓]%s %s\n' "$C_BGREEN" "$C_RESET" "$*"; }
warn() { printf '%s[!]%s %s\n' "$C_BYELLOW" "$C_RESET" "$*" >&2; }
fail() { printf '%s[✗] 错误：%s%s\n' "$C_BRED" "$*" "$C_RESET" >&2; exit 1; }

cleanup() { if [ -n "$WORK" ]; then rm -rf "$WORK"; fi; }
trap cleanup 0
trap 'printf "\n"; warn "已中断操作。"; exit 130' INT
trap 'printf "\n"; warn "已终止操作。"; exit 143' TERM

file_size_human() {
  if [ -f "$1" ]; then
    bytes=$(wc -c < "$1" 2>/dev/null | tr -d ' ')
    if [ -n "$bytes" ]; then
      if [ "$bytes" -ge 1048576 ]; then
        awk_val=$(awk "BEGIN { printf \"%.2f MiB\", $bytes / 1048576 }" 2>/dev/null || printf '%s B' "$bytes")
        printf '%s' "$awk_val"
      elif [ "$bytes" -ge 1024 ]; then
        awk_val=$(awk "BEGIN { printf \"%.1f KiB\", $bytes / 1024 }" 2>/dev/null || printf '%s B' "$bytes")
        printf '%s' "$awk_val"
      else
        printf '%s B' "$bytes"
      fi
      return 0
    fi
  fi
  printf '未知'
}

# 不依赖 Bash、Python、jq 或 Git。MT 自带工具缺失时给出明确提示。
download() {
  url=$1
  dest=$2
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 --connect-timeout 20 -o "$dest" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest" "$url"
  else
    fail '需要 curl 或 wget，请在 MT 终端启用这些工具或使用 Termux。'
  fi
}

verify_sha256() {
  target_file=$1
  expected=$2
  label=${3:-$(basename "$target_file")}
  if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum < "$target_file") || fail "无法计算 SHA-256：$label"
  elif command -v shasum >/dev/null 2>&1; then
    actual=$(shasum -a 256 < "$target_file") || fail "无法计算 SHA-256：$label"
  else
    fail '需要 sha256sum 或 shasum 校验下载文件。'
  fi
  [ "${actual%% *}" = "$expected" ] || fail "SHA-256 校验失败（$label），已中止且未修改现有配置。"
  ok "SHA-256 校验通过：$label"
}

valid_sha() { printf '%s\n' "$1" | LC_ALL=C grep -Eq '^[0-9a-f]{40}$'; }

remote_revision() (
  revision=''
  if command -v curl >/dev/null 2>&1; then
    revision=$(curl -fsSL --connect-timeout 10 --max-time 30 \
      -A 'rime-lince-helper/2.0' -H 'Accept: application/vnd.github.sha' "$API_URL" 2>/dev/null) || revision=''
  elif command -v wget >/dev/null 2>&1; then
    revision=$(wget -qO- --timeout=30 --header='Accept: application/vnd.github.sha' "$API_URL" 2>/dev/null) || revision=''
  fi
  if valid_sha "$revision"; then
    printf '%s\n' "$revision"
    exit 0
  fi

  # GitHub API 有匿名请求限额；提交 Atom 源不需要 API 配额。
  if command -v curl >/dev/null 2>&1; then
    atom=$(curl -fsSL --connect-timeout 10 --max-time 30 -A 'rime-lince-helper/2.0' "$ATOM_URL" 2>/dev/null) || exit 1
  elif command -v wget >/dev/null 2>&1; then
    atom=$(wget -qO- --timeout=30 "$ATOM_URL" 2>/dev/null) || exit 1
  else
    exit 1
  fi
  revision=$(printf '%s\n' "$atom" | sed -n 's#.*Grit::Commit/\([0-9a-f][0-9a-f]*\).*#\1#p' | head -n 1)
  valid_sha "$revision" || exit 1
  printf '%s\n' "$revision"
)

local_revision() (
  state_file="$RIME_DIR/$STATE"
  if [ ! -f "$state_file" ] && [ -f "$RIME_DIR/$LEGACY_STATE" ]; then
    state_file="$RIME_DIR/$LEGACY_STATE"
  fi
  if [ -f "$state_file" ]; then
    revision=$(head -n 1 "$state_file")
    if valid_sha "$revision"; then printf '%s\n' "$revision"; else printf '未知（安装记录不完整）\n'; fi
  elif [ -e "$RIME_DIR/.git" ] && command -v git >/dev/null 2>&1; then
    git -C "$RIME_DIR" rev-parse HEAD 2>/dev/null || printf '未知\n'
  else
    printf '未知（尚无安装记录）\n'
  fi
)

local_version() {
  if [ -f "$RIME_DIR/others/version" ]; then
    head -n 1 "$RIME_DIR/others/version"
  else
    printf '未知'
  fi
}

banner() {
  ver=$(local_version)
  printf '\n'
  hr
  printf '  %s/\\_/\\%s  %s猞猁拼音 · Rime 配置助手%s  %s(helper.sh)%s\n' \
    "$C_BMAGENTA" "$C_RESET" "$C_BCYAN" "$C_RESET" "$C_DIM" "$C_RESET"
  printf ' %s( o.o )%s  %s仓库：%s%s%s  %s分支：%s%s%s  %s版本：%s%s%s\n' \
    "$C_BMAGENTA" "$C_RESET" \
    "$C_DIM" "$C_RESET" "$REPO" "$C_RESET" \
    "$C_DIM" "$C_RESET" "$BRANCH" "$C_RESET" \
    "$C_DIM" "$C_RESET" "$ver" "$C_RESET"
  printf '  %s> ^ <%s   %s目录：%s%s\n' \
    "$C_BMAGENTA" "$C_RESET" "$C_DIM" "$C_RESET" "$RIME_DIR"
  hr
}

show_version() {
  step '版本与同步状态'
  ver=$(local_version)
  local_rev=$(local_revision)
  printf '  %s项目版本：%s%s%s%s\n' "$C_DIM" "$C_RESET" "$C_BOLD" "$ver" "$C_RESET"
  printf '  %s本地提交：%s%s\n' "$C_DIM" "$C_RESET" "$local_rev"
  if [ -e "$RIME_DIR/.git" ] && command -v git >/dev/null 2>&1; then
    if [ -n "$(git -C "$RIME_DIR" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
      warn '工作区存在未提交修改，提交号不能代表全部本地文件。'
    fi
  fi
  if latest=$(remote_revision 2>/dev/null); then
    printf '  %s远端提交：%s%s\n' "$C_DIM" "$C_RESET" "$latest"
    if [ "$local_rev" = "$latest" ]; then
      ok '状态：本地记录与远端一致（未逐文件校验内容）'
    elif valid_sha "$local_rev"; then
      warn '状态：本地与远端提交不同，可运行 --install 更新'
    else
      info '状态：无法比较；可通过 --install 建立版本记录'
    fi
  else
    warn '远端提交：无法查询（网络或 API 限制）；以上为本地记录'
  fi
}

check_cmd_badge() {
  cmd=$1
  label=${2:-$1}
  if command -v "$cmd" >/dev/null 2>&1; then
    printf '  %s[✓]%s %-12s %s已就绪%s\n' "$C_GREEN" "$C_RESET" "$label" "$C_DIM" "$C_RESET"
  else
    printf '  %s[·]%s %-12s %s未安装%s\n' "$C_YELLOW" "$C_RESET" "$label" "$C_DIM" "$C_RESET"
  fi
}

show_status() {
  rerank_dir=${1:-${RIME_RERANK_DIR:-$RERANK_DIR_DEFAULT}}
  step '环境与组件自检'

  printf '\n%s▸ 基础工具%s\n' "$C_BCYAN" "$C_RESET"
  check_cmd_badge curl 'curl'
  check_cmd_badge wget 'wget'
  check_cmd_badge sha256sum 'sha256sum'
  check_cmd_badge shasum 'shasum'
  check_cmd_badge tar 'tar'
  check_cmd_badge unzip 'unzip'
  check_cmd_badge git 'git'

  printf '\n%s▸ Rime 配置目录%s\n' "$C_BCYAN" "$C_RESET"
  printf '  %s路径：%s%s\n' "$C_DIM" "$C_RESET" "$RIME_DIR"
  if [ -f "$RIME_DIR/lince.schema.yaml" ]; then
    ok '检测到 lince.schema.yaml'
  else
    warn '当前目录未检测到 lince.schema.yaml（可通过 RIME_DIR 指定用户目录）'
  fi
  if [ -e "$RIME_DIR/.git" ]; then
    info '模式：Git 仓库（更新请使用 git pull）'
  else
    info '模式：非 Git 用户目录（可用 --install 安装/更新）'
  fi

  printf '\n%s▸ 长句模型（*.gram）%s\n' "$C_BCYAN" "$C_RESET"
  found_gram=0
  for g in qwen-zh-hans.gram zh-hans-t-essay-bgw.gram zh-hans-t-essay-bgw-compact.gram; do
    if [ -f "$RIME_DIR/$g" ]; then
      ok "$g（$(file_size_human "$RIME_DIR/$g")）"
      found_gram=1
    fi
  done
  [ "$found_gram" = 1 ] || info '未在 RIME_DIR 检测到长句模型，可运行 --grammar 下载'

  printf '\n%s▸ ONNX 神经重排（rime-rerankd）%s\n' "$C_BCYAN" "$C_RESET"
  printf '  %s模型目录：%s%s\n' "$C_DIM" "$C_RESET" "$rerank_dir"
  if [ -f "$rerank_dir/model.onnx" ] && [ -f "$rerank_dir/vocab-pruned.txt" ]; then
    ok "model.onnx（$(file_size_human "$rerank_dir/model.onnx")）+ vocab-pruned.txt"
  else
    info '未检测到 ONNX 重排模型，可运行 --rerank 下载'
  fi
  if command -v rime-rerankd >/dev/null 2>&1; then
    ok "rime-rerankd 二进制：$(command -v rime-rerankd)"
  elif [ -x "$HOME/.local/bin/rime-rerankd" ]; then
    ok "rime-rerankd 二进制：$HOME/.local/bin/rime-rerankd"
  else
    info '未检测到 rime-rerankd 二进制（可选组件）'
  fi
  sock_path="${XDG_RUNTIME_DIR:-/tmp}/rime_rerank.sock"
  if [ -S "$sock_path" ]; then
    ok "IPC Socket 活跃：$sock_path"
  else
    info "未检测到活跃 Socket：$sock_path"
  fi
  if command -v systemctl >/dev/null 2>&1; then
    if systemctl --user is-active rime-rerankd >/dev/null 2>&1; then
      ok 'systemd --user 服务：rime-rerankd 正在运行'
    else
      info 'systemd --user 服务：未运行'
    fi
  fi
  printf '\n'
}

prompt() {
  printf '%s%s%s' "$C_BOLD" "$1" "$C_RESET" >&2
  # 管道运行时必须从终端读，不能把后续脚本内容当作答案。
  if ( : </dev/tty ) 2>/dev/null; then
    IFS= read -r answer </dev/tty || return 1
  elif [ -t 0 ] || [ -f "$0" ]; then
    IFS= read -r answer || return 1
  else
    printf '\n' >&2
    warn '无法读取终端，请下载脚本后运行，或使用 --install / --grammar / --rerank / --version。'
    return 1
  fi
  printf '%s' "${answer:-$2}"
}

prepare_work() {
  mkdir -p "$RIME_DIR"
  RIME_DIR=$(cd "$RIME_DIR" && pwd -P)
  [ -z "$WORK" ] || cleanup
  # Android 不一定有可写的 /tmp，使用用户目录，且不放入 build/。
  WORK=$(mktemp -d "$RIME_DIR/.rime-lince-helper.XXXXXX")
}

# 限定安装范围，不覆盖其他方案、开发文件和用户数据。
installable() {
  case "$1" in
    *.custom.yaml|*.gram|*.userdb/*) return 1 ;;
    cn_dicts/*|en_dicts/*|opencc/*|lua/*) return 0 ;;
    LICENSE|others/docs/Credits.md|others/docs/English-Dictionary.md|others/docs/licenses/*.txt|others/docs/licenses/Language-Models-NOTICE.md) return 0 ;;
    custom_phrase.txt|others/version|others/scripts/helper.sh|others/scripts/helper.ps1) return 0 ;;
    */*|recipe.yaml|installation.yaml|user.yaml) return 1 ;;
    *.yaml) return 0 ;;
    *) return 1 ;;
  esac
}

# 不跟随目标中的符号链接，不用文件覆盖已有目录。
check_target() (
  relative=$1
  target="$RIME_DIR/$relative"
  [ ! -L "$target" ] || fail "目标是符号链接：$relative"
  if [ -e "$target" ] && [ ! -f "$target" ]; then fail "目标不是普通文件：$relative"; fi
  parent=$(dirname "$target")
  while [ "$parent" != "$RIME_DIR" ]; do
    [ ! -L "$parent" ] || fail "目标目录是符号链接：$parent"
    if [ -e "$parent" ] && [ ! -d "$parent" ]; then fail "目标目录被文件占用：$parent"; fi
    parent=$(dirname "$parent")
  done
)

new_backup() {
  [ ! -L "$RIME_DIR/.rime-lince-backups" ] || fail '备份目录不能是符号链接。'
  mkdir -p "$RIME_DIR/.rime-lince-backups"
  BACKUP=$(mktemp -d "$RIME_DIR/.rime-lince-backups/$(date +%Y%m%d-%H%M%S).XXXXXX")
  info "已创建备份目录：$BACKUP"
}

install_or_update() {
  [ ! -e "$RIME_DIR/.git" ] || fail '此目录由 Git 管理，请用 git pull 更新；helper 安装用于无 .git 的用户目录。'
  step '安装 / 更新猞猁拼音配置'
  revision=$(remote_revision 2>/dev/null || true)
  current=$(local_revision)
  if [ -n "$revision" ] && [ "$current" = "$revision" ]; then
    ok "当前已经是最新提交：$revision"
    return 0
  fi
  if [ -n "$revision" ]; then
    info "用户目录：$RIME_DIR"
    info "目标提交：$revision"
    archive_ref=$revision
  else
    info "用户目录：$RIME_DIR"
    warn "目标提交：无法确认，将下载 $BRANCH 分支"
    archive_ref=$BRANCH
  fi
  prepare_work
  mkdir "$WORK/extract"
  step '下载并解压更新包...'
  if command -v tar >/dev/null 2>&1; then
    download "$ARCHIVE_BASE_URL/$archive_ref.tar.gz" "$WORK/source.tar.gz"
    tar -xzf "$WORK/source.tar.gz" -C "$WORK/extract"
  elif command -v unzip >/dev/null 2>&1; then
    download "$ARCHIVE_BASE_URL/$archive_ref.zip" "$WORK/source.zip"
    unzip -q "$WORK/source.zip" -d "$WORK/extract"
  else
    fail '需要 tar 或 unzip 解压更新包。'
  fi
  set -- "$WORK/extract"/*
  [ "$#" -eq 1 ] && [ -d "$1" ] || fail '更新包目录结构无效。'
  SOURCE=$1
  [ -f "$SOURCE/lince.schema.yaml" ] && [ -f "$SOURCE/lince.dict.yaml" ] &&
    [ -d "$SOURCE/cn_dicts" ] && [ -f "$SOURCE/others/version" ] || fail '更新包缺少方案、词库或版本文件。'
  [ -z "$(find "$SOURCE" -type l -print)" ] || fail '更新包含符号链接，停止安装。'
  (cd "$SOURCE" && find . -type f -print) > "$WORK/files"
  : > "$WORK/plan"
  while IFS= read -r item; do
    relative=${item#./}
    installable "$relative" || continue
    # 新安装提供默认短语；已有的短语文件始终保留。
    if [ "$relative" = custom_phrase.txt ] && [ -e "$RIME_DIR/$relative" ]; then continue; fi
    check_target "$relative"
    if [ -f "$RIME_DIR/$relative" ] && cmp -s "$SOURCE/$relative" "$RIME_DIR/$relative"; then continue; fi
    printf '%s\n' "$relative" >> "$WORK/plan"
  done < "$WORK/files"
  check_target "$STATE"
  new_backup
  # 先完成全部备份，再写文件；复制中断会留下 incomplete 而不是旧的成功记录。
  if [ -f "$RIME_DIR/$STATE" ]; then cp "$RIME_DIR/$STATE" "$BACKUP/$STATE"; fi
  if [ -f "$RIME_DIR/$LEGACY_STATE" ]; then cp "$RIME_DIR/$LEGACY_STATE" "$BACKUP/$LEGACY_STATE"; fi
  while IFS= read -r relative; do
    if [ -f "$RIME_DIR/$relative" ]; then
      mkdir -p "$BACKUP/$(dirname "$relative")"
      cp "$RIME_DIR/$relative" "$BACKUP/$relative"
    fi
  done < "$WORK/plan"
  cp "$WORK/plan" "$BACKUP/installed-files.txt"
  printf 'incomplete\n' > "$WORK/revision"
  mv -f "$WORK/revision" "$RIME_DIR/$STATE"
  count=0
  while IFS= read -r relative; do
    mkdir -p "$RIME_DIR/$(dirname "$relative")"
    cp "$SOURCE/$relative" "$WORK/next"
    mv -f "$WORK/next" "$RIME_DIR/$relative"
    count=$((count + 1))
  done < "$WORK/plan"
  if [ -n "$revision" ]; then revision_record=$revision; else revision_record=unknown; fi
  printf '%s\n' "$revision_record" > "$WORK/revision"
  mv -f "$WORK/revision" "$RIME_DIR/$STATE"
  if [ -n "$revision" ]; then
    ok "已更新 ${count} 个文件，提交：${revision}"
  else
    warn "已更新 ${count} 个文件，但无法确认提交 SHA（网络恢复后可运行 --version 查看）。"
  fi
  info '下一步：请在 Rime 客户端执行「重新部署」。'
  cleanup
  WORK=''
}

choose_mirror() {
  target_url=$1
  printf '\n%s请选择下载源：%s\n' "$C_BCYAN" "$C_RESET" >&2
  printf '  %s1%s  GitHub 官方源 %s（默认，直连稳定推荐）%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET" >&2
  printf '  %s2%s  gh-proxy.org 镜像加速源 %s（国内网络慢时可选）%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET" >&2
  src_choice=$(prompt '请输入数字 (1-2，默认 1): ' 1) || fail '未读取到下载源选项。'
  case "$src_choice" in
    1) MIRROR_USED='GitHub 官方源' ;;
    2)
      MIRROR_USED='gh-proxy.org 镜像'
      target_url="https://gh-proxy.org/$target_url"
      ;;
    *) fail '无效的下载源选项。' ;;
  esac
  printf '%s' "$target_url"
}

choose_model_source() {
  printf '\n%s请选择长句模型（Octagram）：%s\n' "$C_BCYAN" "$C_RESET"
  printf '  %s1%s  Qwen 蒸馏版        %s★ 默认推荐 · 20.45 MiB · 效果与体积均衡%s\n' "$C_BOLD" "$C_RESET" "$C_GREEN" "$C_RESET"
  printf '  %s2%s  华宇标准版         %s196.84 MiB · 完整大模型（桌面端可选）%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
  printf '  %s3%s  华宇 compact 版    %s39.03 MiB · 经典精简版%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
  model_choice=$(prompt '请输入数字 (1-3，默认 1): ' 1) || fail '未读取到模型选项。'
  MODEL_GPL_URL=''
  case "$model_choice" in
    1)
      MODEL_NAME='Qwen 蒸馏版'
      MODEL_FILENAME='qwen-zh-hans.gram'
      MODEL_ORIGIN='https://github.com/LufsX/rime/tree/01f2125a13f0d8feb22c2582d2e2582c133ba320'
      MODEL_URL="https://raw.githubusercontent.com/LufsX/rime/01f2125a13f0d8feb22c2582d2e2582c133ba320/$MODEL_FILENAME"
      MODEL_SHA256='a8f3b5ca80dd1754b103bb760b24472a022bf45bc6d2f5f3f9bd60c1726ab173'
      MODEL_LICENSE='GPL 第 3 版（上游仓库声明）；教师模型与语料保留各自条款'
      MODEL_LICENSE_URL='https://raw.githubusercontent.com/LufsX/rime/01f2125a13f0d8feb22c2582d2e2582c133ba320/LICENSE'
      MODEL_LICENSE_SHA256='3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986'
      ;;
    2|3)
      if [ "$model_choice" = 2 ]; then
        MODEL_NAME='华宇标准版'
        MODEL_FILENAME='zh-hans-t-essay-bgw.gram'
        MODEL_SHA256='b91e4be2d9fee62bfda0aa0d87df94ef95c8d7ffd7302365b90a3e888dc60773'
      else
        MODEL_NAME='华宇 compact 版'
        MODEL_FILENAME='zh-hans-t-essay-bgw-compact.gram'
        MODEL_SHA256='d3cb2438c1fdcd6a855dd6ca8f5c1060a29273c6b64c2c2c69af67cd71b6aa7e'
      fi
      MODEL_ORIGIN='https://github.com/lotem/rime-octagram-data/releases/tag/20260712'
      MODEL_URL="https://github.com/lotem/rime-octagram-data/releases/download/20260712/$MODEL_FILENAME"
      MODEL_LICENSE='LGPL 第 3 版（另附其引用的 GPL 第 3 版全文）'
      MODEL_LICENSE_URL='https://raw.githubusercontent.com/lotem/rime-octagram-data/8ceef1b42eb77e86501382a52e85c309c0f2f04c/LICENSE'
      MODEL_LICENSE_SHA256='da7eabb7bafdf7d3ae5e9f223aa5bdc1eece45ac569dc21b3b037520b4464768'
      MODEL_GPL_URL='https://www.gnu.org/licenses/gpl-3.0.txt'
      ;;
    *) fail '无效的模型选项。' ;;
  esac
  MODEL_ORIGINAL_URL=$MODEL_URL
  MODEL_URL=$(choose_mirror "$MODEL_URL")
  case "$MODEL_URL" in
    https://gh-proxy.org/*) MODEL_LICENSE_URL="https://gh-proxy.org/$MODEL_LICENSE_URL" ;;
  esac
}

download_model() {
  step '配置长句语言模型'
  schema=${1:-}
  if [ -z "$schema" ]; then schema=$(prompt '目标方案名（默认 lince）: ' lince) || fail '未读取到方案名。'; fi
  case "$schema" in ''|*[!a-zA-Z0-9_-]*) fail '方案名只能包含字母、数字、下划线和短横线。' ;; esac
  choose_model_source
  correction=$(prompt '是否启用拼音纠错（ign → ing，Fcitx5-Android 建议开启）？[y/N]: ' N) || fail '未读取到纠错选项。'
  case "$correction" in
    y|Y|yes|YES|Yes) correction=true ;;
    n|N|no|NO|No) correction=false ;;
    *) fail '无效的纠错选项。' ;;
  esac
  contextual=$(prompt '是否启用上下文搭配建议（contextual_suggestions）？[Y/n]: ' Y) || fail '未读取到上下文建议选项。'
  case "$contextual" in
    y|Y|yes|YES|Yes) contextual=true ;;
    n|N|no|NO|No) contextual=false ;;
    *) fail '无效的上下文建议选项。' ;;
  esac

  info "准备下载 ${MODEL_NAME}（${MODEL_FILENAME}），并备份重新生成 ${schema}.custom.yaml"
  prepare_work
  check_target "$MODEL_FILENAME"
  check_target "$MODEL_FILENAME.LICENSE.txt"
  check_target "$schema.custom.yaml"
  step '正在下载模型文件...'
  download "$MODEL_URL" "$WORK/model.gram"
  [ -s "$WORK/model.gram" ] || fail '模型下载为空，未修改配置。'
  verify_sha256 "$WORK/model.gram" "$MODEL_SHA256" "$MODEL_FILENAME"
  step '正在下载随附许可文件...'
  download "$MODEL_LICENSE_URL" "$WORK/upstream-license.txt"
  verify_sha256 "$WORK/upstream-license.txt" "$MODEL_LICENSE_SHA256" 'LICENSE'
  if [ -n "$MODEL_GPL_URL" ]; then
    download "$MODEL_GPL_URL" "$WORK/gpl.txt"
    verify_sha256 "$WORK/gpl.txt" '3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986' 'GPL-3.0'
  fi
  {
    printf '%s\n来源：%s\n原始下载：%s\nSHA-256：%s\n许可：%s\n' \
      "$MODEL_NAME" "$MODEL_ORIGIN" "$MODEL_ORIGINAL_URL" "$MODEL_SHA256" "$MODEL_LICENSE"
    printf '模型未修改；再分发须保留来源、许可及适用的对应源码。\n完整来源与许可边界：\nhttps://github.com/LIPiston/rime-lince/blob/main/others/docs/licenses/Language-Models-NOTICE.md\n\n'
    cat "$WORK/upstream-license.txt"
    if [ -n "$MODEL_GPL_URL" ]; then printf '\n\n'; cat "$WORK/gpl.txt"; fi
  } > "$WORK/model.LICENSE.txt"
  {
    printf '# encoding: utf-8\n# 由 others/scripts/helper.sh 生成；原配置保存在 .rime-lince-backups/。\n# 回退：将 translator/contextual_suggestions 改为 false 并重新部署，或从备份恢复。\npatch:\n'
    if [ "$correction" = true ]; then printf '  "translator/enable_correction": true\n'; fi
    cat <<YAML
  grammar:
    language: ${MODEL_FILENAME%.gram}
    collocation_max_length: 6
    collocation_min_length: 3
    collocation_penalty: -14
    non_collocation_penalty: -6
    weak_collocation_penalty: -100
    rear_penalty: -20
  translator/contextual_suggestions: $contextual
  translator/max_homophones: 8
  translator/max_homographs: 8
YAML
  } > "$WORK/model.custom.yaml"
  new_backup
  if [ -f "$RIME_DIR/$schema.custom.yaml" ]; then cp "$RIME_DIR/$schema.custom.yaml" "$BACKUP/$schema.custom.yaml"; fi
  if [ -f "$RIME_DIR/$MODEL_FILENAME" ]; then cp "$RIME_DIR/$MODEL_FILENAME" "$BACKUP/$MODEL_FILENAME"; fi
  if [ -f "$RIME_DIR/$MODEL_FILENAME.LICENSE.txt" ]; then cp "$RIME_DIR/$MODEL_FILENAME.LICENSE.txt" "$BACKUP/$MODEL_FILENAME.LICENSE.txt"; fi
  mv -f "$WORK/model.LICENSE.txt" "$RIME_DIR/$MODEL_FILENAME.LICENSE.txt"
  mv -f "$WORK/model.gram" "$RIME_DIR/$MODEL_FILENAME"
  mv -f "$WORK/model.custom.yaml" "$RIME_DIR/$schema.custom.yaml"
  ok "模型（$(file_size_human "$RIME_DIR/$MODEL_FILENAME")）与 ${schema}.custom.yaml 已写入 $RIME_DIR"
  info '下一步：请在 Rime 客户端执行「重新部署」。'
  if [ "$contextual" = true ]; then
    warn "已启用 contextual_suggestions；跨输入框/密码框隔离依赖前端销毁或重置会话。回退可从 $BACKUP 恢复。"
  fi
  cleanup
  WORK=''
}

choose_rerank_model() {
  printf '\n%s请选择 ONNX 神经重排模型（LIPiston/chinese-ime-tiny-rerank）：%s\n' "$C_BCYAN" "$C_RESET"
  printf '  %s1%s  bge-small-zh-v15   %s★ 默认推荐 · MIT · INT8-full · 12.93 MiB%s\n' "$C_BOLD" "$C_RESET" "$C_GREEN" "$C_RESET"
  printf '  %s2%s  minirbt-h256       %s★ 极速轻量 · Apache-2.0 · INT8 · 9.67 MiB%s\n' "$C_BOLD" "$C_RESET" "$C_CYAN" "$C_RESET"
  printf '  %s3%s  minirbt-h288       %sApache-2.0 · INT8-full · 6.50 MiB%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
  printf '  %s4%s  hfl-rbt3           %sApache-2.0 · INT8-full · 21.32 MiB%s\n' "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
  rerank_choice=$(prompt '请输入数字 (1-4，默认 1): ' 1) || fail '未读取到重排模型选项。'
  RERANK_REPO='LIPiston/chinese-ime-tiny-rerank'
  RERANK_TAG=${RIME_RERANK_TAG:-v1}
  RERANK_VOCAB_SHA256='79996a129ce4a666c93003baaa6a90585f7fa6961987c5b40947d9dac3b955eb'
  case "$rerank_choice" in
    1)
      RERANK_NAME='bge-small-zh-v15'
      RERANK_ZIP='bge-small-zh-v15-v1.zip'
      RERANK_ZIP_SHA256='d1c8aaa667753229b1d95cb5fdbfb370881b340a7a4193a425485a1d721e822d'
      RERANK_MODEL_SHA256='cbc6fce40b47e9c08600a61024748ed9ff30af88e059b6957760115345290d9c'
      RERANK_LICENSE='MIT (BAAI/bge-small-zh-v1.5)'
      ;;
    2)
      RERANK_NAME='minirbt-h256'
      RERANK_ZIP='minirbt-h256-v1.zip'
      RERANK_ZIP_SHA256='a6c1ad6b4cabeea5b68124e164d8935192c346fa03148eafe5b2c39fba78b8ed'
      RERANK_MODEL_SHA256='873d257c6468647f6b8976a866a2ae2a09a0af02d3398b766e1f44c550e48036'
      RERANK_LICENSE='Apache-2.0 (hfl/minirbt-h256)'
      ;;
    3)
      RERANK_NAME='minirbt-h288'
      RERANK_ZIP='minirbt-h288-v1.zip'
      RERANK_ZIP_SHA256='409c199c0fc6a9da616bd3dbdfb996f2eed47bf3adf3fc35adf49c6cfcf1a495'
      RERANK_MODEL_SHA256='ce7512188992dc8343439ae957432f608483c391a6bdd6551662d4617d0ccc44'
      RERANK_LICENSE='Apache-2.0 (hfl/minirbt-h288)'
      ;;
    4)
      RERANK_NAME='hfl-rbt3'
      RERANK_ZIP='hfl-rbt3-v1.zip'
      RERANK_ZIP_SHA256='49936d468ac64b8920049c9a2f1252937e3ac652ad09c75eeeec829b8ec020be'
      RERANK_MODEL_SHA256='c53852f808099ccdd73a4bc3ac92e5e606c2151e5af831f425a0848e7ef66fd5'
      RERANK_LICENSE='Apache-2.0 (hfl/rbt3)'
      ;;
    *) fail '无效的重排模型选项。' ;;
  esac
  RERANK_ORIGINAL_URL="https://github.com/$RERANK_REPO/releases/download/$RERANK_TAG/$RERANK_ZIP"
  RERANK_URL=$(choose_mirror "$RERANK_ORIGINAL_URL")
}

download_rerank_model() {
  step '下载 ONNX 神经重排模型'
  command -v unzip >/dev/null 2>&1 || fail '需要 unzip 解压 ONNX 重排模型包。'
  target_dir=${1:-${RIME_RERANK_DIR:-$RERANK_DIR_DEFAULT}}
  choose_rerank_model
  info "准备下载 ${RERANK_NAME}（${RERANK_LICENSE}）到 ${target_dir}"
  mkdir -p "$target_dir"
  prepare_work
  step '正在下载模型压缩包...'
  download "$RERANK_URL" "$WORK/rerank.zip"
  [ -s "$WORK/rerank.zip" ] || fail '重排模型下载为空，未修改配置。'
  verify_sha256 "$WORK/rerank.zip" "$RERANK_ZIP_SHA256" "$RERANK_ZIP"
  mkdir "$WORK/rerank_extract"
  unzip -q "$WORK/rerank.zip" -d "$WORK/rerank_extract"
  model_src=$(find "$WORK/rerank_extract" -type f -name 'model.onnx' | head -n 1)
  vocab_src=$(find "$WORK/rerank_extract" -type f -name 'vocab-pruned.txt' | head -n 1)
  notice_src=$(find "$WORK/rerank_extract" -type f -name 'NOTICE.md' | head -n 1)
  [ -n "$model_src" ] && [ -n "$vocab_src" ] || fail '重排模型包缺少 model.onnx 或 vocab-pruned.txt。'
  verify_sha256 "$model_src" "$RERANK_MODEL_SHA256" 'model.onnx'
  verify_sha256 "$vocab_src" "$RERANK_VOCAB_SHA256" 'vocab-pruned.txt'
  cp "$model_src" "$target_dir/model.onnx.next"
  cp "$vocab_src" "$target_dir/vocab-pruned.txt.next"
  mv -f "$target_dir/model.onnx.next" "$target_dir/model.onnx"
  mv -f "$target_dir/vocab-pruned.txt.next" "$target_dir/vocab-pruned.txt"
  if [ -n "$notice_src" ]; then
    cp "$notice_src" "$target_dir/NOTICE.md"
  fi
  printf '来源：https://github.com/%s\n模型：%s\n下载：%s\nZip SHA-256：%s\nModel SHA-256：%s\nVocab SHA-256：%s\n许可：%s\n' \
    "$RERANK_REPO" "$RERANK_NAME" "$RERANK_ORIGINAL_URL" \
    "$RERANK_ZIP_SHA256" "$RERANK_MODEL_SHA256" "$RERANK_VOCAB_SHA256" "$RERANK_LICENSE" \
    > "$target_dir/MODEL_SOURCE.txt"
  ok "ONNX 重排模型已安装到：${target_dir}（model.onnx $(file_size_human "$target_dir/model.onnx")）"
  printf '\n%s▸ 后续启用步骤%s\n' "$C_BCYAN" "$C_RESET"
  printf '  1. 启动 %srime-rerankd%s 守护进程加载上述 model.onnx 与 vocab-pruned.txt\n' "$C_BOLD" "$C_RESET"
  printf '  2. 在 Rime 方案 %s*.custom.yaml%s 挂载 %slua_filter@*rerank_filter%s\n' "$C_BOLD" "$C_RESET" "$C_BOLD" "$C_RESET"
  printf '  3. 执行「重新部署 Rime」即可体验低延迟神经重排\n'
  cleanup
  WORK=''
}

usage() {
  banner
  cat <<USAGE
${C_BCYAN}▸ 常用命令${C_RESET}
  ${C_BOLD}sh others/scripts/helper.sh${C_RESET}                     打开交互式彩色菜单
  ${C_BOLD}sh others/scripts/helper.sh --install${C_RESET}           安装或更新猞猁拼音配置
  ${C_BOLD}sh others/scripts/helper.sh --grammar [方案名]${C_RESET}  下载长句语言模型（默认 lince）
  ${C_BOLD}sh others/scripts/helper.sh --rerank [目录]${C_RESET}     下载 ONNX 神经重排模型
  ${C_BOLD}sh others/scripts/helper.sh --status [目录]${C_RESET}     环境、模型与 rime-rerankd 自检
  ${C_BOLD}sh others/scripts/helper.sh --version${C_RESET}           查看本地与远端提交版本
  ${C_BOLD}sh others/scripts/helper.sh --help${C_RESET}              显示此帮助信息

${C_BCYAN}▸ 环境变量${C_RESET}
  ${C_BOLD}RIME_DIR${C_RESET}          指定 Rime 用户目录（默认当前目录）
  ${C_BOLD}RIME_REPO${C_RESET}         指定 GitHub 仓库（默认 LIPiston/rime-lince）
  ${C_BOLD}RIME_BRANCH${C_RESET}       指定分支名（默认 main）
  ${C_BOLD}RIME_RERANK_DIR${C_RESET}   指定 ONNX 重排模型目录（默认 ~/.local/share/rime-rerankd）
  ${C_BOLD}FORCE_COLOR=1${C_RESET}     强制开启彩色输出；${C_BOLD}NO_COLOR=1${C_RESET} 关闭彩色输出

${C_BCYAN}▸ 在线一键运行${C_RESET}
  ${C_DIM}curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh${C_RESET}

USAGE
}

menu_loop() {
  while :; do
    banner
    printf '  %s1%s  安装 / 更新配置        %s从 GitHub 同步最新词库、方案与 Lua 扩展（自动备份）%s\n' "$C_BGREEN" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %s2%s  下载长句语言模型       %sQwen 蒸馏版（默认）/ 华宇标准版 / 华宇 compact 版%s\n' "$C_BCYAN" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %s3%s  下载 ONNX 重排模型     %schinese-ime-tiny-rerank 端侧神经重排（三重 SHA-256）%s\n' "$C_BMAGENTA" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %s4%s  查看当前版本           %s对比本地记录与远端最新提交 SHA%s\n' "$C_BYELLOW" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %s5%s  环境与组件自检         %s检查工具依赖、模型文件与 rime-rerankd 守护进程状态%s\n' "$C_BLUE" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %s6%s  查看使用帮助           %s命令行参数、环境变量与在线运行方式%s\n' "$C_CYAN" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %s0%s  退出\n' "$C_DIM" "$C_RESET"
    hr
    choice=$(prompt '请选择操作 (0-6): ' '') || fail '未读取到菜单选项。'
    printf '\n'
    case "$choice" in
      1) install_or_update ;;
      2) download_model ;;
      3) download_rerank_model ;;
      4) show_version ;;
      5) show_status ;;
      6) usage ;;
      0) ok '再见喵～祝打字愉快！'; break ;;
      *) warn '请输入 0 到 6 之间的数字。' ;;
    esac
  done
}

main() {
  case "${1:-menu}" in
    --install|install|update) install_or_update ;;
    --grammar|grammar) download_model "${2:-}" ;;
    --rerank|rerank) download_rerank_model "${2:-}" ;;
    --status|status|doctor) show_status "${2:-}" ;;
    --version|version) show_version ;;
    --help|-h|help) usage ;;
    menu) menu_loop ;;
    *) usage; exit 1 ;;
  esac
}
main "$@"
)
