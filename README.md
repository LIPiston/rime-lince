# 猞猁拼音（rime-lince）
![alt text](others/demo-lipiston.png)

> Lince 是西班牙语和葡萄牙语中“猞猁”的意思，对应英语的 *lynx*。  
本项目从原始上游 [rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) 分支发展而来，是在原项目基础上独立修改、扩展和维护的衍生版本，并非雾凇拼音官方发行版。    
猞猁拼音现由独立仓库 [LIPiston/rime-lince](https://github.com/LIPiston/rime-lince) 承载；上游词库、修复和功能会按猞猁拼音的配置、项目结构与发布方式逐项适配，并保留原项目及第三方内容的来源、版权和许可说明。

**[文档中心](others/docs/README.md)** | **[功能输入与快捷键速查](others/docs/Feature-Reference.md)**  
  
全拼和双拼都可输入 **`uhelp`**，在候选窗查看日期时间、`uU` 拆字、计算器等功能的触发词和常用快捷键，按 `-` / `=` 翻页、Esc 退出。全拼 `vhelp` / `vlist`、双拼 `Vhelp` / `Vlist` 专门查看 v/V 模式的字符变体和符号分类，例如 `vsj` 是时间符号，`sj` 才是全拼的当前时间。更新配置后需重新部署。

仓库独立维护自然码、小鹤和首道三种双拼，各自的主方案配置不互相继承；微软及其他双拼方案和配套中英混输码表已移除，不再维护。首道方案 ID 为 `double_pinyin_shoudao`，默认启用首道键位的英文派生、混输与拆字；安装和键位见[首道双拼说明](others/docs/Feature-Reference.md#首道双拼)。

## 修改清单  

- 来自 [CPD](https://github.com/wuhgit/CustomPinyinDictionary) 的大词库
- [萌娘百科词库](https://github.com/outloudvi/mw2fcitx)
- 自动更新的 [Minecraft 词库](https://github.com/LIPiston/fcitx5-pinyin-minecraft)
- 小狼毫配有 macOS、Windows 10/11 和微信键盘风格主题，来源与作者见[致谢与许可：皮肤与配色](others/docs/Credits.md#皮肤与配色)
- 鼠须管可选 macOS Liquid Glass 横向候选栏主题，安装方法见[安装指南](others/docs/Installation.md#鼠须管-macos-liquid-glass-主题)

## 许可

猞猁拼音主体及对雾凇拼音的修改采用 [GPL-3.0-only](LICENSE)。第三方词库、映射、脚本和农历数据库中的网站资料各自保留原许可或使用条件。萌娘百科和 Minecraft Wiki 的相关内容限非商业性使用；农历数据库采用的香港天文台网站资料商用须事先取得书面授权。英语主词库改用固定 SCOWL size 35，按其原始宽松许可保留版权与声明。使用或再分发前，请按文件查阅[致谢与许可](others/docs/Credits.md)。

## HOW-TO-USE

如果你需要完整使用猞猁拼音，请先备份 Rime 用户文件夹，再将整个 `full.zip` 解压到该目录并重新部署。全拼方案、主词典和 Plum 配方 ID 统一使用 `lince`，对应文件为 `lince.schema.yaml`、`lince.dict.yaml`。仓库和发行包仍使用 `rime-lince`。从旧配置升级时，需要迁移自定义补丁、方案列表和用户词库设置，详见[旧 ID 迁移说明](others/docs/Installation.md#从旧-id-迁移)。

- [东风破 Plum](others/docs/Installation.md#东风破-plum) 用户可运行 `rime install LIPiston/rime-lince --deploy --frontend auto` 安装或更新。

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

Linux、macOS、Git Bash 和 Android MT 管理器：

```bash
curl -fsSL https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.sh | sh
```

Windows PowerShell：

```powershell
irm https://raw.githubusercontent.com/LIPiston/rime-lince/main/others/scripts/helper.ps1 | iex
```

直接指定安装、下载语言模型或查看版本，以及指定目录、双拼方案的用法，见[安装指南：指定操作](others/docs/Installation.md#指定操作)。

请在 Rime 用户文件夹中运行。安装/更新配置会保留自定义补丁、自定义短语、语言模型、用户词库和 `build/`，完成后请重新部署 Rime。没有 `.git` 的普通用户目录使用配置助手；Git 管理的目录请使用 `git pull` 更新。

### 语言模型 / 语法模型

语法模型可以让长句候选更自然。配置助手默认推荐 Qwen 蒸馏版，同时保留华宇标准版和 compact 版，可下载并为全拼、双拼方案写入配置。模型效果与测试限制见[长句模型评估](others/docs/Language-Models-Evaluation.md)；来源、独立许可和备份说明见[安装指南：语言模型](others/docs/Installation.md#语言模型)及[致谢与许可](others/docs/Credits.md#可选长句模型)。
