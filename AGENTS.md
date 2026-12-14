# 仓库协作指南

本仓库维护猞猁拼音 Rime 配置，包含输入方案、词库、OpenCC 映射和 Lua 扩展。文件布局及内容归档规则见[仓库文件说明](others/docs/Repository-Guide.md)；全部项目文档见[文档中心](others/docs/README.md)。

## 项目与上游

- 猞猁拼音从原有上游 [iDvel/rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) 分支发展而来，并在 [LIPiston/rime-lince](https://github.com/LIPiston/rime-lince) 独立维护。
- `origin` 指向猞猁拼音仓库；`rime-ice` 用于跟踪原始雾凇拼音上游。纳入上游更新的审查流程和适配要求见[上游更新与适配](others/docs/Upstream-Integration.md)。
- `radical_pinyin.*.yaml` 和 `lua/search.lua` 与 [mirtlecn/rime-radical-pinyin](https://github.com/mirtlecn/rime-radical-pinyin) 相关。调整前核对上游实现，并确认对猞猁拼音的兼容性。

## 内容维护

- 词库、中英混输数据和 OpenCC 映射跟随 rime-ice 上游；按[仓库文件说明](others/docs/Repository-Guide.md)检查文件用途，本仓库不单独生成或维护这些数据。
- 词频默认使用 `100`；编码相同的词条根据日常使用习惯调整权重。
- 修改大型 `*.dict.yaml` 文件时，先读取文件头并搜索目标条目，再进行局部修改，避免整文件重写。
- 如需适配上游词库变更，先用 `rg "目标词" <词典目录>/` 检查相关条目，再按上游版本同步并核对格式。

## 本地验证

```bash
make -C others/script/ lint
```

- `lint` 校验 YAML 和 Lua，依赖 `yamllint` 与 `luacheck`。配置或 Lua 文件变更后运行此命令。
- 修改输入方案、词库、映射或 Lua 功能后，在本地 Rime 客户端重新部署并验证相关输入行为，再提交变更。
- 仓库不再维护 Go 词库生成器和自动测试工作流。同步上游数据时使用成品词库和映射文件。

## 提交规范

提交标题遵循 Conventional Commits，正文使用中文。常见类型包括 `feat`、`fix`、`refactor`、`ci`、`build`、`docs` 和 `chore`。

| Scope | 用途 |
| --- | --- |
| `dict(cn)` | 中文词库。 |
| `dict(en)` | 英文词库。 |
| `dict(radical)` | 拆字相关词库。 |
| `dict(opencc)` | `opencc/` 源文件或生成结果。 |
| `config(schema)` | 输入方案配置。 |
| `config(weasel)` | `weasel.yaml` 配置。 |
| `lua` | `lua/*.lua` 扩展。 |

破坏性更新在类型或作用域后添加 `!`，例如 `refactor(lua)!: 修改农历输出`，并同步更新[更新日志](others/docs/Changelog.md)。提交前检查工作区，只保留与当前任务相关的变更。

## 文档导航

- [文档中心](others/docs/README.md)：使用、功能和维护文档的统一入口。
- [仓库文件说明](others/docs/Repository-Guide.md)：文件布局和内容归档规则。
- [上游更新与适配](others/docs/Upstream-Integration.md)：原始上游和项目适配清单。
- [功能输入与快捷键速查](others/docs/Feature-Reference.md)：输入触发词和方案差异。
- [安装指南](others/docs/Installation.md)：平台要求及安装、更新方式。
