# LIPiston/rime-ice 
![alt text](others/demo-lipiston.png)

LIPiston 修改的 rime-ice  

> **准备迁移**：本项目正在准备以独立名称迁移，作为基于 [雾凇拼音（rime-ice）](https://github.com/iDvel/rime-ice) 衍生、由 LIPiston 独立维护的 Rime 输入方案继续发展。迁移后计划定期同步上游词库、修复与兼容的功能更新，并保留原项目及第三方贡献的版权、来源和许可说明。本项目并非雾凇拼音官方发行版。新名称、仓库地址和迁移时间尚未确定，将在此公布；目前继续使用本仓库。

**[功能输入与快捷键速查](others/docs/功能速查.md)**：全拼和双拼都可输入 **`uhelp`**，在候选窗查看日期时间、`uU` 拆字、计算器等功能的触发词和常用快捷键，按 `-` / `=` 翻页、Esc 退出。全拼 `vhelp` / `vlist`、双拼 `Vhelp` / `Vlist` 专门查看 v/V 模式的字符变体和符号分类，例如 `vsj` 是时间符号，`sj` 才是全拼的当前时间。更新配置后需重新部署。

原本的[readme](README-original.md)

默认翻页键是退格键前面的`- =`

## 修改清单  

- 来自 [cpd](https://github.com/wuhgit/CustomPinyinDictionary) 的大词库
- 萌娘百科词库
- 自动更新的 搜狗热词
- 自动更新的 Minecraft词库
- 添加了好几个配色（懒得做演示了）

## HOW-TO-USE

如果你需要使用一整个由 LIPiston 修改的 rime-ice，就需要将一整个`full.zip`解压导入到用户文件夹（其实最好是删完整个用户文件夹然后导入一整个`full.zip`，因为我的rime-ice跟原本的rime-ice有点冲突）

### 用户文件夹路径

- Weasel: `%APPDATA%\Rime`
- Squirrel: `~/Library/Rime`
- iBus: `~/.config/ibus/rime`
- Fcitx5: `~/.local/share/fcitx5/rime/`

### 配置助手

可以在 Rime 用户文件夹中在线运行配置助手，菜单提供：

- 安装/更新配置
- 下载语言模型
- 查看当前版本

Android MT 管理器、Linux、macOS 和 Git Bash：

```bash
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/helper.sh | sh
```

Windows PowerShell：

```powershell
irm https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/helper.ps1 | iex
```

也可以直接指定操作：

```bash
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/helper.sh | sh -s -- --install
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/helper.sh | sh -s -- --grammar
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/helper.sh | sh -s -- --version
```

请在 Rime 用户文件夹中运行。配置助手会保留自定义补丁、自定义短语、语言模型、用户词库和 `build/`，更新或下载完成后请重新部署 Rime。没有 `.git` 的普通用户目录使用配置助手；Git 管理的目录请使用 `git pull` 更新。

### 语言模型 / 语法模型

语法模型可以让长句候选更自然。默认推荐使用[万象语法模型](https://github.com/amzxyz/RIME-LMDG/releases/tag/LTS)，也可以选择[现代汉语常用语库 / 华宇语言模型](https://github.com/boomker/rime-fast-xhup/releases/tag/v1.0.0)。

在 Rime 用户文件夹运行脚本，下载 `.gram` 并生成对应的 `<方案名>.custom.yaml`，然后重新部署 Rime。

Unix-like / Git Bash：

```bash
curl -sL https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/get-grammar-bash.sh | bash
```

脚本会从当前终端读取选项，因此可直接使用上面的命令；不要将额外输入再管道给 `bash`。

Windows PowerShell：

```powershell
irm https://raw.githubusercontent.com/LIPiston/rime-ice/main/others/get-grammar-powershell.ps1 | iex
```

默认会配置 `rime_ice.custom.yaml`。如果要给双拼方案配置，可以传入方案名：

```bash
bash others/get-grammar-bash.sh double_pinyin_flypy
```

```powershell
powershell -ExecutionPolicy Bypass -File others/get-grammar-powershell.ps1 double_pinyin_flypy
```

脚本会询问是否启用拼音纠错（如 `ign` → `ing`）。Fcitx5-Android 用户建议选择开启；其他平台可按需开启，不会默认强制开启。

脚本生成的配置会覆盖对应的 `<方案名>.custom.yaml`，并先创建 `.bak.时间戳` 备份。生成的配置默认使用更稳的模型参数。开启拼音纠错后会额外写入 `"translator/enable_correction": true`：

```yaml
patch:
  # 启用拼音纠错（如 ign → ing），Fcitx5-Android 用户建议开启
  "translator/enable_correction": true
  grammar:
    language: wanxiang-lts-zh-hans
    collocation_max_length: 6
    collocation_min_length: 3
    collocation_penalty: -14
    non_collocation_penalty: -6
    weak_collocation_penalty: -100
    rear_penalty: -20
  translator/contextual_suggestions: false
  translator/max_homophones: 8
  translator/max_homographs: 8
```

Fcitx5-Android 用户如果没有运行脚本，也可以把下面这段补丁加到对应方案的 `<方案名>.custom.yaml`：

```yaml
patch:
  # 启用拼音纠错（如 ign → ing），建议保持 true
  "translator/enable_correction": true
```
