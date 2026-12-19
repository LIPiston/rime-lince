# 致谢与许可

本文记录项目使用的词表、词库、方案和扩展脚本的来源及其许可信息。

[文档中心](README.md) | [仓库文件说明](Repository-Guide.md) | [上游更新与适配](Upstream-Integration.md)

[LIPiston](https://github.com/LIPiston) 是 [rime-lince（猞猁拼音）](https://github.com/LIPiston/rime-lince) 的作者及维护者。项目基于 [Dvel](https://github.com/iDvel) 的 [rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) 配置和词库修改而来。

感谢 [rime-ice 的全部贡献者](https://github.com/iDvel/rime-ice/graphs/contributors)。同步使用普通 merge 保留上游原始提交、作者及提交说明，可在[本仓库提交历史](https://github.com/LIPiston/rime-lince/commits/main/)中查看。方案署名按本仓库修改者、原方案作者的顺序保留，LIPiston 排在最前；文件中的第三方署名和许可继续保留。

## 许可范围

猞猁拼音主体及对雾凇拼音的修改采用 [GNU GPL 第 3 版（GPL-3.0-only）](../../LICENSE)。第三方方案、词库、映射和脚本保留各自的版权和许可。合并打包不改变这些条款。分包用户可按实际包含的文件查阅下文。

CyIME 包内带 `lince_` 前缀的文件沿用对应源文件的许可。

下列许可与使用条件正文随包提供，知识共享（CC）条款见各内容的许可链接。

- [MIT](licenses/MIT.txt) 包含 THUOCL、pinyin-data 和 Shewer Lu 的版权声明。
- [Unicode License V3](licenses/Unicode-3.0.txt) 适用于所用的 Unicode 数据。
- [SCOWL/ESDB 原始版权与许可](licenses/SCOWL-Copyright.txt)适用于英语主词库，允许按声明条件复制、修改、分发和销售生成词表。
- [Apache License 2.0](licenses/Apache-2.0.txt)随包保留；rime-melt 将其适用范围限定于明确标注由 tumuyan 制作的文件，不能据此覆盖其全部方案和词库，具体见下文。
- [LGPL 第 3 版](licenses/LGPL-3.0.txt) 与 [GPL 第 3 版](../../LICENSE) 一并阅读，涉及简化字八股文、以词定字和数字金额大写的原作。
- [LufsX/rime 的 GPL 第 3 版全文](licenses/LufsX-rime-GPL-3.0.txt)及[来源与改写说明](licenses/LufsX-rime-NOTICE.txt)随配置提供，适用于下述联想历史适配的上游代码。
- [可选长句模型来源与许可说明](licenses/Language-Models-NOTICE.md)记录 helper 的三份模型；[octagram-data 原始 LGPL 第 3 版](licenses/Octagram-LGPL-3.0.txt)原样保留。Qwen 模型的上游 GPL 全文与前述 LufsX 许可相同；模型下载还会随文件保存许可附件。
- [香港天文台资料声明与非商业使用条件](licenses/HKO-Data.txt) 适用于农历数据库采用的天文台网站资料，包含知识产权公告、使用条件和指定免责声明。本仓库按非商业自用和免费分享条件使用；商业用途须按天文台商业条件事先取得书面授权。

## 字表和中文词库

当前中文词库引用见主词典 [lince.dict.yaml](../../lince.dict.yaml)。其中字表、基础词库、扩展词库和杂项词库来自 [rime-ice](https://github.com/iDvel/rime-ice)；下表列出各文件及其数据来源。

| 本仓库词库 | 来源与贡献者 | 许可或来源说明 |
| --- | --- | --- |
| [8105.dict.yaml](../../cn_dicts/8105.dict.yaml) | 教育部《通用规范汉字表》，使用[维基词典拼音索引的固定访问修订 9937956](https://zh.wiktionary.org/w/index.php?title=Appendix:%E6%B1%89%E8%AF%AD%E6%8B%BC%E9%9F%B3%E7%B4%A2%E5%BC%95/%E9%80%9A%E7%94%A8%E8%A7%84%E8%8C%83%E6%B1%89%E5%AD%97%E8%A1%A8&oldid=9937956)和[25 亿字语料汉字字频表](https://faculty.blcu.edu.cn/xinghb/zh_CN/article/167473/content/1437.htm)。 | 维基词典页面标示 CC BY-SA 4.0；保留贡献者、来源、贡献历史、许可和修改说明。该访问修订不代表历史提取修订。北语页面注明字频表“仅供研究者进行汉字及相关研究之用”；如实披露此用途边界，不宣称另有 CC/GPL 授权。统计数值及其选择、编排的权利分别判断。另见 Dvel 整理的[通用规范汉字表](https://github.com/iDvel/The-Table-of-General-Standard-Chinese-Characters)。 |
| [41448.dict.yaml](../../cn_dicts/41448.dict.yaml) | [Unihan](https://www.unicode.org/Public/) 提供汉字，汉典读音由 [mozillazg/pinyin-data](https://github.com/mozillazg/pinyin-data) 的 `zdic.txt` 提供。 | Unihan：[Unicode License](https://www.unicode.org/license.txt)；pinyin-data：[MIT](https://github.com/mozillazg/pinyin-data/blob/master/LICENSE)。文件名沿用历史名称，不代表当前字数。 |
| [base.dict.yaml](../../cn_dicts/base.dict.yaml) | [华宇野风词库](http://bbs.pinyin.thunisoft.com/forum.php?mod=viewthread&tid=30049)（野风）、[清华大学开源词库 THUOCL](https://github.com/thunlp/THUOCL)（THUNLP）、[现代汉语常用词表](https://gist.github.com/indiejoseph/eae09c673460aa0b56db)（国家语言文字工作委员会，indiejoseph 整理）、[腾讯词向量](https://ai.tencent.com/ailab/nlp/zh/download.html)（Tencent AI Lab，感谢 @Huandeep [整理](https://github.com/iDvel/rime-ice/issues/24)）。 | 野风：Public Domain；THUOCL：[MIT](https://github.com/thunlp/THUOCL/blob/master/LICENSE)；腾讯词向量：[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)。 |
| [ext.dict.yaml](../../cn_dicts/ext.dict.yaml) | [rime-ice](https://github.com/iDvel/rime-ice) 持续整理的扩展词条、腾讯词向量中的多音字词，以及 [rime/rime-essay-simp（简化字八股文）](https://github.com/rime/rime-essay-simp)。 | 简化字八股文：[LGPL-3.0](https://github.com/rime/rime-essay-simp/blob/master/LICENSE)。 |
| [cpd.dict.yaml](../../cn_dicts/cpd.dict.yaml) | [wuhgit/CustomPinyinDictionary（CPD）](https://github.com/wuhgit/CustomPinyinDictionary)，从完整 Fcitx 发布词库转换为 Rime 格式，移除被 `base/ext` 同词同音且词频不低的多音节记录覆盖的条目。 | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)。转换和去重由猞猁拼音词库更新工作流完成；再分发时须署名、保留许可链接、标明修改，分享改编作品须遵循相同方式共享条款。 |
| [others.dict.yaml](../../cn_dicts/others.dict.yaml) | [rime-ice](https://github.com/iDvel/rime-ice) 的杂项词条；叠字条目参考维基百科的[二叠字](https://zh.wikipedia.org/zh-cn/%E4%BA%8C%E5%8F%A0%E5%AD%97)、[三叠字](https://zh.wikipedia.org/wiki/%E4%B8%89%E5%8F%A0%E5%AD%97)和[四叠字](https://zh.wikipedia.org/wiki/%E5%9B%9B%E5%8F%A0%E5%AD%97)。 | 来源链接亦保留在词库注释中。 |
| [moegirl.dict.yaml](../../cn_dicts/moegirl.dict.yaml) | 来自[萌娘百科](https://zh.moegirl.org.cn/)及其贡献者的页面标题、模板链接名称等，由上游清理、注音后生成词条。收录 [mw2fcitx 发布的 Rime 词库](https://github.com/outloudvi/mw2fcitx/releases/latest/download/moegirl.dict.yaml)，另见[构建配置](https://github.com/outloudvi/mw2fcitx/blob/pkg-moegirl/utils/moegirl_dict.py)及[补充词条来源](https://github.com/outloudvi/mw2fcitx/wiki/fcitx5-pinyin-moegirl)。 | [萌娘百科著作权信息](https://zh.moegirl.org.cn/萌娘百科:著作权信息)注明，除另有说明外，站点文本采用 [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/)。[词库分支](https://github.com/outloudvi/mw2fcitx/tree/pkg-moegirl)将数据标为 CC BY-NC-SA，未指定版本，MIT 仅适用于构建代码。 |
| [minecraft-cn.dict.yaml](../../cn_dicts/minecraft-cn.dict.yaml) | [中文 Minecraft Wiki](https://zh.minecraft.wiki/)贡献者的页面标题。由 [oldherl](https://github.com/oldherl/fcitx5-pinyin-minecraft) 和 [LIPiston](https://github.com/LIPiston/fcitx5-pinyin-minecraft) 的项目生成拼音词库，本仓库将 Fcitx5 词库解码并转换为 Rime 格式。 | [词库项目 README 固定提交 375718a](https://github.com/LIPiston/fcitx5-pinyin-minecraft/blob/375718a24abbec971bf936e8fd10817cee4c95d6/README.md)依据 Wiki 声明将生成数据标为 [CC BY-NC-SA 3.0](https://creativecommons.org/licenses/by-nc-sa/3.0/)。附加条款采用[固定修订 1299](https://meta.weirdgloop.org/w/Licensing?oldid=1299)；来自 wiki.vg 且另行标识的页面可能适用 CC BY-SA 3.0，不能笼统合并。[钻石页面](https://zh.minecraft.wiki/w/钻石)和[贡献历史](https://zh.minecraft.wiki/w/钻石?action=history)仅为署名示例，不表示全词库已逐词恢复映射。[Unlicense](https://github.com/LIPiston/fcitx5-pinyin-minecraft/blob/master/LICENSE) 仅适用于构建代码。 |

`8105.dict.yaml` 的维基词典来源本轮记录访问修订 [9937956](https://zh.wiktionary.org/w/index.php?title=Appendix:%E6%B1%89%E8%AF%AD%E6%8B%BC%E9%9F%B3%E7%B4%A2%E5%BC%95/%E9%80%9A%E7%94%A8%E8%A7%84%E8%8C%83%E6%B1%89%E5%AD%97%E8%A1%A8&oldid=9937956)，页面标示 CC BY-SA 4.0。本次记录的 oldid 不冒称历史提取修订；早期抓取脚本和快照尚未恢复。北语页面注明 25 亿字字频表“仅供研究者进行汉字及相关研究之用”，本仓库如实披露此用途边界，不宣称其另有 CC/GPL 授权；统计数值及其选择、编排的权利分别判断。

萌娘词库主要是页面标题、模板链接名称和补充名称，不含正文或图片。除整份词库的来源说明外，代表页面链接示例为[稗田阿求](https://zh.moegirl.org.cn/稗田阿求)；示例只说明链接写法，不代表全词库已逐词匹配原页面。Minecraft 词库的代表页面链接示例为[钻石](https://zh.minecraft.wiki/w/钻石)及其[贡献历史](https://zh.minecraft.wiki/w/钻石?action=history)，同样不代表全词库已逐词恢复映射。Minecraft 项目 README 的固定提交为 [375718a](https://github.com/LIPiston/fcitx5-pinyin-minecraft/blob/375718a24abbec971bf936e8fd10817cee4c95d6/README.md)，附加条款采用[固定修订 1299](https://meta.weirdgloop.org/w/Licensing?oldid=1299)；从 wiki.vg 导入且另行标识的页面可能采用 CC BY-SA 3.0，不能笼统合并。

`base.dict.yaml`、`ext.dict.yaml` 继续沿用 rime-ice 的 GPL-3.0-only 项目许可依据，并保留可识别的第三方来源及各自条款。早期 gist 的实际取用修订、底层出版材料和逐词合并映射尚未完全恢复；持续使用本身不构成授权，根项目 GPL 也不能覆盖已知独立第三方条件。

上述两份 Wiki 词库中受 CC BY-NC-SA 保护的内容仅限非商业性使用，另获授权的除外。本仓库按维护者决定用于非商业自用和免费分享；再分发时请保留署名、来源和许可链接，注明清理、转换、注音及补充等修改。公开分享改编内容时须按相应版本的相同方式共享条款授权。

萌娘词库以名称类词条为主，本仓库按整份词库保留萌娘百科及其贡献者、词库项目和构建来源的署名与许可说明。另行转载萌娘百科正文时，还须按其著作权信息注明“萌娘百科”并提供原页面完整 URL。

## 英文、中英混输和映射

| 本仓库数据 | 来源与贡献者 | 许可或来源说明 |
| --- | --- | --- |
| [scowl.dict.yaml](../../en_dicts/scowl.dict.yaml) | [SCOWL / English Speller Database](https://github.com/en-wl/wordlist/tree/92f7c7b7943e0f51d29a267cb5f402d5ed78f28b)，Kevin Atkinson 及原文列出的贡献者；固定 size 35、美式 A、变体级别 1、去重音，共 43,735 个词形。 | [完整原始声明](licenses/SCOWL-Copyright.txt)逐字节保留；使用、复制、修改、分发及销售生成词表须保留版权和许可声明。来源、转换及适用范围见[英语主词库](English-Dictionary.md)。这不是 MIT 许可或词频排名。 |
| [en_ext.dict.yaml](../../en_dicts/en_ext.dict.yaml) 和 [cn_en*.txt](../../en_dicts/) | [rime-ice](https://github.com/iDvel/rime-ice) 整理的英文补充词汇及全拼、双拼中英混输词库。 | 保留上游来源及许可说明。 |
| [software.dict.yaml](../../en_dicts/software.dict.yaml) | 猞猁拼音补充的软件、开发工具和实用程序名称。 | 保留文件内说明；不属于 SCOWL 导出数据。 |
| [opencc/emoji.txt](../../opencc/emoji.txt) 和 [opencc/others.txt](../../opencc/others.txt) | [rime-ice](https://github.com/iDvel/rime-ice) 的 Emoji 和特殊词映射。Dvel 根据 [Unicode Emoji 数据](https://www.unicode.org/emoji/charts/index.html)整理[中文映射](https://github.com/iDvel/rime-ice/blob/main/others/emoji-map.txt)。 | Unicode 数据见 [Unicode License V3](licenses/Unicode-3.0.txt)。 |

历史版本的英语主词库由 rime-ice 整合 [Google/Norvig 常用词表](https://github.com/first20hours/google-10000-english)及约一千条 [rime-melt](https://github.com/tumuyan/rime-melt) 词汇。2026-12-19 起整份主词库改由固定 SCOWL 输出重建，没有拼回旧词条、权重或排序；原有贡献历史保留。旧 Google 词表的[来源许可说明](https://github.com/first20hours/google-10000-english/blob/master/LICENSE.md)和 melt 词库的 tanzi 署名不能由根项目许可替代。这次替换只解决英语主词库来源，未重新授权补充词库、混输表、方案、Lua 或其他资源，也不代表整个仓库或 APK 已完成发行许可审查。

## 词库构建工具

自动更新的数据来源及转换命令见 [Update-dicts 工作流](../../.github/workflows/Update-dicts.yml)：

- [深蓝词库转换（studyzy/imewlconverter）](https://github.com/studyzy/imewlconverter)：将 Minecraft 词库转换为 Rime 格式。
- [libime](https://github.com/fcitx/libime)：通过 `libime_pinyindict` 解码 Minecraft 的 Fcitx5 拼音词库。
- [mw2fcitx](https://github.com/outloudvi/mw2fcitx)：提供萌娘百科 Rime 词库的构建与发布，也被 Minecraft 词库原项目作为基础。

## 可选长句模型

helper 默认选择 **Qwen 蒸馏版**，同时提供华宇标准版和 compact 版。模型按需从上游下载，仓库、Plum 配方和配置安装包不内置这些 `.gram`；配置包携带本节和 [NOTICE](licenses/Language-Models-NOTICE.md)。单独运行模型下载时，helper 仍会在模型旁保存 `<模型文件名>.LICENSE.txt`，包含固定出处、SHA-256 和许可全文。

| 模型 | 作者与来源 | 许可依据与范围 |
| --- | --- | --- |
| `qwen-zh-hans.gram` | LufsX 及其贡献者，[固定提交 `01f2125…`](https://github.com/LufsX/rime/tree/01f2125a13f0d8feb22c2582d2e2582c133ba320)；[蒸馏及语料说明](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/tools/docs/gram-distillation.md)。 | 根 [LICENSE](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/LICENSE) 为 GNU GPL 第 3 版，未见单独模型许可；按此记录发布者的授权依据，不据此重新授权教师权重或训练语料。 |
| `zh-hans-t-essay-bgw.gram`、`zh-hans-t-essay-bgw-compact.gram` | lotem 及 rime-octagram-data 贡献者，[`20260712` 发布](https://github.com/lotem/rime-octagram-data/releases/tag/20260712)，对应提交 `8ceef1b42eb77e86501382a52e85c309c0f2f04c`。 | 根 [LICENSE](https://github.com/lotem/rime-octagram-data/blob/8ceef1b42eb77e86501382a52e85c309c0f2f04c/LICENSE) 为 GNU LGPL 第 3 版；[README](https://github.com/lotem/rime-octagram-data/blob/8ceef1b42eb77e86501382a52e85c309c0f2f04c/README.md)明确将配方文件指向该许可。须与 GPL 第 3 版一并阅读。 |

华宇是 helper 沿用的历史入口名称，当前两份文件实际为 Rime「八股文」简化字二元词模型；不把旧 `huayu-v7` 的名称、来源或授权自动套用到新文件。Qwen 为离线搭配表，教师及语料由上游说明列明，完整清单、许可缺项和再分发要求见 [NOTICE](licenses/Language-Models-NOTICE.md)。本次不改写模型，也不引入上游词库、预测数据库或整句 Lua 重排组件。

再分发时保留作者、固定来源、许可全文、免责声明和适用的对应源码；仅有仓库根 GPL、教师模型名或构建脚本链接，不能替代所有训练输入的授权。上游公开的工具和资源账本没有包含全部概率缓存、冻结语料及逐项使用条件，本项目不宣称三份模型都已在本地独立重建，也不为未知的底层内容补授许可。

## 皮肤与配色

小狼毫配色参考了 [LufsX/rime](https://github.com/LufsX/rime) 的 [Weasel 配置](https://github.com/LufsX/rime/blob/master/weasel.yaml) 和 [鼠须管配置](https://github.com/LufsX/rime/blob/master/squirrel.yaml)：

| 本仓库配色 | 来源与作者 |
| --- | --- |
| `win10_weasel`、`win11_weasel` | LufsX/rime 的 Weasel 配置；原配置标注作者为 `luminosa`。 |
| `win11_weasel_dark` | LufsX/rime 的 Weasel 配置；原配置标注作者为 Lufs X。 |
| `wechat`、`wechat_dark` | 参考 LufsX/rime 的微信输入法风格配色；本仓库配置项保留 `zsakvo` 的作者标注。 |
| `macos12_light`、`macos12_dark` | LufsX/rime 的 Weasel 配置；原配置标注作者为 Lufs X。 |

请随配置保留上述来源链接和各配色项中的作者信息。

## 方案和功能

- 可选静态联想的 Python 管线、薄 C++ 驱动、候选过滤器和 `others/prediction/fixture.tsv` 为本次原型原创，采用本项目 GPL-3.0-only；词对及人为权重仅为功能夹具，不含第三方预测库或用户文本。
- [`lua/lince_prediction.lua`](../../lua/lince_prediction.lua) 的原文恢复遍历和查询前后临时替换 `commit_history` 的适配，参考并改写自 LufsX 及其贡献者的 [`lua/predict_history.lua`](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/lua/predict_history.lua)。该固定版本根 [LICENSE](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/LICENSE) 为 GNU GPL 第 3 版，脚本未单独声明许可；[完整许可](licenses/LufsX-rime-GPL-3.0.txt)与[归属说明](licenses/LufsX-rime-NOTICE.txt)原样随包保留。LIPiston 于 2026-12-19 改写原生回调顺序与本次提交查询，增加四次上限、重置、隐私抑制、取消按键和 `Alt+1`～`Alt+4` 选择，改写后的源码按本项目 GPL-3.0-only 提供；再分发须保留来源、修改说明、许可及相应源码。
- 原生静态数据库使用 [rime/librime-predict `920bd41…`](https://github.com/rime/librime-predict/tree/920bd41ebf6f9bf6855d14fbe80212e54e749791) 的未修改 `PredictDb`，并与 [fxliang/librime-predict-leveldb `0c30981…`](https://github.com/fxliang/librime-predict-leveldb/tree/0c30981a7c178e62a94e02d611e866db66951bfe) 的 legacy 模式验证兼容；两者为 BSD-3-Clause。准备工具下载固定归档并保留各自 LICENSE，同时保留 librime 1.18.0 和 darts-clone 的原许可；本仓库不内置这些插件二进制。精确归档 hash 和构建步骤见[资源契约](Prediction-Resources.md)。
- 联想和长句资源布局参考 [LufsX/rime `01f2125…`](https://github.com/LufsX/rime/tree/01f2125a13f0d8feb22c2582d2e2582c133ba320) 的设计与规模。公共统计试验库采用其 `overrides.tsv` 手工日常子集，原表、固定链接、GPL 与构建源码一并保留；未引入其生成快照、构建工具代码、`predict.db` 或 `.gram`；根代码许可不能替代生成数据／教师模型的来源授权。联想原型未引入万象模型。
- `lua/input_statistics.lua` 的统计口径和换行保护参考 [万象拼音的输入统计脚本](https://github.com/amzxyz/rime-wanxiang/blob/fd18632ccd29d2356731aa7070169f08666f1c20/lua/wanxiang/input_statistics.lua)（amzxyz，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)）。猞猁拼音版本由 LIPiston 独立实现，代码采用本项目的 GPL 第 3 版。
- 九键原方案署名包括 [morse.hsiao](https://github.com/imfuxiao)。
- 14 键逐位派生规则和九键适配参考 Cyletix/CyIME 的 [pinyin_14jian](https://github.com/Cyletix/CyIME/blob/6ed9d3bda951e6226933b1d933a03bc106e5c6d3/app/src/main/assets/rime_chinese/pinyin_14jian.schema.yaml) 和 [t9_pinyin](https://github.com/Cyletix/CyIME/blob/6ed9d3bda951e6226933b1d933a03bc106e5c6d3/app/src/main/assets/rime_chinese/t9_pinyin.schema.yaml)（GPL 第 3 版）。九键使用 Xime 的 librime-t9 组件。
- [双拼键位映射](https://github.com/rime/rime-double-pinyin)（[GPL 第 3 版](https://github.com/rime/rime-double-pinyin/blob/master/LICENSE)），由雾凇拼音整合到各双拼方案。
- [melt_eng](https://github.com/tumuyan/rime-melt/tree/17fb3fa5e99a79daf8756b6daf78b65ecd1f3708)：保留原始英文方案参考及 Patrick、tumuyan 署名。上游[文件组成及授权](https://github.com/tumuyan/rime-melt/blob/17fb3fa5e99a79daf8756b6daf78b65ecd1f3708/README.md#文件组成及授权)说明该方案归属于 Patrick 的 Easy English，且 Apache-2.0 仅适用于明确由 tumuyan 制作的文件。可见的 [Easy English 初始 LGPLv3 许可](https://github.com/BlindingDark/rime-easy-en/blob/bc695f079f6e891ca49e6250cd7d71dbd961b9c1/LICENSE)、[首版方案 Patrick 署名](https://github.com/BlindingDark/rime-easy-en/blob/2eb2ef44e529bd811327c39fcb25765308bb0bd8/easy_en.schema.yaml)和 [README 对 Patricivs 的致谢](https://github.com/BlindingDark/rime-easy-en/blob/54a4a07289412efc54134092c0d945f895a71ed3/README.md)为共同 Easy English 骨架提供了具体依据；该分支的 LGPL 不能自动覆盖 rime-melt 的全部新增改动。旧英文词库另署名 tanzi，其合并内容已随旧主词库整体替换。仍须按具体文件核对，不把整个方案笼统标为 Apache 2.0。
- [部件拆字方案](https://github.com/mirtlecn/rime-radical-pinyin)（@mirtlecn | [GPL 3.0](https://github.com/mirtlecn/rime-radical-pinyin/blob/master/LICENSE)）：提供的拆字反查和候选筛选插件
- `lua/long_word_filter.lua` 的长词优先功能来自 tumuyan 在 [固定提交 8cfa2eb](https://github.com/tumuyan/rime-melt/commit/8cfa2eb0bd768d5d1dd65646be7b3a78b0b3d5f0) 引入的 `long_word_filter`，同期 README 给出作者和 Apache-2.0 依据；雾凇在[固定提交 a34c46a](https://github.com/iDvel/rime-ice/commit/a34c46ad34673d535dc1df4ef208ad4c7e3baf80) 拆分模块。保留 tumuyan 原作归属和 Apache-2.0 的具体范围；当前文件含后续雾凇及猞猁修改，不能将原作声明扩展为所有后改内容。
- `lua/unicode.lua` 源自 Shewer Lu 的 [Unicode 插件](https://github.com/shewer/librime-lua-script/blob/main/lua/component/unicode.lua)（[MIT](licenses/MIT.txt)）。雾凇拼音调整了触发前缀和编码上限检查。
- `lua/select_character.lua` 源自 BlindingDark 的[以词定字插件](https://github.com/BlindingDark/rime-lua-select-character)（[LGPL 第 3 版](https://github.com/BlindingDark/rime-lua-select-character/blob/master/LICENSE)）。雾凇拼音重写了取字逻辑，增加长句和光标位置处理，详见[修改记录](https://github.com/iDvel/rime-ice/commits/main/lua/select_character.lua)。
- `lua/number_translator.lua` 源自 98 五笔的[数字、人民币大写插件](https://github.com/yanhuacuo/98wubi/blob/master/lua/number.lua)（[LGPL 第 3 版](https://github.com/yanhuacuo/98wubi/blob/master/LICENSE.txt)）。
- `lua/lunar.lua` 和 `lua/lunar.db` 直接同步雾凇拼音的农历实现。按脚本中的来源说明，数据库资料来自香港特别行政区政府拥有知识产权、由香港天文台出版的网站中的[公历与农历日期对照表](https://www.hko.gov.hk/tc/gts/time/conversion1_text.htm)；上游注明修正了 2051 年星期偏移和农历年份偏移。脚本代码沿用项目许可，网站资料另见[天文台知识产权公告](https://www.hko.gov.hk/tc/readme/readme.htm)及随包提供的[非商业使用条件和免责声明](licenses/HKO-Data.txt)。网站资料的商用须按其[商业使用条件](https://www.hko.gov.hk/tc/appweb/commercial.htm)事先取得天文台书面授权。CyIME 包内的 `lua/lince_lunar.db` 为同一数据库的重命名副本。
- `lua/convert_ar_num_to_zh.lua` 直接沿用雾凇拼音的数字转换实现，沿用 rime-ice 的 GPL-3.0-only 项目许可声明，并保留早期来源及其许可信息。Dvel 在[农历脚本](https://github.com/iDvel/rime-ice/blob/659f132fbca90c1b937f17ab1ed6427a40b08148/lua/lunar.lua)中注明了 [CSDN 转载页](https://blog.csdn.net/lp12345678910/article/details/121396243)，Karlbaey [将转换逻辑拆为独立模块](https://github.com/iDvel/rime-ice/pull/1485)。转载页指向 [ArisKing 的原文](https://blog.csdn.net/arisking/article/details/99209292)，原文声明采用 [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)。[CC 官方兼容说明](https://creativecommons.org/share-your-work/licensing-considerations/compatible-licenses/)允许按其条件将 BY-SA 4.0 内容的改编贡献以 GPLv3 授权；原作者署名、出处和原始许可信息仍予保留。

部分引用的脚本作者、协议标注在本库源码中。

- 公共统计试验库另使用冻结的 Tatoeba 中文句子（[CC BY 2.0 FR](https://creativecommons.org/licenses/by/2.0/fr/)）；作者、句子链接与修改说明随 `attribution.tsv.bz2` 和 [Tatoeba NOTICE](licenses/Tatoeba-NOTICE.txt)提供。数据许可与工具代码许可分开保留。
