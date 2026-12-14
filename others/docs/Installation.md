# 安装指南

本文介绍猞猁拼音的运行要求、安装和更新方式，以及不同平台的配置方法。

[文档中心](README.md) | [功能输入与快捷键速查](Feature-Reference.md) | [仓库文件说明](Repository-Guide.md) | [上游更新与适配](Upstream-Integration.md)

- [要求](#要求)
- [从旧 rime_ice ID 迁移](#从旧-rime_ice-id-迁移)
- [安装](#安装)
  - [手动安装](#手动安装)
  - [东风破 plum](#东风破-plum)
  - [Git 安装](#git-安装)
  - [仓输入法 Hamster](#仓输入法-hamster)
  - [Arch Linux](#arch-linux)
  - [Fcitx5.js](#fcitx5js)
  - [无法使用 lua 的客户端（e.g. Fcitx4）](#linux-fcitx4-或其他无法使用-lua-的客户端)
  - [Fcitx For Android](#fcitx-for-android)

## 要求

猞猁拼音适配当前主流 Rime 客户端，前往 Rime 官网或 app 商店下载最新版客户端即可。

如使用 Linux/Unix 或其他小众客户端，请注意猞猁拼音需要：

- Rime 客户端提供的 librime 版本 ≥ 1.8.5
- 含有 librime-lua 依赖

你可以参考 [rime/librime](https://github.com/rime/librime#frontends) 选择你 librime 的前端。

猞猁拼音的部分功能可能要求更高的 librime 或客户端版本，这些功能会在文档中注明。

## 从旧 rime_ice ID 迁移

项目和全拼方案 ID 已统一为 `rime-lince`。从使用 `rime_ice` 的旧版猞猁拼音或雾凇拼音升级时，先备份 Rime 用户目录，再安装完整新版配置。helper 会保留旧文件，但不会自动迁移自定义补丁和用户词库设置。

| 旧标识或文件 | 新标识或文件 |
| --- | --- |
| `rime_ice.schema.yaml` | `rime-lince.schema.yaml` |
| `rime_ice.dict.yaml` | `rime-lince.dict.yaml` |
| `rime_ice.custom.yaml` | `rime-lince.custom.yaml` |
| `schema: rime_ice` | `schema: rime-lince` |
| `dictionary: rime_ice` | `dictionary: rime-lince` |
| `algebra_rime_ice` | `algebra_rime-lince` |

1. 将旧 `rime_ice.custom.yaml` 中的补丁迁入 `rime-lince.custom.yaml`；若新文件已存在，合并到同一个 `patch:` 下。自定义引用的方案文件、词典名和算法节点也按上表修改。
2. 若 `default.custom.yaml` 自定义了 `schema_list`，将其中的 `rime_ice` 改为 `rime-lince`。双拼和九宫格方案 ID 不变，但新版均使用 `rime-lince` 主词典，也需要更新配置。
3. 若在旧主词典中添加过 `import_tables`，将这些自定义挂载项合并到新版 `rime-lince.dict.yaml`。
4. 需要继续使用已学词汇和词频时，可保留原 `rime_ice.userdb` 目录，并在所用方案的 `.custom.yaml` 中加入下面的配置。全拼使用 `rime-lince.custom.yaml`，双拼使用对应的 `double_pinyin*.custom.yaml`，九宫格使用 `t9.custom.yaml`：

   ```yaml
   patch:
     translator/user_dict: rime_ice
   ```

   这里的旧名称用于读取已有用户词库，项目和方案 ID 仍为 `rime-lince`。如需将用户词库名称也统一为 `rime-lince`，可通过客户端词典管理功能导出旧词库并导入新词库，再移除该补丁；确认迁移成功前保留备份。未设置此补丁时，新配置默认使用 `rime-lince` 用户词库。
5. 重新部署并在方案选单中选择“猞猁拼音”。确认自定义设置和输入正常后，再按需移除不再使用的旧方案和词典文件。

补丁格式可参考 [Rime 定制指南](https://github.com/rime/home/wiki/CustomizationGuide)。

## 安装

> [!IMPORTANT]
> 本项目目前维护手动、helper 和 Plum 安装方式，其余方式由社区维护，不保证及时更新和兼容性。如遇问题，请在本项目 issue 中反馈。

### helper 在线安装与更新

`others/helper.sh` 和 `others/helper.ps1` 提供一个简单的配置助手，菜单包含安装/更新配置、下载语言模型和查看当前版本。脚本以当前目录作为 Rime 用户目录，因此可以直接在手机文件管理器或终端进入 Rime 用户目录后运行。

Unix-like、Linux、macOS、Git Bash 或 Android shell：

```bash
cd /path/to/rime
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/helper.sh | sh
```

也可以指定目录，或直接执行某一项：

```bash
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/helper.sh \
  | RIME_DIR=/path/to/rime sh -s -- --install
sh others/helper.sh --grammar double_pinyin_flypy
sh others/helper.sh --version
```

在 Android 的 MT 管理器中可直接使用第一条命令，或先下载 `helper.sh` 再运行 `sh helper.sh --install`。脚本只依赖 POSIX shell、`curl`/`wget` 以及 `tar`/`unzip` 中的一组工具。

Windows PowerShell：

```powershell
Set-Location C:\path\to\rime
irm https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/helper.ps1 | iex
```

更新配置时，helper 不删除本地文件，并保留 `*.custom.yaml`、`custom_phrase.txt`、`.gram`、用户数据库和 `build/`。更新完成后需要重新部署 Rime。项目版本来自 `others/version`；实际安装的提交记录在用户目录根部的 `.rime-lince-installed-revision`，helper 也能读取旧版 `.rime-ice-installed-revision`，因此没有 `.git` 目录也可以判断更新状态。GitHub API 限流时会尝试提交 Atom 源；两者都不可用时仍可下载分支内容，但会把提交记录标记为未知。

### 手动安装

将仓库打包下载，或者前往 [Release](https://github.com/LIPiston/rime-lince/releases) 界面下载 full.zip，将所有文件复制粘贴到 Rime 前端的配置目录，重新部署即可。

只需要使用或者更新词库的话，可以手动粘贴覆盖 `cn_dicts` `en_dicts` `opencc` 三个文件夹。

注意：猞猁拼音中多个文件可能与其他方案同名冲突，如果是新手想一键安装，请**备份原先配置，清空配置目录**再导入。

如果单独使用词库，注意：`rime-lince.dict.yaml` 下面包含了大写字母，这和配置有些许绑定，可以直接删除，详细说明：[#356](https://github.com/LIPiston/rime-lince/issues/356)

### 东风破 plum

Plum 这是 [Rime 官方](https://github.com/rime/plum) 使用配置管理工具，可以一行命令安装、配置和更新猞猁拼音。

**1. 安装 plum：**

```bash
# 请先安装 git 和 bash，并加入环境变量
# 请确保和 github.com 的连接稳定
cd ~
git clone https://github.com/rime/plum.git plum
# 卸载 plum 只需要删除 ~/plum 文件夹即可
```

plum 的一般用法是：

```bash
cd ~/plum
# 安装配方到官方客户端的 Rime 目录：
bash rime-install {recipe_name}
# 对于非 Squirrel、Weasel 和 iBus 客户端，请通过 rime_dir 变量，手动指定 Rime 用户目录：
rime_dir="$HOME/.local/share/fcitx5/rime" bash rime-install {recipe_name}
```

**2. 安装猞猁拼音配方**

<details>
<summary>℞ 安装或更新全部文件（初次安装先执行这个）</summary>

```bash
bash rime-install LIPiston/rime-lince --deploy
```

</details>

<details>
<summary>℞ 安装或更新所有词库文件（中文、英文和 Emoji）</summary>

词库配方只是更新具体词库文件，并不更新 `rime-lince.dict.yaml` 和 `melt_eng.dict.yaml`，因为用户可能会挂载其他词库。如果更新后部署时报错，可能是增、删、改了文件名，需要检查上面两个文件和词库的对应关系。

```bash
bash rime-install LIPiston/rime-lince:others/recipes/all_dicts --deploy
```

</details>

<details>
<summary>℞ 安装或更新中文词库（`cn_dicts/` 目录内所有文件）</summary>

词库配方只是更新具体词库文件，并不更新 `rime-lince.dict.yaml` 和 `melt_eng.dict.yaml`，因为用户可能会挂载其他词库。如果更新后部署时报错，可能是增、删、改了文件名，需要检查上面两个文件和词库的对应关系。

```bash
bash rime-install LIPiston/rime-lince:others/recipes/cn_dicts --deploy
```

</details>

<details>
<summary>℞ 安装或更新英文词库（`en_dicts/` 目录内所有文件）</summary>

```bash
bash rime-install LIPiston/rime-lince:others/recipes/en_dicts --deploy
```

</details>

<details>
<summary>℞ 安装或更新 Emoji（`opencc/` 目录内所有文件）</summary>

```bash
bash rime-install LIPiston/rime-lince:others/recipes/opencc --deploy
```

</details>

<details><summary>℞ 自动双拼补丁（首次安装后执行，后续更新不需要执行）</summary>

这个配方会在 `radical_pinyin.custom.yaml` 和 `melt_eng.custom.yaml` 里将 `speller/algebra` 修改为对应的双拼拼写，选择一个自己使用的双拼作为参数。

```bash
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin_flypy
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin_mspy
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin_sogou
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin_abc
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin_ziguang
bash rime-install LIPiston/rime-lince:others/recipes/config:schema=double_pinyin_jiajia
```

</details>

<details><summary>℞ 添加语法模型（万象语法模型）（首次安装后执行，后续更新不需要执行）</summary>

```bash
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=rime-lince
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin_flypy
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin_mspy
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin_sogou
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin_abc
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin_ziguang
bash rime-install LIPiston/rime-lince:others/recipes/grammar:schema=double_pinyin_jiajia
```

</details>

<details><summary>℞ 给反查添加音调（首次安装后执行，后续更新不需要执行）</summary>

```bash
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=rime-lince
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin_flypy
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin_mspy
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin_sogou
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin_abc
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin_ziguang
bash rime-install LIPiston/rime-lince:others/recipes/reverse_tone:schema=double_pinyin_jiajia
```

</details>

<details><summary>℞ 下载特定版本的配置</summary>

在仓库后加 `@tag` 即可，例如：

```sh
# Plum 2.0 安装没有 TOML 配方的历史版本时，可用 plum_legacy=1 启用 YAML 配方。
plum_legacy=1 bash rime-install iDvel/rime-ice@2024.05.21:others/recipes/full
```

</details>

<details><summary>℞ 移除所有 lua 依赖</summary>

```bash
plum_legacy=1 bash rime-install LIPiston/rime-lince:others/recipes/no_lua_schema
```

</details>

### Git 安装

您如果熟悉 git 常用操作，可以使用 git clone 命令将本仓库克隆到对应前端的用户目录。由于本库提交历史较多且更改频繁，添加 `--depth` 参数可以显著减少传输体积。

```bash
git clone https://github.com/LIPiston/rime-lince.git Rime --depth 1

# 更新
cd rime/user/path
git pull
```

通过 checkout 命令，您也可以实现更新部分文件的效果。

### 仓输入法 Hamster

参考 [如何导入 Rime 输入方案](https://github.com/imfuxiao/Hamster/wiki/%E5%A6%82%E4%BD%95%E5%AF%BC%E5%85%A5%22%E9%9B%BE%E6%B7%9E%E6%8B%BC%E9%9F%B3%E8%BE%93%E5%85%A5%E6%96%B9%E6%A1%88%22)

仓输入法目前已内置相关 Rime 方案，具体支持情况以客户端版本为准。

使用九宫格，需要同时启用九宫格方案（输入方案设置）和九宫格布局（键盘设置 - 键盘布局 - 中文 9 键）。

### Arch Linux

猞猁拼音请使用上文的手动、helper 或 Plum 方式安装到用户目录。AUR 的 [rime-ice-git](https://aur.archlinux.org/packages/rime-ice-git) 安装的是上游雾凇拼音；猞猁拼音的独立 AUR 包尚未建立。

导入猞猁拼音配置后，可使用[补丁](https://github.com/rime/home/wiki/Configuration#補靪)的方式选择方案。

参考下面的配置示例，修改对应输入法框架用户目录（见下）中的 `default.custom.yaml` 文件

- iBus 为 `$HOME/.config/ibus/rime/`
- Fcitx5 为 `$HOME/.local/share/fcitx5/rime/`

<details>
<summary>default.custom.yaml</summary>

```yaml
patch:
  schema_list:
    - schema: rime-lince
  # 以下按需启用：逗号句号翻页
  key_binder/bindings/+:
    - { when: paging, accept: comma, send: Page_Up }
    - { when: has_menu, accept: period, send: Page_Down }
```

</details>

### Fcitx5.js

在 Release 界面，下载 fcitx5_rime_js-rime-lince.zip，将配置 zip 目标指向此压缩包即可。

### Linux Fcitx4 或其他无法使用 lua 的客户端

1. 完整安装猞猁拼音后，再使用 Plum 配方安装无 Lua 配置：

```bash
plum_legacy=1 bash rime-install LIPiston/rime-lince:others/recipes/no_lua_schema
```

2. 或者手动将 `others/no_lua_schema/` 目录下的文件粘贴并替换用户目录下文件。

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
