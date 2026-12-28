#!/bin/sh
# 2026-12-15 猞猁拼音修改自 iDvel/rime-ice，适配安装路径和随附许可。
# 支持 Android/MT 管理器、Linux、macOS、Git Bash；也可通过 curl | sh 运行。
# 用一个完整的复合命令读取脚本，避免更新 helper 自身时影响尚未执行的代码。
(
set -eu
REPO=${RIME_REPO:-LIPiston/rime-lince}
BRANCH=${RIME_BRANCH:-main}
RIME_DIR=${RIME_DIR:-$PWD}
WORK=''
STATE='.rime-lince-installed-revision'
LEGACY_STATE='.rime-ice-installed-revision'
API_URL=${RIME_API_URL:-https://api.github.com/repos/$REPO/commits/$BRANCH}
ATOM_URL=${RIME_ATOM_URL:-https://github.com/$REPO/commits/$BRANCH.atom}
ARCHIVE_BASE_URL=${RIME_ARCHIVE_BASE_URL:-https://github.com/$REPO/archive}

fail() { printf '错误：%s\n' "$*" >&2; exit 1; }
cleanup() { if [ -n "$WORK" ]; then rm -rf "$WORK"; fi; }
trap cleanup 0
trap 'exit 130' INT
trap 'exit 143' TERM

# 不依赖 Bash、Python、jq 或 Git。MT 自带工具缺失时给出明确提示。
download() {
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 2 --connect-timeout 20 -o "$2" "$1"
  elif command -v wget >/dev/null 2>&1; then
    wget -O "$2" "$1"
  else
    fail '需要 curl 或 wget，请在 MT 终端启用这些工具或使用 Termux。'
  fi
}

verify_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum < "$1") || fail '无法计算 SHA-256。'
  elif command -v shasum >/dev/null 2>&1; then
    actual=$(shasum -a 256 < "$1") || fail '无法计算 SHA-256。'
  else
    fail '需要 sha256sum 或 shasum 校验下载文件。'
  fi
  [ "${actual%% *}" = "$2" ] || fail '下载文件的 SHA-256 不匹配，未修改配置。'
}

valid_sha() { printf '%s\n' "$1" | LC_ALL=C grep -Eq '^[0-9a-f]{40}$'; }
remote_revision() (
  revision=''
  if command -v curl >/dev/null 2>&1; then
    revision=$(curl -fsSL --connect-timeout 10 --max-time 30 \
      -A 'rime-lince-helper/1.0' -H 'Accept: application/vnd.github.sha' "$API_URL" 2>/dev/null) || revision=''
  elif command -v wget >/dev/null 2>&1; then
    revision=$(wget -qO- --timeout=30 --header='Accept: application/vnd.github.sha' "$API_URL" 2>/dev/null) || revision=''
  fi
  if valid_sha "$revision"; then
    printf '%s\n' "$revision"
    exit 0
  fi

  # GitHub API 有匿名请求限额；提交 Atom 源不需要 API 配额。
  if command -v curl >/dev/null 2>&1; then
    atom=$(curl -fsSL --connect-timeout 10 --max-time 30 -A 'rime-lince-helper/1.0' "$ATOM_URL" 2>/dev/null) || exit 1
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

show_version() {
  if [ -f "$RIME_DIR/others/version" ]; then
    printf '项目版本：%s\n' "$(head -n 1 "$RIME_DIR/others/version")"
  else
    printf '项目版本：未知\n'
  fi
  local_rev=$(local_revision)
  printf '本地提交：%s\n' "$local_rev"
  if [ -e "$RIME_DIR/.git" ] && command -v git >/dev/null 2>&1; then
    if [ -n "$(git -C "$RIME_DIR" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
      printf '工作区：有本地修改，提交号不能代表全部文件\n'
    fi
  fi
  if latest=$(remote_revision 2>/dev/null); then
    printf '远端提交：%s\n' "$latest"
    if [ "$local_rev" = "$latest" ]; then
      printf '状态：本地记录与远端一致（未校验本地文件）\n'
    elif valid_sha "$local_rev"; then
      printf '状态：本地与远端提交不同\n'
    else
      printf '状态：无法比较；可通过安装/更新建立记录\n'
    fi
  else
    printf '远端提交：无法查询；以上为本地记录\n'
  fi
}

prompt() {
  printf '%s' "$1" >&2
  # 管道运行时必须从终端读，不能把后续脚本内容当作答案。
  if ( : </dev/tty ) 2>/dev/null; then
    IFS= read -r answer </dev/tty || return 1
  elif [ -t 0 ] || [ -f "$0" ]; then
    IFS= read -r answer || return 1
  else
    printf '\n无法读取终端，请下载脚本后运行，或使用 --install / --version。\n' >&2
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
  printf '备份目录：%s\n' "$BACKUP"
}

install_or_update() {
  [ ! -e "$RIME_DIR/.git" ] || fail '此目录由 Git 管理，请用 git pull 更新；helper 安装用于无 .git 的用户目录。'
  revision=$(remote_revision 2>/dev/null || true)
  current=$(local_revision)
  if [ -n "$revision" ] && [ "$current" = "$revision" ]; then
    printf '当前已经是最新提交：%s\n' "$revision"
    return 0
  fi
  if [ -n "$revision" ]; then
    printf '用户目录：%s\n目标提交：%s\n' "$RIME_DIR" "$revision"
    archive_ref=$revision
  else
    printf '用户目录：%s\n目标提交：无法确认，将下载 %s 分支\n' "$RIME_DIR" "$BRANCH"
    archive_ref=$BRANCH
  fi
  prepare_work
  mkdir "$WORK/extract"
  # 固定 SHA，避免查询提交后分支继续变化，使版本记录和内容一致。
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
    printf '已更新 %s 个文件，提交：%s\n请重新部署 Rime。\n' "$count" "$revision"
  else
    printf '已更新 %s 个文件，但无法确认提交 SHA。\n请重新部署 Rime，并在网络恢复后查看版本。\n' "$count"
  fi
  cleanup
  WORK=''
}

choose_model_source() {
  cat <<'MENU'
请选择长句模型：
1. Qwen 蒸馏版（默认，20.45 MiB）
2. 华宇标准版（196.84 MiB）
3. 华宇 compact 版（39.03 MiB）
MENU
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
  cat <<'MENU'
请选择下载源：
1. GitHub 官方源（默认）
2. 镜像加速源
MENU
  choice=$(prompt '请输入数字 (1-2，默认 1): ' 1) || fail '未读取到下载源选项。'
  case "$choice" in
    1) ;;
    2)
      MODEL_URL="https://gh-proxy.org/$MODEL_URL"
      MODEL_LICENSE_URL="https://gh-proxy.org/$MODEL_LICENSE_URL"
      ;;
    *) fail '无效的下载源选项。' ;;
  esac
}

download_model() {
  schema=${1:-}
  if [ -z "$schema" ]; then schema=$(prompt '方案名（默认 lince）: ' lince) || fail '未读取到方案名。'; fi
  case "$schema" in ''|*[!a-zA-Z0-9_-]*) fail '方案名只能包含字母、数字、下划线和短横线。' ;; esac
  choose_model_source
  correction=$(prompt '是否启用拼音纠错（ign → ing，Fcitx5-Android 建议开启）？[y/N]: ' N) || fail '未读取到纠错选项。'
  case "$correction" in
    y|Y|yes|YES|Yes) correction=true ;;
    n|N|no|NO|No) correction=false ;;
    *) fail '无效的纠错选项。' ;;
  esac
  contextual=$(prompt '是否启用上下文搭配建议（contextual_suggestions，依赖前端在切框/密码框时销毁会话以防历史串台）？[Y/n]: ' Y) || fail '未读取到上下文建议选项。'
  case "$contextual" in
    y|Y|yes|YES|Yes) contextual=true ;;
    n|N|no|NO|No) contextual=false ;;
    *) fail '无效的上下文建议选项。' ;;
  esac
  printf '将下载%s，并备份、重新生成 %s.custom.yaml。\n' "$MODEL_NAME" "$schema"
  prepare_work
  check_target "$MODEL_FILENAME"
  check_target "$MODEL_FILENAME.LICENSE.txt"
  check_target "$schema.custom.yaml"
  download "$MODEL_URL" "$WORK/model.gram"
  [ -s "$WORK/model.gram" ] || fail '模型下载为空，未修改配置。'
  verify_sha256 "$WORK/model.gram" "$MODEL_SHA256"
  download "$MODEL_LICENSE_URL" "$WORK/upstream-license.txt"
  verify_sha256 "$WORK/upstream-license.txt" "$MODEL_LICENSE_SHA256"
  if [ -n "$MODEL_GPL_URL" ]; then
    download "$MODEL_GPL_URL" "$WORK/gpl.txt"
    verify_sha256 "$WORK/gpl.txt" '3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986'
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
  printf '模型与配置已写入 %s，请重新部署 Rime。\n' "$RIME_DIR"
  if [ "$contextual" = true ]; then
    printf '提示：已启用 contextual_suggestions；clear_composition()/Escape 不会清空 commit_history，跨输入框/密码框隔离依赖前端销毁或重置会话。回退可将其改为 false 后重新部署，或从 %s 恢复原配置。\n' "$BACKUP"
  fi
  cleanup
  WORK=''
}

choose_rerank_model() {
  cat <<'MENU'
请选择 ONNX 神经重排模型（来自 LIPiston/chinese-ime-tiny-rerank）：
1. bge-small-zh-v15（默认推荐，MIT，INT8-full，12.93 MiB）
2. minirbt-h256（Apache-2.0，INT8，9.67 MiB）
3. minirbt-h288（Apache-2.0，INT8-full，6.50 MiB）
4. hfl-rbt3（Apache-2.0，INT8-full，21.32 MiB）
MENU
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
  RERANK_URL=$RERANK_ORIGINAL_URL
  cat <<'MENU'
请选择下载源：
1. GitHub 官方源（默认）
2. 镜像加速源
MENU
  src_choice=$(prompt '请输入数字 (1-2，默认 1): ' 1) || fail '未读取到下载源选项。'
  case "$src_choice" in
    1) ;;
    2) RERANK_URL="https://gh-proxy.org/$RERANK_URL" ;;
    *) fail '无效的下载源选项。' ;;
  esac
}

download_rerank_model() {
  command -v unzip >/dev/null 2>&1 || fail '需要 unzip 解压 ONNX 重排模型包。'
  target_dir=${1:-${RIME_RERANK_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/rime-rerankd}}
  choose_rerank_model
  printf '将下载 %s (%s) 到 %s。\n' "$RERANK_NAME" "$RERANK_LICENSE" "$target_dir"
  mkdir -p "$target_dir"
  prepare_work
  download "$RERANK_URL" "$WORK/rerank.zip"
  [ -s "$WORK/rerank.zip" ] || fail '重排模型下载为空，未修改配置。'
  verify_sha256 "$WORK/rerank.zip" "$RERANK_ZIP_SHA256"
  mkdir "$WORK/rerank_extract"
  unzip -q "$WORK/rerank.zip" -d "$WORK/rerank_extract"
  model_src=$(find "$WORK/rerank_extract" -type f -name 'model.onnx' | head -n 1)
  vocab_src=$(find "$WORK/rerank_extract" -type f -name 'vocab-pruned.txt' | head -n 1)
  notice_src=$(find "$WORK/rerank_extract" -type f -name 'NOTICE.md' | head -n 1)
  [ -n "$model_src" ] && [ -n "$vocab_src" ] || fail '重排模型包缺少 model.onnx 或 vocab-pruned.txt。'
  verify_sha256 "$model_src" "$RERANK_MODEL_SHA256"
  verify_sha256 "$vocab_src" "$RERANK_VOCAB_SHA256"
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
  printf 'ONNX 重排模型已安装到：%s\n' "$target_dir"
  printf '后续步骤：使用 rime-rerankd 加载 model.onnx 与 vocab-pruned.txt，并在方案 *.custom.yaml 挂载 lua_filter@*rerank_filter。\n'
  printf '参考：https://github.com/LIPiston/rime-lince / rime-rerankd contrib/rime_rerank.custom.yaml.example\n'
  cleanup
  WORK=''
}

usage() {
  cat <<'USAGE'
用法（在 Rime 用户目录运行）：
  sh others/scripts/helper.sh                         打开菜单
  sh others/scripts/helper.sh --install               安装/更新配置
  sh others/scripts/helper.sh --grammar [方案名]      下载语言模型
  sh others/scripts/helper.sh --rerank [目标目录]     下载 ONNX 神经重排模型（chinese-ime-tiny-rerank）
  sh others/scripts/helper.sh --version               查看当前版本（网络失败时显示本地记录）
可用 RIME_DIR 指定用户目录，RIME_REPO / RIME_BRANCH 指定来源（默认 LIPiston/rime-lince / main）。
可用 RIME_RERANK_DIR 指定重排模型目录（默认 ~/.local/share/rime-rerankd）。
在线运行：
  curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh
USAGE
}

main() {
  case "${1:-menu}" in
    --install|install|update) install_or_update ;;
    --grammar|grammar) download_model "${2:-}" ;;
    --rerank|rerank) download_rerank_model "${2:-}" ;;
    --version|version) show_version ;;
    --help|-h|help) usage ;;
    menu)
      while :; do
        printf '\nRime 配置助手\n1. 安装/更新\n2. 下载语言模型\n3. 下载 ONNX 重排模型\n4. 当前版本\n0. 退出\n'
        choice=$(prompt '请选择操作: ' '') || fail '未读取到菜单选项。'
        case "$choice" in
          1) install_or_update ;;
          2) download_model ;;
          3) download_rerank_model ;;
          4) show_version ;;
          0) break ;;
          *) printf '请输入 0、1、2、3 或 4。\n' ;;
        esac
      done ;;
    *) usage; exit 1 ;;
  esac
}
main "$@"
)
