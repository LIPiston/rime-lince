# 联想与长句资源契约

本文规定静态预测数据的导入、可重现构建和评测方式，以及后续猞猁 octagram 资源应提供的证据。当前包含功能夹具和公共统计试验库，没有通过质量验收的正式模型。

[文档中心](README.md) | [联想原型使用](Prediction.md) | [实施方案](Prediction-Plan.md) | [验证记录](Prediction-Validation.md)

后续公共静态库与个人增量库的分工、配额、升级及学习规则见[个人学习方案](Prediction-Learning-Plan.md)。已部署部分是公共静态试验库与词尾／通用回退；个人学习仅保留隔离实验入口，未在日常配置启用。

## 静态预测数据

入口为 UTF-8 TSV，必须有四列表头：

```text
context<TAB>candidate<TAB>weight<TAB>source
你好<TAB>学习<TAB>100<TAB>source-id
```

`<TAB>` 在实际文件中为制表符。每个上下文和接续仅接受 1～16 个汉字，拒绝空白、英文、数字、控制字符和 `$` 起始推荐；统一简体由数据提供者负责，构建器不偷偷转换 OpenCC。权重为有限正数，上限 1,000,000。每个 `source` 须在来源 JSON 的 `sources` 中声明 `title`、`author`、`license`、`origin`、`purpose`，使用前另行核实授权与再分发条件；字段齐全不等于自动获得合法授权。

导入本地整理或离线评分数据时，先按此格式导出 TSV 并补齐来源，再运行 `prediction.py build`。工具不读取当前用户目录、不抓取用户历史、不调用在线服务。多个来源的同一 `(context, candidate)` 使用最大权重并保留来源集合，不把重复行累加当作更可信的频次；不同来源分数必须先校准到同一尺度。

构建步骤固定为：严格校验 → 按词对去重 → 上下文排序 → 权重降序／候选 Unicode 序打破平分 → 每上下文 Top-4 → 原生编译 → 所有输入键及候选逐项回读 → manifest。输出还包括 `predict.tsv`、`entries.json`、`coverage.json`。构建失败不留下成品目录；已有输出拒绝覆盖。

覆盖审计按给定词典文件逐行只读，记录各词典 hash，分别列出找到和缺失的目标词总数；不补词、不复制主词库、不把词频当作搭配概率。功能夹具的「学习中文」是刻意的负向诊断上下文，在当前全量词典核对中未命中整词，不影响其诊断用途。

数据库为原版 `Rime::Predict/1.0`，使用未修改的官方 `PredictDb::Build/Save/Lookup`，不自行猜测二进制布局。官方固定提交只有 `build_predict`，没有 `dump_predict`；本仓库的薄 C++ 工具以已知的全部输入键逐项回读，而非声称支持任意第三方库的完整导出。第三方资源应提供可审计的原始 TSV 和来源；当前不提供不受信二进制库的通用导入。

官方固定版的 translator 存在多返回一项的边界问题，fxliang fork 的静态 translator 未执行候选裁剪；两端裸配置 `max_candidates: 4` 均实测显示 5 项。因此构建时裁剪为 Top-4，运行时在 Emoji／简繁转换后再过滤最多四个中文接续；不能只依赖该配置参数。

manifest 固定记录输入／来源表／构建脚本／本地原生工具 hash、librime 运行版本、工具来源固定提交及源码归档 hash、编译器、参数、文件字节数及 hash。相同环境与输入会得到相同数据库和 manifest；不承诺跨编译器／平台的二进制 hash 恒定。原生工具和共享插件保留在显式临时目录，不安装到系统。准备脚本固定 librime 1.18.0 头文件，拒绝其他宿主版本，避免混用 ABI。

当前夹具含 11 行、7 个上下文，Top-4 后为 10 个候选；`predict.db` 为 **5,360 字节**。来源是本次原型原创词对和人为分数，按项目 GPL-3.0-only 维护，不含抓取文本、用户数据或第三方预测库。构建时可用 `--generic` 额外加入内部 `$` 键及「的／了／呢／吗」四项；该键只用于一次合法中文上屏后的带注释「通用」兜底，不在空闲／清空时展示，不单独提供模式开关。2～8 MiB 是未来试验库预算，并非要求把夹具填充到该体积。

## 公共统计试验库快照

`build_prediction_public.py` 从 `others/prediction/data/sources.lock.json` 校验两个冻结输入，使用 OpenCC 1.4.2 t2s、只读 base／ext 词典最长匹配（最多 8 字）、同句相邻 1～2 词上下文、至少两句出现及 Top-4；LufsX 手工审核日常项稳定前置，不导入生成模型。无需联网或用户输入历史。

当前 `dist/prediction-public-final/bundle` 包含 8,162 个普通上下文、12,789 个普通候选，另有 `$` 一个内部键及四个通用候选。文件为：

| 资源 | 字节 | SHA-256 |
| --- | ---: | --- |
| `predict.db` | 314,296 | `bbd3360a2ae8b77386061a8d6159187d35c0005966437b65ff9da97d5f81c119` |
| `lince_prediction.reverse.bin` | 71,244 | `5d41401c72c0b104a0cd0f735383cc870c64929ec7af3a6beecc567c99fbc7bc` |

两份静态索引合计 385,540 字节（约 376.5 KiB）；署名压缩表另为 3,499,592 字节，不进入按键查询。运行时键索引安装为 `lince-prediction-resources/keys.bin`，manifest 保留构建文件名，安装清单记录映射。2～8 MiB 只是预算，不以填满文件作为覆盖或质量目标。

冻结句子按规范化文本 hash 分为训练 71,218／开发 8,733／测试 8,741 句，再按上下文 hash 隔离；当前 4,670 个完全未见上下文的精确查表覆盖与 Top-4 均为 **0**。这种静态精确查表不泛化到未见键，此结果不能证明词尾／通用回退或常见键质量；也不能据此宣称正式准确率。仍缺按来源和时间隔离、保留常见上下文并覆盖词尾歧义的冻结人工盲测。通用展示率与语义命中必须分报。

## 数据与工具的许可

| 对象 | 当前处理 |
| --- | --- |
| 本仓库夹具、Python 管线、Lua 候选过滤器与薄 C++ 驱动 | 本次原创，沿项目 GPL-3.0-only |
| `lua/lince_prediction.lua` 的历史适配 | 参考并改写自 [LufsX 及贡献者的原脚本](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/lua/predict_history.lua)；上游根 [GPL 第 3 版](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/LICENSE)，本项目修改沿 GPL-3.0-only；随包保留[全文](licenses/LufsX-rime-GPL-3.0.txt)与[改写说明](licenses/LufsX-rime-NOTICE.txt) |
| 官方 predictor `920bd41…` | BSD-3-Clause；准备脚本下载未修改源码并保留 LICENSE |
| fxliang fork `0c30981…` | BSD-3-Clause；源码用于主机兼容验证，不把 LevelDB 个人学习当作静态模式 |
| librime 1.18.0、内附 darts-clone | 按其 BSD 许可；仅为测试构建下载固定归档，保留原许可文件 |
| LufsX 的手工 `overrides.tsv` | 已采用审核日常子集，固定原表、GPL、修改说明与对应构建源码；未采用 everyday／legacy 生成快照、上游工具代码、`predict.db` 或 `.gram` |
| Tatoeba 中文句子统计 | CC BY 2.0 FR；冻结快照、逐句作者／链接署名及修改说明随包保留 |

未来可复用许可与格式明确的公开数据，不要求所有内容重训。当前公开数据支持可复现的统计试验，但尚不具备正式预测质量证据。

## 下一词独立评测

评测文件使用单独的 JSONL：每行包含唯一 `id`、`context` 和非空 `acceptable` 数组。例子仅说明格式，不能当作盲测：

```json
{"id":"format-demo","context":"你好","acceptable":["学习","朋友"]}
```

```sh
python3 -B others/scripts/prediction.py evaluate \
  --bundle dist/prediction-fixture --cases /path/to/heldout.jsonl \
  --output /tmp/lince-prediction-evaluation.json
```

工具先校验 bundle hash，再记录 manifest／评测集 hash、Top-1/3/4 命中数、无结果数和有结果上下文数。`known_acceptable_pairs` 仅表示已构建索引包含的可接受词对数，不能证明评测独立。按来源、文档和重复片段隔离训练／调参与盲测，冻结后才比较裁剪参数；需要另附去重重叠报告。当前没有盲测结果或真实采纳率，不把链路测试的通过数当作准确率。

正式报告需包含口语、办事、姓名地名、技术词、长词尾、同尾字歧义等分类，以及多轮链条中何时失去语义／应停止。运行时此版只有查表无结果与轮数上限，质量阈值通过离线筛选实现，尚未建立由真实语料校准的停止置信度。真实采纳率另由经授权的实际试用统计。

## 后续 octagram `.gram`

产物命名 `lince-zh-hans-<版本>.gram`，格式 `Rime::Grammar/1.0`；与接续索引分开构建、分开启用。试验预算为 **20～40 MiB**，不以内存或准确率推断体积是否合格。当前没有生成 `.gram`、编造模型文件或下载大教师模型。

机器可读的 manifest 结构见 [gram-contract.schema.json](../prediction/gram-contract.schema.json)。它是交付契约，不是模型或已完成的评测。真实模型必须附：

1. 输入来源、作者、许可、输入 hash 和训练／调参／盲测切分办法。
2. 词典版本及逐文件 hash；简体规范化、分词与词边界；概率／分数含义和量化方法。
3. 编译器／环境、构建器仓库与固定提交、源码 hash、精确 argv、剪枝阈值／配额／随机种子（如有）以及最终 Rime grammar 参数。
4. 文件大小／hash，实际原生 octagram 加载及查询报告的 hash；仅匹配文件头不算格式正确性证明。
5. 相同冻结盲测上无模型与各档模型的报告 hash，整句完全命中、字符错误率、长尾退步、分组统计与重叠审计；下一词成绩另报。

构建入口约定为“合法分词语料或可溯源搭配评分 TSV → 已固定的 octagram 构建器 → `.gram` + manifest + 原生加载报告 + 独立评测”。在选定数据和构建器版本前，不把某个临时蒸馏脚本或教师缓存写成可重现的正式训练链。目前缺少合法语料快照／可再分发评分数据、冻结长句盲测和已选定的构建器；尚不具备产出正式 20～40 MiB 模型的条件。

手机性能需分别记录冷／热态、PSS、映射驻留、缺页和普通输入延时。联想库 ≤8 MiB、联想热态增量 PSS ≤8 MiB、上屏可见 p95 ≤80 ms、普通输入 p95 增量 ≤2 ms 均是待测目标；主机功能测试不提供这些设备结论。
