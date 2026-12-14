# 仓库文件说明

本文说明猞猁拼音的文件布局、源文件与生成文件的关系，以及不同类型内容的维护位置。

## 本文内容

- [词库与映射](#词库与映射)
- [输入方案与配置](#输入方案与配置)
- [扩展与维护工具](#扩展与维护工具)
- [构建与验证](#构建与验证)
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

中文词库源文件位于 `cn_dicts/`：

| 文件 | 用途与维护规则 |
| --- | --- |
| `8105` | 常用汉字单字。 |
| `41448` | 默认不启用的大字表，主要收录生僻字。 |
| `base` | 核心词库，收录两字词和常用词。词条需要注音和词频；两字词放在此文件。 |
| `ext` | 扩展词库。词条需要注音和词频；多音字词条放在此文件。 |
| `tencent` | 大词库。通常不带注音，词频可选，由构建脚本补充；多音字词条优先放在 `ext`。 |

中文词条写入对应的 `cn_dicts/` 源文件，再运行构建脚本生成 `rime-lince.dict.yaml`。不要把生成文件当作词条源文件维护。

### 英文及中英混合词库

- `en_dicts/en.dict.yaml`：核心英文词库。
- `en_dicts/en_ext.dict.yaml`：扩展英文词库，收录网络用语、产品名称、特别缩写和标准名称等。
- `others/cn_en.txt`：中英混合词源文件。构建脚本据此生成 `en_dicts/*.txt`。
- `melt_eng.dict.yaml`：英文方案主词典，由词库源文件构建生成。

### OpenCC 映射

`others/emoji-map.txt` 是 Emoji 和特殊词映射的源文件；构建脚本据此生成 `opencc/` 下的映射文件。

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
- `others/script/`：词库构建、格式检查和 smoke 测试脚本。
- `others/recipes/`：用于安装不同配置组合的 Plum 配方。

## 构建与验证

修改词库源文件或生成源文件后，运行：

```bash
make -C others/script/ build
```

此命令会生成、去重、排序并校验词库和 OpenCC 映射。修改配置或 Lua 文件后，运行：

```bash
make -C others/script/ lint
```

更多验证要求见 [仓库协作指南](../../AGENTS.md#验证与构建)。

## 相关主题

- 初次安装或更新：参阅[安装指南](Installation.md)。
- 查询输入功能：参阅[功能输入与快捷键速查](Feature-Reference.md)。
- 查看项目变更和来源：参阅[更新日志](Changelog.md)及[致谢与许可](Credits.md)。
- 查看如何审查和适配上游改动：参阅[上游更新与适配](Upstream-Integration.md)。
