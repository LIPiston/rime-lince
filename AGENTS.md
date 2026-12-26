# 仓库协作指南

本仓库维护猞猁拼音 Rime 配置，包含输入方案、词库、OpenCC 映射和 Lua 扩展。文件布局及内容归档规则见[仓库文件说明](others/docs/Repository-Guide.md)；全部项目文档见[文档中心](others/docs/README.md)。

## 项目与上游

- 猞猁拼音基于原有上游 [iDvel/rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) 的成品配置和数据进行修改，并在 [LIPiston/rime-lince](https://github.com/LIPiston/rime-lince) 独立维护。
- `origin` 指向猞猁拼音仓库；`rime-ice` 用于跟踪原始雾凇拼音上游。纳入上游更新的审查流程和适配要求见[上游更新与适配](others/docs/Upstream-Integration.md)。
- `radical_pinyin.*.yaml` 和 `lua/search.lua` 与 [mirtlecn/rime-radical-pinyin](https://github.com/mirtlecn/rime-radical-pinyin) 相关。调整前核对上游实现，并确认对猞猁拼音的兼容性。

## 内容维护

- 双拼方案维护小鹤、自然码、首道，三者各自维护完整方案配置，不继承其他中文主方案；微软及其他双拼方案和各自的中英混输码表均已移除，不再维护。首道通过独立英文和部件拆字 prism 自动适配。增删方案时同步更新默认列表、英文派生和部件拆字配置、Plum 配方、安装和功能文档及上游同步规则。
- 已移除的客户端专用方案、打包脚本和前端扩展不再恢复或主动适配。
- 长句模型优先使用 Qwen 蒸馏版（`qwen-zh-hans.gram`），helper 同时保留华宇标准版（`zh-hans-t-essay-bgw.gram`）和 compact 版（`zh-hans-t-essay-bgw-compact.gram`）；更新时同步核对固定来源、SHA-256 与许可说明，不再主动适配万象拼音模型。
- 除下列明确例外外，词库、中英混输数据和 OpenCC 映射跟随 rime-ice 上游；按[仓库文件说明](others/docs/Repository-Guide.md)检查文件用途，不单独生成或维护这些数据。
- 首道混输表 `en_dicts/cn_en_shoudao.txt` 由 `others/scripts/build_shoudao_mixed.py` 从现有全拼和自然码成品表派生，仅转换编码，保留词条、大小写、顺序和权重；不独立增删词条。同步源表时同步重建并检查。
- 搜狗「网络流行新词」词库已按维护者决定排除，不下载、生成、导入或通过上游同步恢复。
- 英语主词库 `en_dicts/scowl.dict.yaml` 整体来自固定 SCOWL/ESDB size 35、美式拼写 A、变体级别 1、去重音的输出，由 `others/scripts/build_scowl.py` 重建；固定来源和复现要求见[英语主词库](others/docs/English-Dictionary.md)。不得混回旧 Google/Norvig 或 rime-melt 主词库、权重与排序；补充词库和混输表仍按各自来源维护。同步 rime-ice 触及英语主词库时必须人工适配。
- `Update-dicts` 工作流按各自来源更新 CPD、萌娘百科和 Minecraft 词库；搜狗网络热词按维护者决定排除，不再下载、生成或导入。CPD 的去重是明确的构建适配，规则见[仓库文件说明](others/docs/Repository-Guide.md#词库自动更新)。每次使用完整上游数据重建，去重仅作用于 CPD，不清理本仓库保留的 rime-ice 原有词库。
- 词频默认使用 `100`；编码相同的词条根据日常使用习惯调整权重。
- 修改大型 `*.dict.yaml` 文件时，先读取文件头并搜索目标条目，再进行局部修改，避免整文件重写；固定 SCOWL 主词库的明确重建任务例外，须完整生成并核对来源摘要。
- 如需适配上游词库变更，先用 `rg "目标词" <词典目录>/` 检查相关条目，再按上游版本同步并核对格式。

## 本地验证

- 修改输入方案、词库、映射或 Lua 功能后，在本地 Rime 客户端重新部署并验证相关输入行为，再提交变更。
- 同步上游时使用成品配置、词库和映射文件，按需适配猞猁拼音的功能与设置。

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

变更记录统一写入 commit，不再创建或维护 `Changelog.md`。破坏性更新在类型或作用域后添加 `!`，例如 `refactor(lua)!: 修改农历输出`，并在提交正文中说明兼容性影响和迁移方式。提交前检查工作区，只保留与当前任务相关的变更。

## 文档导航

- [文档中心](others/docs/README.md)：使用、功能和维护文档的统一入口。
- [仓库文件说明](others/docs/Repository-Guide.md)：文件布局和内容归档规则。
- [上游更新与适配](others/docs/Upstream-Integration.md)：原始上游和项目适配清单。
- [功能输入与快捷键速查](others/docs/Feature-Reference.md)：输入触发词和方案差异。
- [安装指南](others/docs/Installation.md)：平台要求及安装、更新方式。
