# 联想原型：真实 Rime 验证记录

日期：2026-12-19。资源侧功能原型通过 Linux 主机验证，未完成公共词库质量、Android 二进制或手机性能验收。

[文档中心](README.md) | [启用原型](Prediction.md) | [资源契约](Prediction-Resources.md) | [实施方案](Prediction-Plan.md)

合入 `main` 时已按主分支范围保留全拼和小鹤、微软、自然码三种双拼，复现脚本也只部署这四个方案。下文八方案及本机部署记录保留分支合入前的历史证据，不代表继续维护已移除的双拼方案。

## 合入主分支的四方案验证

在合并后的源码上重新构建功能样本及公共统计库，使用同一组固定原生工具，在新的隔离用户目录运行完整部署测试。一级菜单随四方案缩为五项，翻页检查同时确认单页边界不提交，二级设置及普通候选继续验证翻页。

| 模式 | 分组检查 | C API 驱动命令 | 结论 |
| --- | ---: | ---: | --- |
| 基础方案，无 predictor | 12 | 294 | 通过 |
| 官方 predictor + 可选适配 | 29 | 624 | 通过 |
| fxliang fork + 可选适配 | 29 | 624 | 通过 |
| 公共统计库，官方／fork 各自 | 7 | 23 | 均通过 |

报告与逐命令记录位于本地忽略目录 `dist/prediction-main-merged/`，新构建产物位于 `dist/prediction-main-fixture/` 和 `dist/prediction-main-public/`。公共库仍为 314,296 字节，键索引 71,244 字节。未出现 Rime ERROR 或个人预测库；包含现有输入统计的隐私边界观察，不代表 Android 真机或编辑器删除验收。

数据管线 7 项测试通过，CyIME 方案包构建和输入统计回归通过。合入前的 `dist/prediction*` 产物已移至主仓库 `dist/` 保留；源码工作区清理不删除这些历史证据。

## 环境与证据

工作区为 `feat/associated-words`，起点 `a87c9d11a45c76d3801becb3fa9f2deb7242e280`。三模式自动测试使用真实 librime C API，显式加载并注册 Lua 和指定 predictor；每种模式分别启动进程、在新临时用户目录部署完整原方案与原词库，没有使用 mock。后续按用户新增授权完成的当前系统部署另记于下节。

| 项目 | 实际版本或来源 |
| --- | --- |
| Linux 宿主 | x86_64，内核 `7.3.8-arch1-1` |
| librime | `1.18.0`，系统包 `1:1.18.0-1` |
| Lua 插件 | 系统 librime 包内 `/usr/lib/rime-plugins/librime-lua.so`，连接 Lua `5.5.1` |
| 编译器 | GCC `16.2.1`，C++17、`-O2` |
| 官方 predictor | [`920bd41ebf6f9bf6855d14fbe80212e54e749791`](https://github.com/rime/librime-predict/tree/920bd41ebf6f9bf6855d14fbe80212e54e749791) |
| Android SDK 对应 fork 源码 | [`0c30981a7c178e62a94e02d611e866db66951bfe`](https://github.com/fxliang/librime-predict-leveldb/tree/0c30981a7c178e62a94e02d611e866db66951bfe)，在 Linux 主机另行编译 |

本地最新报告及逐命令记录整理在 `dist/prediction-rime-menu-separator-verified/`，数据库与 manifest 在 `dist/prediction-fixture-final/`。二者都是本地忽略产物，不随源码提交；外部复现应运行下列命令。原始运行目录保留在 `/tmp/lince-associated-prototype/`，不是交付依赖。较早缺 Lua 注册或适配失败的探针日志不作为通过证据。

## 已通过的功能

| 模式 | 分组检查 | C API 驱动命令 | 结论 |
| --- | ---: | ---: | --- |
| 基础方案，只加载 Lua、不加载 predictor | 20 | 414 | 通过 |
| 官方 predictor + 可选适配 | 37 | 780 | 通过 |
| fxliang fork + `legacy_mode: true` + 可选适配 | 37 | 780 | 通过 |

每个分组含多次断言，不将这些数字当成准确率。八个方案分别验证拼写、正常提交及连续四次选择：

| 方案 | 「你好」测试编码 |
| --- | --- |
| 全拼 `lince` | `nihao` |
| 自然码 `double_pinyin` | `nihk` |
| 智能 ABC | `nihk` |
| 小鹤 | `nihc` |
| 拼音加加 | `nihd` |
| 微软 | `nihk` |
| 搜狗 | `nihk` |
| 紫光 | `nihq` |

两种插件模式均实际验证了：

- 上屏「你好」后四项接续；连续原生 `select_candidate` 提交「学习→中文→输入法→测试」，第四次停止，即使「测试」仍有下一项「结束」。
- 在部分联想链后正常重新上屏「你好」，再次完整选择四次；只用本次提交查询。样本另设「学习中文→错误」，连续选择学习、中文后出现输入法，排除拼接历史查询。
- 单次整句上屏「学习中文」则查询完整键并返回诊断候选「错误」，与分两次提交的结果不同，避免将查询范围误写成整段历史或永远只取最后一个词。
- 无结果、标点、外部清空、开关往返和切方案清除旧菜单；新输入正常组字，组字内退格／Esc 正常。
- 联想中 Backspace／Delete 返回未消费，Esc 返回消费；普通数字、空格、回车取消预测且不提交接续；先按反引号再按 `1`～`4` 沿原生选择路径提交，旧 Alt／Ctrl + 数字不再选择；前缀在非法键、清空和开关后重置。
- 简体与繁体的完整四次链，查询仍命中简体键；Emoji 打开后仍最多四个中文接续，显示选项切换清除旧菜单。
- `private_mode`、`_no_learning`、`ascii_mode` 清空并抑制联想，恢复时不重放旧历史。没有生成 `predict.userdb`。
- 英文、拼音空格上屏、原始编码回车、`v` 符号、计算器、`uhelp`、`uvv`、数字和 ASCII 模式，与基础模式的提交、按键处理和 preedit 对照一致。

当前真实部署未出现 Rime ERROR 或 Lua notifier 异常。OpenCC 对既有映射配置输出 schema 警告，未影响以上简繁／Emoji 断言；本轮未改写映射。

首轮另在不加载 predictor 的临时目录部署 14 键，`BUGAO` 可选「你好」并正常上屏。`pack_cyime.py` 成功生成 `dist/rime-lince-cyime.zip`，其方案依赖发现不包含可选联想入口。九键和 14 键没有接入联想；本次只在它们的方案内保留原有 `-`／`=` 翻页绑定。宿主缺少 `t9_processor`，本轮未声称完成九键运行或 CyIME 应用导入验收。

## 最新反引号、四轮与菜单翻页回归

移除 `prediction_related_only` 配置和运行时读取，仅保留默认关闭的总开关。官方／fork 的真实 switcher 均验证：F4 一级第 1 项当前方案、第 2 项折叠设置，进入设置后第 3 项联想，第 6 项 Emoji；无持续／关联模式项。显示文本和箭头注释分别来自真实 Rime `candidates`／`comments`。

最新 `dist/prediction-rime-menu-separator-verified/report.json` 的 base 20 组／414 命令、官方和 fork 各 37 组／780 命令全部通过。两个公共库模式另各 7 组／23 命令通过，覆盖完整键、审核词尾（今天下班→下班）、麒麟→通用、选择通用后查下一词、总关闭、清空和标点；未产生 Rime ERROR、Lua notifier 异常或 `predict.userdb`。

系统已安装插件的最新独立预检通过 37 组／757 命令，见 `dist/prediction-rime-menu-separator-system/`；使用与待安装文件一致的配置，在新隔离目录加载 `/usr/lib/rime-plugins/librime-predict.so`。没有用活动用户数据库运行独立 deployer。

新增真实翻页断言覆盖 F4 一级／二级的 `-`／`=` 和 Page Up／Page Down、首页与末页不提交、全半角可访问，以及四种候选排列下的普通候选翻页。普通方案保留先于标点的 key_binder 翻页；方案选单通过 selector 直接动作，避免合成按键在 switcher 中被吞。英文 `hello`／`codex` 回车明确断言为 ASCII，不能将全角输出误判为联想问题。

后续分隔项回归在三个模式下分别覆盖八方案：“──── 其他方案 ────”紧接“正常／单字”，后面才出现其他方案；原生 API、数字和回车选中分隔项后均无文字提交，重新打开时当前方案及功能摘要不变。它是单项 radio 占位，带原生勾号，选中会关闭选单，并非不可选择的前端分隔线。

公共库探针计时仅是宿主 C API 调用耗时，不是 UI 可见 p95 或手机性能。未知上下文的 4,670 条精确查表评测覆盖／Top-4 为 0，不能用通用兜底展示率冒充质量；见资源契约。

## 本机 Fcitx5 试用部署

用户随后明确要求安装到系统正在使用的猞猁配置，并在方案选单中提供默认关闭的开关。实际目录为 `~/.local/share/fcitx5/rime`，前端为 Fcitx5 + fcitx5-rime 5.1.17；系统 librime 1.18.0 已自带 Lua 和 predictor，无需替换或安装系统插件。

**历史首次部署（当时为五轮功能夹具）**：先将当前配置复制到 `/tmp/lince-associated-prototype/system-preflight-20261219`，排除个人数据库与模型文件，用系统自带 `/usr/lib/rime-plugins/librime-predict.so` 运行真实部署：全拼／七双拼、五次上限、重置、简繁、隐私选项及取消按键共 20 组分组断言通过，无 `predict.userdb`。这是系统插件的独立预检，与前述自编官方／fork 测试分开。

本机部署新增可选 YAML、两个 Lua、5,360 字节 `predict.db`，并在八个方案的个人补丁中合并引用；附带来源、夹具、manifest、审计与 GPL 许可。全拼已有的其他 translator 设置保留。按用户先前“不再使用万象模型”的要求停用原 `grammar` 引用，保留旧模型文件。没有覆盖主方案、词库或学习库。

备份位于 `~/.local/share/fcitx5/rime/.rime-lince-backups/prediction-20261219-105952/`，含原 `lince.custom.yaml`、变更清单和 `restore.py`。恢复脚本先核对安装后 hash，后续若有人修改文件会停止；恢复到部署前也会恢复当时的旧模型引用。重新部署经运行中的 Fcitx owner 的 `fcitx://config/addon/rime/deploy` 执行，未另开 deployer 抢占活动用户库。八份编译结果均包含联想开关和组件，且不再引用旧模型。

通过专用 D-Bus 输入客户端实际观察并完成的断言包括：默认关闭；F4 选项中可切换联想；中文提交后四项预测；点击连续五次后停止；普通提交重置；简繁完整链；开关清空；普通组字；Backspace／Delete 不消费、Esc 消费，数字／空格／回车不误选。活动前端的菜单层级和开关已核对；`Alt` 快捷键的四项、旧 `Ctrl` 键退出行为、连续五轮及普通按键在隔离真实 Rime C API 中通过。自然码、智能 ABC 和小鹤也在活动前端完成默认关闭、开关及五次链检查。

用户试用时指出开关位置不明显，并明确要求保留「当前方案／当前方案设置／其他方案」的一级结构。最终将可选开关插入中英文开关之后，重新部署；没有新增 `default.custom.yaml` 或展开一级菜单。隔离 Rime 中验证开／关往返，活动 Fcitx 中再次直接读取候选列表：一级第二项仍是折叠设置，选中后，二级第一页第 3 项为「联想关 → 联想开」。实际菜单证据为 `dist/prediction-live-deployment/visible-menu.json`，八份编译结果均确认开关顺序与 `reset: 0`。

活动前端设置为 `InputState=All`，专用客户端仍共享引擎会话；跨全部方案的自动遍历因外部焦点／并发输入而中断，未记为整轮通过，也未通过更改用户的共享策略强行完成。已停止模拟输入并恢复 `lince`、联想关闭；八方案的完整功能结论来自上述隔离预检。合成测试提交经过原有学习／统计链路，不把“不创建预测个人库”解释为其他学习库完全无写入。当前没有针对真实文本框注入测试文字，也未验收真实编辑器删除或手机行为。

**后续更新**：公共库已替换上述首次夹具。最新菜单修正与四轮部署在初始备份下新建独立 `updates/four-rounds-*` 清单，附逐文件旧值、现值和 SHA-256；保留旧备份，不直接运行初始过时的 restore.py。当前部署保留所有第三方署名、源表和对应构建源码。当前四轮功能结论来自隔离真实 Rime，活动前端只做最少菜单核验，不能把旧五轮记录视为当前全面验收。

**本次翻页及快捷键修正**：已通过当前 Fcitx owner 部署 31 个更新文件，独立备份为 `updates/grave-paging-20261219-054211Z/`。方案仅合并 key_binder 片段，保留系统原有的其他内容；73 项安装／保护文件的 hash 核验通过。八个编译方案均确认默认关闭、四次上限和翻页绑定。活动前端实读一级菜单、按 `=` 下一页与 `-` 返回；二级菜单同样往返，第二页显示「半角 → 全角」，Emoji 仍在第一页第 6 项。未切换其他开关，未提交测试文字，结束前按 Esc 退出。证据为 `dist/prediction-grave-paging-deployment/{deployment,live-menu,audit}.json`。反引号选词、英文回车和四轮功能由上述隔离真实 Rime 验证，活动前端没有再次注入文字。

**后续分隔项部署**：通过同一 owner 安装 19 个更新文件，独立备份 `updates/menu-separator-20261219-063303Z/`。八方案只增加单项占位，其余配置保留。活动菜单实读第二页为「半角 → 全角」「正常 → 单字」「──── 其他方案 ──── ✓」再接其他方案；实际点击分隔项后没有文字提交，重新打开的当前方案和设置摘要完全一致，最后 Esc 退出。证据为 `dist/prediction-menu-separator-deployment/{deployment,live-menu,audit}.json`。

首次部署清单与活动前端记录位于本地忽略目录 `dist/prediction-live-deployment/`。日志中的中断记录与已完成断言保留，不将中断运行标为全量通过。

## 为什么需要适配

另外部署不含猞猁 Lua 适配的原生诊断配置，使用同源但故意未裁剪的五候选功能样本，测得：

| 原生行为 | 官方固定版 | fxliang 固定 fork |
| --- | --- | --- |
| 设置 `max_candidates: 4` 后实际菜单项数 | 5 | 5 |
| 联想菜单中 Backspace | 消费按键 | 消费按键 |
| 普通数字 `1` | 提交「学习」 | 提交「学习」 |
| 打开 `private_mode` | 保留旧菜单 | 保留旧菜单 |
| 上限 5，先选两次再普通上屏 | 仅剩三次联想 | 仅剩三次联想 |

源码核对显示，官方 `predict_translator.cc` 在追加索引 `4` 后才判断停止，存在多一项的边界问题；fork 的静态 translator 没有裁剪。fork 的 `PredictEngineComponent::Create` 在 `legacy_mode: true` 分支加载 `LegacyPredictDb`，个人数据库更新在此模式直接返回。主机真实读取同一个官方格式数据库成功，且没有创建个人预测库，支持静态兼容结论；这仍不能代替 Android SDK 成品二进制测试。

当前原型使用构建时 Top-4、显示转换后的最终过滤，以及只包围原生查询的 Lua 历史适配。四次计数由 Lua 处理，因此关闭原生次数限制；退格、普通数字等先取消联想再交还基础路径。没有修改或替换上述第三方插件源码。

## 数据管线和产物

`test_prediction.py` 的 **7 项测试通过**：原生全输入键／候选及 float 权重回读、确定性与 Top-K、重复词对与平分排序、非法输入、失败不留成品、损坏 hash 在原生加载前拒绝、词典只读审计及评测排名／标签校验。

原创功能样本共 11 行、7 个上下文，Top-4 后共 10 个候选；当前 `predict.db` 为 **5,360 字节**，SHA-256：

```text
7c1839b0b5956c233e919fe0b221e8d105297862f01574b13823f449838b4a05
```

九份中文词典只读覆盖审计在 12 个目标中找到 11 个，缺少整词「学习中文」，它是刻意设置的诊断上下文。未复制或改写中文、英文、中英混输或 OpenCC 源数据。独立评测入口已用排名／空结果样例验证，但这些样例与构建夹具重合，不是盲测。公共统计试验库的大小、hash、署名和评测限制另见资源契约。没有正式预测质量、用户采纳率或长句模型结果。

## 复现命令

要求 Python 3.12+、已安装的 librime **1.18.0**、`pkg-config`、GCC C++17、Boost／LevelDB／Marisa 开发文件及 Lua 插件。不同发行版的包名不同；工具只准备临时源码与共享库，不安装系统组件。

从仓库根目录运行。`--work`（集成测试）和 bundle 输出目录必须是尚不存在的新目录；重跑请换路径。

```sh
python3 -B others/scripts/prepare_prediction_native.py --work /tmp/lince-prediction-tools
python3 -B others/scripts/prediction.py build \
  --input others/prediction/fixture.tsv \
  --sources others/prediction/sources.json \
  --native-tool /tmp/lince-prediction-tools/native_tool \
  --dictionary cn_dicts/8105.dict.yaml \
  --dictionary cn_dicts/41448.dict.yaml \
  --dictionary cn_dicts/base.dict.yaml \
  --dictionary cn_dicts/ext.dict.yaml \
  --dictionary cn_dicts/cpd.dict.yaml \
  --dictionary cn_dicts/others.dict.yaml \
  --dictionary cn_dicts/hotwords.dict.yaml \
  --dictionary cn_dicts/moegirl.dict.yaml \
  --dictionary cn_dicts/minecraft-cn.dict.yaml \
  --generic \
  --output dist/prediction-fixture
python3 -B others/scripts/prediction.py verify dist/prediction-fixture
python3 -B others/scripts/build_prediction_public.py \
  --native-tool /tmp/lince-prediction-tools/native_tool \
  --output dist/prediction-public
python3 -B others/scripts/test_prediction.py --native /tmp/lince-prediction-tools
python3 -B others/scripts/test_prediction_rime.py \
  --work /tmp/lince-prediction-rime-run \
  --native /tmp/lince-prediction-tools \
  --bundle dist/prediction-fixture \
  --public-bundle dist/prediction-public/bundle
python3 -B others/scripts/pack_cyime.py
```

集成脚本默认 shared 目录 `/usr/share/rime-data`、Lua 插件 `/usr/lib/rime-plugins/librime-lua.so`；其他安装位置使用 `--shared`／`--lua` 指定。可选 `--cache-user` 只复制先前的词典编译缓存，部署仍在新目录进行，功能代码仍取当前工作区；本次完整测试复用了字典缓存。输出包含 `report.json`、各模式 `transcript.json`、stderr 及 Rime 日志。

## 剩余阻塞与 Android 最小需求

1. **正式数据与模型**：已有许可和 hash 冻结的公共统计试验语料；仍缺有代表性、隔离的冻结盲测及正式质量证据。`.gram` 还缺选定构建器版本。20～40 MiB `.gram` 与 2～8 MiB 预测库是试验预算；没有生成假模型填补缺口。
2. **现有统计边界**：在 `private_mode` 和 `_no_learning` 下分别提交一次「你好」，两种插件模式的联想都被抑制，但已有统计均增加 2 字。这不是全局无痕；主词库学习与宿主日志也需各自处理。
3. **Android 接入**：在 SDK 成品上确认 Lua `Component.Processor`／notifier 接口、legacy 库加载与原生候选选择。现有 owner 需在编辑器切换、光标变化、键盘隐藏、敏感输入及 Direct Boot 时清除状态，并使隐私选项与宿主策略一致。Rime 在 native commit 后已生成下一轮；宿主若拒绝提交，必须清空并作废对应候选，不能继续展示或选择。
4. **输入法前端**：C API 中退格返回未消费已验证，实际编辑器应收到一次删除；候选点击和反引号再按数字的驱动测试不等于 Android 候选栏手势／UI 验收。本轮没有修改 Android 源码、SDK 锁或资源 Gitlink。
5. **真机性能**：一加 7／骁龙 855 与一加 Turbo 6 均未测试。静态索引 ≤8 MiB、热态联想增量 PSS ≤8 MiB、上屏可见 p95 ≤80 ms、普通输入 p95 增量 ≤2 ms 都是待测目标。主机测试不测可见帧，不用文件大小推算 RAM。

目前证据不要求先修改 predictor SDK 源码即可继续资源侧试验。下一步最小外部工作是提供正式数据／盲测输入，并由 Android 现有 owner 接入生成副本做二进制与设备验证。
