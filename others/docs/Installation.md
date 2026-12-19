# 安装指南

本文介绍猞猁拼音的运行要求、安装和更新方式，以及不同平台的配置方法。

[文档中心](README.md) | [功能输入与快捷键速查](Feature-Reference.md) | [仓库文件说明](Repository-Guide.md) | [上游更新与适配](Upstream-Integration.md)

- [要求](#要求)
- [从旧 ID 迁移](#从旧-id-迁移)
- [安装](#安装)
  - [helper 在线安装与更新](#helper-在线安装与更新)
    - [指定操作](#指定操作)
    - [语言模型](#语言模型)
  - [可选静态联想原型](#可选静态联想原型)
  - [手动安装](#手动安装)
  - [东风破 Plum](#东风破-plum)
  - [CyIME](#cyime)
  - [Git 安装](#git-安装)
  - [Fcitx5.js](#fcitx5js)
  - [Fcitx For Android](#fcitx-for-android)

## 要求

猞猁拼音适配当前主流 Rime 客户端，前往 Rime 官网或 app 商店下载最新版客户端即可。

如使用 Linux/Unix 或其他小众客户端，请注意猞猁拼音需要：

- Rime 客户端提供的 librime 版本 ≥ 1.8.5
- 含有 librime-lua 依赖

你可以参考 [rime/librime](https://github.com/rime/librime#frontends) 选择你 librime 的前端。

猞猁拼音的部分功能可能要求更高的 librime 或客户端版本，这些功能会在文档中注明。

## 从旧 ID 迁移

全拼方案 ID、主词典名和 Plum 配方 ID 已统一为 `lince`。从旧版猞猁拼音或雾凇拼音升级时，先备份 Rime 用户目录，再安装完整新版配置。helper 会保留旧文件，但不会自动迁移自定义补丁和用户词库设置。

| 旧标识或文件 | 新标识或文件 |
| --- | --- |
| `rime_ice.schema.yaml` | `lince.schema.yaml` |
| `rime_ice.dict.yaml` | `lince.dict.yaml` |
| `rime_ice.custom.yaml` | `lince.custom.yaml` |
| `schema: rime_ice` | `schema: lince` |
| `dictionary: rime_ice` | `dictionary: lince` |
| `algebra_rime_ice` | `algebra_lince` |
| `rime-lince.schema.yaml`、`rime_lince.schema.yaml` | `lince.schema.yaml` |
| `rime-lince.dict.yaml`、`rime_lince.dict.yaml` | `lince.dict.yaml` |
| `rime-lince.custom.yaml`、`rime_lince.custom.yaml` | `lince.custom.yaml` |
| `schema: rime-lince`、`schema: rime_lince` | `schema: lince` |
| `dictionary: rime-lince`、`dictionary: rime_lince` | `dictionary: lince` |
| `algebra_rime-lince`、`algebra_rime_lince` | `algebra_lince` |

将旧 `rime_ice.custom.yaml` 中的补丁迁入 `lince.custom.yaml`，并将自定义 `schema_list`、词典引用和算法节点按表更新。若曾在旧主词典中添加 `import_tables`，请合并到新版 `lince.dict.yaml`。旧用户词库应按下方同步数据迁移方法合并到 `lince.userdb`；不要同时保留多个旧名称，否则同步时会把它们当成不同词典。

双拼和九宫格方案 ID 保持不变，但新版均使用 `lince` 主词典；请检查自定义配置中的词典引用。

补丁格式可参考 [Rime 定制指南](https://github.com/rime/home/wiki/CustomizationGuide)。

### 迁移用户词库和同步数据

Rime 按用户目录中的 `*.userdb` 文件夹名识别用户词库，并按同名的 `*.userdb.txt` 文件同步。`rime-lince`、`rime_lince` 和 `lince` 是三个不同的名称；如果旧文件夹或同步目录中同时存在前两个名称，部署后仍会导出多份数据。

先退出 Weasel 和其他 Rime 前端，并在 Rime 用户目录中备份整个目录，再用对应客户端提供的 `rime_dict_manager`（Windows 通常为 `rime_dict_manager.exe`）完成合并。下面的 PowerShell 示例会收集旧数据库和所有同步目录中的快照，改写快照中的数据库名并通过 `--restore` 合入统一的 `lince` 数据库：

```powershell
$manager = "rime_dict_manager.exe"
$legacyNames = @("rime-lince", "rime_lince", "rime_ice")
$temp = Join-Path $env:TEMP ("rime-lince-migrate-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $temp | Out-Null

foreach ($name in $legacyNames) {
    if (Test-Path "$name.userdb") {
        & $manager --export $name (Join-Path $temp "$name.userdb.txt")
        if ($LASTEXITCODE -ne 0) { throw "导出失败：$name" }
    }
    if (Test-Path "sync") {
        Get-ChildItem sync -Directory | ForEach-Object {
            $snapshot = Join-Path $_.FullName "$name.userdb.txt"
            if (Test-Path $snapshot) {
                Copy-Item $snapshot (Join-Path $temp ("$name-" + $_.Name + ".userdb.txt"))
            }
        }
    }
}

Get-ChildItem $temp -Filter "*.userdb.txt" | ForEach-Object {
    $snapshot = $_.FullName
    $text = [IO.File]::ReadAllText($snapshot, [Text.Encoding]::UTF8)
    if ($text -notmatch '(?m)^#@/db_name\t') { throw "快照缺少数据库名称：$snapshot" }
    $text = [regex]::Replace($text, '(?m)^#@/db_name\t[^\r\n]*', "#@/db_name`tlince")
    [IO.File]::WriteAllText($snapshot, $text, [Text.UTF8Encoding]::new($false))
    & $manager --restore $snapshot
    if ($LASTEXITCODE -ne 0) { throw "合并失败：$snapshot" }
}
& $manager --export lince (Join-Path $temp "lince.userdb.txt")
if ($LASTEXITCODE -ne 0) { throw "导出 lince.userdb 失败" }
```

确认最后导出的 `lince.userdb.txt` 包含需要保留的词条后，将旧数据库和旧同步快照移到临时目录中的备份，再执行一次同步：

```powershell
$legacyBackup = Join-Path $temp "legacy"
$dbBackup = Join-Path $legacyBackup "userdb"
$syncBackup = Join-Path $legacyBackup "sync"
New-Item -ItemType Directory -Path $dbBackup, $syncBackup -Force | Out-Null

foreach ($name in $legacyNames) {
    if (Test-Path "$name.userdb") {
        Move-Item "$name.userdb" (Join-Path $dbBackup "$name.userdb")
    }
    if (Test-Path "sync") {
        Get-ChildItem sync -Directory | ForEach-Object {
            $snapshot = Join-Path $_.FullName "$name.userdb.txt"
            if (Test-Path $snapshot) {
                Move-Item $snapshot (Join-Path $syncBackup ("$name-" + $_.Name + ".userdb.txt"))
            }
        }
    }
}
& $manager --sync
if ($LASTEXITCODE -ne 0) { throw "Rime 同步失败" }
& $manager --list
```

`--list` 中应能看到 `lince`，且不再出现 `rime-lince`、`rime_lince` 或 `rime_ice`。每台会同步此 Rime 账户的设备都需安装新配置并完成相同迁移，否则旧设备仍会生成旧名称的快照。完成验证后可按需清理 `$temp`；如果使用的客户端没有 `rime_dict_manager`，请用其词库快照合并功能完成同样的迁移，并保留旧数据备份直到确认同步正常。

## 安装

> [!IMPORTANT]
> 本项目维护手动、helper、Plum 安装方式和 CyIME 方案包。其余方式由社区维护，如遇问题，请在本项目 issue 中反馈。

### helper 在线安装与更新

[helper.sh](../scripts/helper.sh) 和 [helper.ps1](../scripts/helper.ps1) 提供一个简单的配置助手，菜单包含安装/更新配置、下载语言模型和查看当前版本。脚本以当前目录作为 Rime 用户目录，因此可以直接在手机文件管理器或终端进入 Rime 用户目录后运行。

Unix-like、Linux、macOS、Git Bash 或 Android shell：

```bash
cd /path/to/rime
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh
```

在 Android 的 MT 管理器中可直接使用第一条命令，或先下载 `helper.sh` 再运行 `sh helper.sh --install`。脚本只依赖 POSIX shell、`curl`/`wget` 以及 `tar`/`unzip` 中的一组工具。

Windows PowerShell：

```powershell
Set-Location C:\path\to\rime
irm https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.ps1 | iex
```

更新配置时，helper 不删除本地文件，并保留 `*.custom.yaml`、`custom_phrase.txt`、`.gram`、用户数据库和 `build/`。更新完成后需要重新部署 Rime。项目版本来自 `others/version`；实际安装的提交记录在用户目录根部的 `.rime-lince-installed-revision`，helper 也能读取旧版 `.rime-ice-installed-revision`，因此没有 `.git` 目录也可以判断更新状态。GitHub API 限流时会尝试提交 Atom 源；两者都不可用时仍可下载分支内容，但会把提交记录标记为未知。

没有 `.git` 的普通用户目录可以使用配置助手；Git 管理的目录请使用 [Git 安装](#git-安装)中的 `git pull` 更新。

#### 指定操作

在 Rime 用户目录中，可以跳过主菜单直接执行某一项：

```bash
# 安装或更新完整配置
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh -s -- --install
# 下载语言模型
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh -s -- --grammar
# 查看当前版本
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh -s -- --version
```

通过 `RIME_DIR` 指定 Rime 用户目录：

```bash
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh \
  | RIME_DIR=/path/to/rime sh -s -- --install
```

下载语言模型时可在 `--grammar` 后附带方案 ID，例如小鹤双拼：

```bash
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh \
  | sh -s -- --grammar double_pinyin_flypy
```

Windows PowerShell 可先下载脚本，再使用 `-Action` 指定操作。以下命令同样在 Rime 用户目录运行：

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.ps1 -OutFile helper.ps1
.\helper.ps1 -Action install
.\helper.ps1 -Action grammar -Schema double_pinyin_flypy
.\helper.ps1 -Action version
```

每条命令独立使用；`-Action grammar` 不附带 `-Schema` 时会提示输入方案 ID，默认 `lince`。需要指定其他用户目录时，可附加 `-RimeDir "C:\path\to\rime"`。下载后的 shell 脚本也可以用 `sh helper.sh --install`、`sh helper.sh --grammar` 或 `sh helper.sh --version` 运行。

#### 语言模型

在配置助手菜单选择「下载语言模型」，或使用上面的 `--grammar` / `-Action grammar` 命令。输入方案 ID 后选择模型，直接回车默认使用 **Qwen 蒸馏版**：

| 选项 | 文件与下载体积 | 固定来源 | 许可依据 |
| --- | --- | --- | --- |
| 1. Qwen 蒸馏版（默认） | `qwen-zh-hans.gram`，20.45 MiB | [LufsX/rime `01f2125…`](https://github.com/LufsX/rime/tree/01f2125a13f0d8feb22c2582d2e2582c133ba320) | 上游仓库 GPL 第 3 版声明；教师模型与语料保留各自条款。 |
| 2. 华宇标准版 | `zh-hans-t-essay-bgw.gram`，196.84 MiB | [lotem/rime-octagram-data `20260712`](https://github.com/lotem/rime-octagram-data/releases/tag/20260712) | LGPL 第 3 版。 |
| 3. 华宇 compact 版 | `zh-hans-t-essay-bgw-compact.gram`，39.03 MiB | 同上 | LGPL 第 3 版。 |

华宇选项沿用旧入口名称，当前实际下载 Rime octagram-data 的「八股文」简化字二元词模型；旧的 `zh-hans-t-huayu-v7-bgw.gram` 下载地址已失效。两个版本的来源与许可均按当前文件登记，不能从旧文件名推定。Qwen 选项只加载离线 `.gram`，不运行或下载教师大模型，也不自动安装上游的 `sentence_rank.bin`、Lua 重排器、词库或 `predict.db`。本项目不再主动适配万象拼音模型。

[长句模型评估与验证](Language-Models-Evaluation.md)记录了 Qwen、华宇两版和万象的本地对比，以及自行蒸馏收益尚未验证的边界；测试样本来自 Qwen 模型上游，结果不代表独立通用排名。

然后选择 GitHub 官方源或镜像加速源（默认官方源），再选择是否启用拼音纠错。helper 校验固定 SHA-256，并在模型旁写入 `<模型文件名>.LICENSE.txt`，包含来源、校验值及许可全文；华宇两版另附 LGPL 引用的 GPL 全文。镜像选项用于 GitHub 文件，补充的 GPL 全文从 GNU 网站取得。Shell 版校验需 `sha256sum` 或 `shasum`。模型或许可下载、校验失败时不替换已有模型与补丁。

helper 会将已有的 `<方案名>.custom.yaml`、所选同名模型及其许可附件备份到 `.rime-lince-backups/`，再重新生成语言模型补丁；原补丁不会自动合并，请按需从备份中合并其他自定义设置。选择其他模型只切换补丁引用，已下载的其他版本仍保留。完成后重新部署 Rime。三种模型沿用猞猁 helper 现有的语法参数；默认推荐不代表移植了上游完整方案或复现其评测成绩。再分发模型时请一并保留许可附件，并核对[完整来源与许可边界](licenses/Language-Models-NOTICE.md)。

### 可选静态联想原型

全拼和小鹤、微软、自然码三种双拼提供[静态联想可选入口](Prediction.md)，需要支持 `Component.Processor` 的 librime-lua、原生 predictor 插件及另行生成的 `predict.db`。普通安装会携带可选配置和 Lua，基础方案不引用它，不要求安装 predictor；CyIME 专用包暂不接入。当前提供原创功能夹具与来源冻结的公共统计试验库，尚无经过独立质量验收的正式预测库或猞猁 `.gram`。

请按联想文档先在测试用户目录生成并验证样本，将 `lince_prediction:/patch` 合并到个人方案补丁，再部署并打开「联想开」。本原型不使用万象模型；上面的 helper 语言模型下载菜单是已有的独立功能，不会生成或启用本原型。后续使用 helper 重写语言模型补丁时，需从备份合并联想等自定义设置。

### 手动安装

将仓库打包下载，或者前往 [Release](https://github.com/LIPiston/rime-lince/releases) 界面下载 full.zip，将所有文件复制粘贴到 Rime 前端的配置目录，重新部署即可。

只需要使用或者更新词库的话，可以手动粘贴覆盖 `cn_dicts` `en_dicts` `opencc` 三个文件夹。

注意：猞猁拼音中多个文件可能与其他方案同名冲突，如果是新手想一键安装，请**备份原先配置，清空配置目录**再导入。

如果单独使用词库，注意：`lince.dict.yaml` 下面包含了大写字母，这和配置有些许绑定，可以直接删除，详细说明：[#356](https://github.com/LIPiston/rime-lince/issues/356)

### 东风破 Plum

[东风破 Plum](https://github.com/rime/plum) 是 Rime 的配置管理工具。仓库提供一套完整安装配方，包含全拼、小鹤／微软／自然码三种双拼、九键、14 键和配套词库。其他双拼方案已移除，不再维护。安装或更新前请备份 Rime 用户目录，尤其是 `custom_phrase.txt`，旧版 Plum 会覆盖同名文件。

**Plum 2** 使用 [recipe.toml](../../recipe.toml)。已有 `rime` 命令可跳过工具安装。Linux 请先安装 librime 和 Lua 插件。Linux 和 macOS 用户可在终端运行以下命令安装 Plum。

```bash
curl -fsSL https://raw.githubusercontent.com/rime/plum/master/rime-install | bash
```

Windows 用户可在 PowerShell 中安装 Plum。

```powershell
irm https://raw.githubusercontent.com/rime/plum/master/rime-install.ps1 | iex
```

重新打开终端，运行以下命令安装或更新并部署到自动检测的输入法前端。需要指定 Fcitx5 时，将 `auto` 换成 `fcitx5-rime`。

```sh
rime install LIPiston/rime-lince --deploy --frontend auto
```

**旧版 Plum** 使用 [recipe.yaml](../../recipe.yaml)。在已克隆的 `plum` 目录中运行，安装后手动重新部署 Rime。使用非默认用户目录时，可在命令前加上 `rime_dir="$HOME/.local/share/fcitx5/rime"`。

```bash
plum_legacy=1 bash rime-install LIPiston/rime-lince
```

如需单独更新词库，可按[手动安装](#手动安装)说明覆盖相应目录；语言模型可通过[配置助手](#helper-在线安装与更新)下载和配置。

### CyIME

1. 下载 Nightly 的 [rime-lince-cyime.zip](https://github.com/LIPiston/rime-lince/releases/download/nightly/rime-lince-cyime.zip)，保留 ZIP 格式。包内已包含九键、14 键方案和键盘绑定。
2. 在 [CyIME](https://github.com/Cyletix/CyIME) 打开「设置 → 语言与方案 → 导入方案」，选择 `rime-lince-cyime.zip`，等待部署完成。
3. 默认启用「猞猁拼音」全拼。需要双拼、九键或 14 键时，在已安装方案中启用对应的「猞猁拼音 · …」方案。英文与部件拆字作为依赖随包安装，无需单独启用。
4. 打开键盘工具栏的键盘布局面板，选择九键或 14 键后，还要在下方方案列表选中对应的「猞猁拼音 · …」。只切换布局可能仍在使用 CyIME 内置方案。

CyIME 1.16.11 导入后可能仍缓存旧的前端配置；已完成安装和部署却看不到新绑定时，重启 CyIME 再选择方案。

从旧版更新时请重新导入 `rime-lince-cyime.zip`。全拼和三种保留的双拼显示为「自定义编码 · 26键」，这样 CyIME 会把大写字母、数字和运算符交给 Rime 处理。原有拼写方式不变，但不能使用 CyIME 内置的拼音编辑条。

在中文 26 键键盘上输入 `uUshuishuishui` 可拆出「淼」，输入 `cC1+2` 可得到 `3`。请用数字行、角标或长按键输入数字和半角运算符。切到独立数字面板后，按键不会接入当前功能编码。专用包在全拼、双拼方案中保留半角 `/`，普通拼音后输入 `/` 会上屏首选词及斜杠，计算器中的除号也使用 `/`。

专用包使用全拼 ID `lince`，九键使用 `lince_t9`，14 键使用 `lince_14jian`，双拼和辅助方案 ID 加上 `lince_` 前缀以避开内置方案。旧包的九键 ID `t9` 会被 CyIME 归并为内置 `t9_pinyin`；更新后请重新启用猞猁九键。全局设置和自定义短语由 CyIME 管理。请使用专用包，直接导入 `full.zip` 可能覆盖内置雾凇拼音的同名资源。

包内的 `xime.custom.yaml` 将 `lince_t9` 和 `lince_14jian` 绑定到对应键盘，CyIME 同时保留内置键盘绑定。它属于 CyIME 前端配置，使用顶层 `keyboard:` 等字段，不使用 Rime 的 `patch:` 格式。CyIME 1.16.11 从本地 ZIP 导入时会整体替换已有同名文件，且冲突列表不列出该文件。已有个人键帽、手势、主题或其他方案绑定时，先备份，导入后将这些设置合并回去。Rime 的 `<方案ID>.custom.yaml` 也可能被同名导入文件替换；`default.custom.yaml` 由客户端管理，ZIP 导入保留已有文件。

切换到「猞猁拼音 · 中文14键」，点按 `bn ui gh as op` 可得到「不好」和「你好」等候选。首键滑动选 `n` 可排除「不好」。

CyIME 1.16.11 尚未接通 Rime 原生方案选单的 `F4`、Ctrl+反引号快捷键。切换方案请使用客户端的布局面板；桌面端的方案选单说明不直接适用于 CyIME。

### Git 安装

您如果熟悉 git 常用操作，可以使用 git clone 命令将本仓库克隆到对应前端的用户目录。由于本库提交历史较多且更改频繁，添加 `--depth` 参数可以显著减少传输体积。

```bash
git clone https://github.com/LIPiston/rime-lince.git Rime --depth 1

# 更新
cd rime/user/path
git pull
```

通过 checkout 命令，您也可以实现更新部分文件的效果。

### Fcitx5.js

在 Release 界面，下载 fcitx5_rime_js-rime-lince.zip，将配置 zip 目标指向此压缩包即可。

### Fcitx For Android

先下载并安装 `Fcitx For Android app` + `plugin.rime`：

1. 在输入法设置界面里面，点击 `Addons`，启用 Rime 插件，然后返回设置界面，点击 `Input Methods`，添加 Rime 中州韵输入法。
2. 到猞猁拼音 Release 界面下载 `full.zip`。
3. 在文件浏览器导航到：`/storage/emulated/0/Android/data/org.fcitx.fcitx5.android/files/data/`。
4. 文件夹若不存在 `rime` 目录，新建名为 `rime` 的文件夹；如果存在，首次安装请清空该文件夹，后续更新不需要清空。
5. 解压、替换压缩包里面的所有内容到 `rime` 目录下
6. 返回主界面，点击 `Reload Config`，部署完成后，点击 `🌐`，切换为 Rime。

## 相关主题

- 安装后查询输入入口：参阅[功能输入与快捷键速查](Feature-Reference.md)。
- 查看配置文件用途：参阅[仓库文件说明](Repository-Guide.md)。
- 返回[文档中心](README.md)浏览全部项目文档。
