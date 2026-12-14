# 仓库文件说明

本文说明猞猁拼音的文件布局，以及各类文件在项目中的用途。

## 本文内容

- [词库与映射](#词库与映射)
- [输入方案与配置](#输入方案与配置)
- [扩展与维护工具](#扩展与维护工具)
- [本地验证](#本地验证)
- [相关主题](#相关主题)

## 文档导航

- [文档中心](README.md)
- [上游更新与适配](Upstream-Integration.md)
- [安装指南](Installation.md)
- [功能输入与快捷键速查](Feature-Reference.md)
- [更新日志](Changelog.md)
- [致谢与许可](Credits.md)

## 词库与映射

### 中文词库

`cn_dicts/` 保存 Rime 实际加载的中文词库。词库数据跟随 rime-ice 上游，本仓库按需同步，不单独维护词条：

| 文件 | 用途 |
| --- | --- |
| `8105` | 常用汉字单字。 |
| `41448` | 大字表，主要收录生僻字；是否启用以主词典引用清单为准。 |
| `base` | 核心词库，收录两字词和常用词。 |
| `ext` | 扩展词库，包含需要注音的扩展词条。 |
| `tencent` | 大词库，主要收录不带注音的词条。 |

`rime-lince.dict.yaml` 是主词典引用清单，列出 Rime 加载的 `cn_dicts/` 词库，并包含少量字母、数字等条目。词库及引用清单随上游同步；猞猁拼音的本地功能改动不应顺带改写这些上游数据。

### 英文及中英混合词库

- `en_dicts/en.dict.yaml`：核心英文词库。
- `en_dicts/en_ext.dict.yaml`：扩展英文词库，收录网络用语、产品名称、特别缩写和标准名称等。
- `en_dicts/cn_en*.txt`：全拼和各双拼直接使用的中英混合词库，跟随 rime-ice 上游同步。
- `melt_eng.dict.yaml`：英文方案主词典引用清单，挂载具体英文词库。

### OpenCC 映射

`opencc/emoji.txt` 和 `opencc/others.txt` 是 Rime 使用的 Emoji 和特殊词映射，跟随 rime-ice 上游同步。其他简繁映射及其引用关系也在 `opencc/` 下。

## 输入方案与配置

- `*.schema.yaml`：输入方案，定义拼写规则、翻译器、过滤器和词库引用。
- `*.dict.yaml`：方案引用的主词典文件，通常在文件头列出词库源文件。格式遵循仓库既有写法，与标准 YAML 略有不同。
- `default.yaml`：全局默认设置，包括启用方案和通用行为。
- `weasel.yaml`：小狼毫配置。
- `squirrel.yaml`：鼠须管配置。
- `recipe.yaml`：Plum 默认配方。
- `symbols_v.yaml`、`symbols_caps_v.yaml` 等 `symbols*` 文件：控制 `v`/`V` 模式下的符号输入。
- `custom_phrase.txt`：全拼自定义短语。

## 扩展与维护工具

- `lua/`：使用 `librime-lua` API 的扩展脚本。
- `radical_pinyin.*.yaml` 和 `lua/search.lua`：与 [部件拆字方案上游](https://github.com/mirtlecn/rime-radical-pinyin) 关联。改动前先核对上游实现，并检查猞猁拼音所需的兼容适配。
- `others/script/helper.sh`、`helper.ps1`：安装、更新配置，下载语言模型和查看版本。
- `others/script/lint/` 和 `others/script/Makefile`：本地 YAML、Lua 检查工具。
- `others/recipes/`：用于安装不同配置组合的 Plum 配方。

## 本地验证

猞猁拼音以 rime-ice 的成品配置和数据为基础进行二次适配。仓库不再保留 Go 词库生成器；词库、中英混输和 OpenCC 映射由上游提供，项目功能变更在本地 Rime 客户端验证。

修改配置或 Lua 文件后，运行本地检查：

```bash
make -C others/script/ lint
```

词库、映射和功能改动需要在本地客户端重新部署并验证后再提交。更多验证要求见[仓库协作指南](../../AGENTS.md#本地验证)。

## 相关主题

- 初次安装或更新：参阅[安装指南](Installation.md)。
- 查询输入功能：参阅[功能输入与快捷键速查](Feature-Reference.md)。
- 查看项目变更和来源：参阅[更新日志](Changelog.md)及[致谢与许可](Credits.md)。
- 查看如何审查和适配上游改动：参阅[上游更新与适配](Upstream-Integration.md)。
