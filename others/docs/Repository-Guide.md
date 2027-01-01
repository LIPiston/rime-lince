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
- [致谢与许可](Credits.md)

## 词库与映射

### 中文词库

`cn_dicts/` 保存 Rime 实际加载的中文词库。字表、基础词库、扩展词库和杂项词库跟随 rime-ice 上游，其他词库使用各自来源的数据；本仓库不单独维护这些词条：

| 文件 | 用途 |
| --- | --- |
| `8105` | 常用汉字单字。 |
| `41448` | 大字表，主要收录生僻字；是否启用以主词典引用清单为准。 |
| `base` | 核心词库，收录两字词和常用词。 |
| `ext` | 扩展词库，包含需要注音的扩展词条。 |
| `cpd` | 来自 CustomPinyinDictionary 的大词库；更新时移除被 `base/ext` 覆盖的同词同音记录。 |
| `medical` | 从 2025 年国家医保药品目录提取的药品名称和中药饮片名称。 |
| `others` | 容错词、叠字等杂项。 |
| `moegirl` | mw2fcitx 发布的萌娘百科词库。 |
| `minecraft-cn` | 从中文 Minecraft Wiki 页面标题生成的词库。 |

`lince.dict.yaml` 是主词典引用清单，列出 Rime 加载的 `cn_dicts/` 词库，并包含少量字母、数字等条目。各词库的来源链接见[致谢与许可](Credits.md)，自动更新方式见 [Update-dicts 工作流](../../.github/workflows/Update-dicts.yml)；猞猁拼音的本地功能改动不应顺带改写这些数据。

医保词库中名称里的拉丁字母统一使用大写字母编码，例如「维生素B1」为 `wei sheng su B yi`，沿用主词典的大写字母造词。不要把这些字母写成独立的小写音节：如 `l`、`b` 会被 Rime 视为完整音节，压过同键的中文简拼，使「来、了」等候选消失。三套双拼与全拼一样排除无韵母的 `m/n` 音节，让单键输入继续补全中文；双拼仍未启用多音节首字母简拼。

### 词库自动更新

[Update-dicts](../../.github/workflows/Update-dicts.yml) 每周日运行，也可手动触发。工作流在一个任务中分别下载、转换萌娘百科、Minecraft 中文 Wiki 和 CPD 三份词库；搜狗网络热词按维护者决定排除，不再由工作流下载、转换或导入。各来源全部准备成功后才替换仓库文件，并为有变化的词库各生成一个提交，最后统一推送。生成文件头统一写入 `# 自动构建于 YYYY-MM-DD`，使用北京时间的构建日期，与 `version` 一致。没有词条、拼音、词频或顺序变化时，不因日期变化产生提交。

CPD 每次下载完整的 Fcitx 上游词库，使用 `libime_pinyindict` 解码、深蓝词库转换生成 Rime 词条，继续使用词频 `1`，保留其低频补充词库的定位。随后仅移除符合以下全部条件的记录：

- 是多音节词，且在 `base` 或 `ext` 中存在文字和完整拼音均相同的词条。
- 核心词库中该词条的有效词频不低于 CPD 的词频。

保留不同读音、独有词和词频更高的 CPD 记录。同权重词条的原有顺序保留。去重仅作用于下载的 CPD 数据；`base/ext` 仅供只读比对，`8105/41448/base/ext/others`、英文补充词库、中英混输和 OpenCC 映射等保留的 rime-ice 数据均不清理、不改写，独立维护的 SCOWL 英语主词库也不参与该流程。每次从完整来源重建，可补回核心词库后来删除的词条。处理代码为 [update_dicts.py](../scripts/update_dicts.py)，提交正文记录来源、保留条数和 CPD 去重条数。

提交标题分别为 `chore(dict(cn)): 更新萌娘百科词库`、`chore(dict(cn)): 更新 Minecraft 中文 Wiki 词库` 和 `chore(dict(cn)): 更新 CPD 词库并去重`；CPD 未移除记录时省略“并去重”。字表、`base/ext/others` 等雾凇数据不通过这个三来源更新工作流同步。

[Sync rime-ice](../../.github/workflows/sync-upstream.yml) 每周三运行，也可手动触发，使用普通 merge 保留 rime-ice 原始提交历史。精确规则覆盖的成品数据更新自动推送 `main`；方案、Lua、未知文件或冲突需要人工适配时整轮失败，在最后一步日志和摘要链接到[人工／AI 合并指南](Upstream-Integration.md#action-失败后配合-ai-合并)。腾讯词库暂未启用，`others/script/rime/错别字.txt` 属于已移除的构建素材，两者维持删除。该流程不改写 CPD；CPD 在下一次三来源更新时按新的 `base/ext` 从完整来源重新去重。

`8105.dict.yaml` 的开头另保留了本仓库补充的来源和许可边界说明；上游同步若触及该文件会因本地差异停下，由维护者人工核对并保留这些声明。

### 英文及中英混合词库

- `en_dicts/scowl.dict.yaml`：固定 SCOWL/ESDB size 35、美式 A、变体级别 1、去重音的完整导出，共 43,735 个词形，统一权重 100；由本仓库显式重建，不再跟随 rime-ice 成品覆盖。来源和复现见[英语主词库](English-Dictionary.md)。
- `en_dicts/en_ext.dict.yaml`：扩展英文词库，收录网络用语、产品名称、特别缩写和标准名称等。
- `en_dicts/software.dict.yaml`：软件、开发工具和实用程序名称。
- `en_dicts/cn_en.txt`、`cn_en_double_pinyin.txt`、`cn_en_flypy.txt`：全拼、自然码、小鹤直接使用的中英混合词库，跟随 rime-ice 上游同步。
- `en_dicts/cn_en_shoudao.txt`：首道混输表，由 `python3 -B others/scripts/build_shoudao_mixed.py` 从前述全拼／自然码成品表对齐派生；单字读音仅供确定音节边界，不重新注音，不增删或重排词条，不调整大小写或权重。`--check` 只核对产物；对齐失败时停止并人工核对上游成品。自动同步涉及源表或 `8105` 时同步重新派生，失败则取消整轮合并。
- `melt_eng.dict.yaml`：英文方案主词典引用清单，按 software、en_ext、scowl 顺序挂载，保留补充词库带权重记录的优先级。

### OpenCC 映射

`opencc/emoji.txt` 和 `opencc/others.txt` 是 Rime 使用的 Emoji 和特殊词映射，跟随 rime-ice 上游同步。其他简繁映射及其引用关系也在 `opencc/` 下。

## 输入方案与配置

- `*.schema.yaml`：输入方案，定义拼写规则、翻译器、过滤器和词库引用。
- 默认维护全拼、自然码双拼、小鹤双拼、首道双拼和九键方案。三种双拼各自维护完整的开关、引擎、翻译器和拼写等配置，不继承其他中文主方案；`radical_pinyin_double_pinyin.schema.yaml`、`radical_pinyin_flypy.schema.yaml` 和 `radical_pinyin_shoudao.schema.yaml` 以及 `melt_eng_shoudao.schema.yaml` 是自动加载的依赖，为对应双拼方案单独编译 prism，不列入主方案菜单。微软、智能 ABC、搜狗、紫光和拼音加加双拼以及各自的中英混输码表已移除，不再维护；上游同步也会保留这些码表的删除。
- `*.dict.yaml`：方案引用的主词典文件，通常在文件头列出词库源文件。格式遵循仓库既有写法，与标准 YAML 略有不同。
- `default.yaml`：全局默认设置，包括启用方案和通用行为。
- `weasel.yaml`：小狼毫配置。
- `squirrel.yaml`：鼠须管配置。
- `others/themes/squirrel.custom.yaml`：可选的鼠须管 macOS Liquid Glass 个人主题模板；安装说明见[鼠须管主题](Installation.md#鼠须管-macos-liquid-glass-主题)。
- `recipe.toml` 和 `recipe.yaml` 分别供 Plum 2 和旧版 Plum 完整安装。两份配方应包含相同的文件。Plum 2 将词库源文件放到 `source`，将 Lua、OpenCC、自定义短语和中英混输表放到 `assets`。
- `symbols_v.yaml`、`symbols_caps_v.yaml` 等 `symbols*` 文件：控制 `v`/`V` 模式下的符号输入。
- `custom_phrase.txt`：全拼自定义短语。

## 扩展与维护工具

- `lua/`：使用 `librime-lua` API 的扩展脚本。
- `others/scowl/source.lock.json`：英语主词库固定来源、参数、词形数和摘要；[build_scowl.py](../scripts/build_scowl.py)在显式源码目录离线重建，完整替换生成文件，普通部署不需该工具或 SCOWL 数据库。
- `others/prediction/gram-contract.schema.json`：自有长句 `.gram` 模型的 manifest 契约；格式、构建来源和评测要求见[长句模型资源契约](Prediction-Resources.md)。
- `others/scripts/rime_test_helpers.py` 与 `rime_probe.cc`：共享的隔离 Rime 部署 helper 和 C API 测试驱动，使用当前方案与词库，不操作日常用户目录。
- `radical_pinyin.*.yaml` 和 `lua/search.lua`：与 [部件拆字方案上游](https://github.com/mirtlecn/rime-radical-pinyin) 关联。改动前先核对上游实现，并检查猞猁拼音所需的兼容适配。
- [others/scripts/helper.sh](../scripts/helper.sh)、[helper.ps1](../scripts/helper.ps1)：安装、更新配置，下载语言模型和查看版本。
- `packaging/arch/PKGBUILD`：构建安装到 `/usr/share/rime-data` 的 Arch Linux 数据包；每周、手动 nightly 和正式版本标签发布均构建 `.pkg.tar.zst`，CI 按本次提交固定源码。nightly 包版本包含构建日期、运行编号和提交短 SHA；新附件全部上传成功后，清理 nightly 中本次未生成的旧附件。

## 本地验证

猞猁拼音以 rime-ice 的成品配置和数据为基础进行二次适配。同步上游时使用其成品配置、词库、中英混输和 OpenCC 映射，按需适配项目功能与设置；英语主词库是固定 SCOWL 的明确例外，上游触及时须人工处理，不得恢复旧主词库。

修改配置、词库、映射或 Lua 功能后，在本地 Rime 客户端重新部署并验证相关输入行为，再提交变更。更多验证要求见[仓库协作指南](../../AGENTS.md#本地验证)。

输入统计的数值、时间窗口、候选拆分、热力图、多设备同步去重和备份恢复回归测试可在仓库根目录运行 `TZ=America/New_York lua others/scripts/test_input_statistics.lua`。测试使用模拟时钟、内存存储和文件接口替身，夏令时用例按纽约时区验证；客户端部署、候选上屏，以及多个独立用户目录通过 `sync` 交换快照、往返同步和数据库丢失后的实际恢复行为仍需在 Rime 中验证。

词库更新脚本的去重、无变化跳过和分项提交验证可运行 `python3 -B others/scripts/test_update_dicts.py`。测试在临时目录生成小词库和 Git 仓库，不下载数据或修改当前词库。

上游同步脚本的历史保留、文件规则、失败取消和仅记录祖先关系的合并验证可运行 `python3 -B others/scripts/test_sync_upstream.py`。测试使用临时 Git 仓库，不访问或推送远端。

英语词库和单字母中文候选的真实 Rime 回归入口为 `others/scripts/test_english_rime.py`；先编译通用 `others/scripts/rime_probe.cc`，再按[英语词库验证说明](English-Dictionary.md#验证)在新的隔离用户目录部署运行。长句模型的加载、质量和设备验证要求见[长句模型验证要求](Prediction-Validation.md)。

首道音节、预编辑、英文派生、混输、拆字、辅码及功能入口可运行 `python3 -B others/scripts/test_shoudao_rime.py --work /path/to/new-test --native /path/to/native-tools --lua /path/to/librime-lua.so`；`--cache-user` 可复用隔离目录的编译词典。该入口只操作新建的测试用户目录，仅保留首道及其英文／拆字依赖，并使用不含其他中文主方案的隔离共享目录，验证首道可以独立部署。

## 相关主题

- 初次安装或更新：参阅[安装指南](Installation.md)。
- 查询输入功能：参阅[功能输入与快捷键速查](Feature-Reference.md)。
- 查看项目来源：参阅[致谢与许可](Credits.md)。
- 查看如何审查和适配上游改动：参阅[上游更新与适配](Upstream-Integration.md)。
