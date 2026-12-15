# 致谢与许可

本文记录项目使用的词表、词库、方案和扩展脚本的来源及其许可信息。

[文档中心](README.md) | [仓库文件说明](Repository-Guide.md) | [上游更新与适配](Upstream-Integration.md)

项目作者（按署名顺序）：

1. [Dvel](https://github.com/iDvel)：原始上游 [rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) 作者。
2. [LIPiston](https://github.com/LIPiston)：[rime-lince（猞猁拼音）](https://github.com/LIPiston/rime-lince) 作者及维护者。

各第三方方案、词库和脚本保留其原有作者、版权与许可信息；具体条款以来源项目和数据本身的声明为准。

## 字表和中文词库

当前中文词库引用见主词典 [rime-lince.dict.yaml](../../rime-lince.dict.yaml)。其中字表、基础词库、扩展词库和杂项词库来自 [rime-ice](https://github.com/iDvel/rime-ice)；下表列出各文件及其数据来源。

| 本仓库词库 | 来源与贡献者 | 许可或来源说明 |
| --- | --- | --- |
| [8105.dict.yaml](../../cn_dicts/8105.dict.yaml) | 教育部《通用规范汉字表》，使用[维基词典的拼音索引](https://zh.wiktionary.org/wiki/Appendix:%E6%B1%89%E8%AF%AD%E6%8B%BC%E9%9F%B3%E7%B4%A2%E5%BC%95/%E9%80%9A%E7%94%A8%E8%A7%84%E8%8C%83%E6%B1%89%E5%AD%97%E8%A1%A8)和[25 亿字语料汉字字频表](https://faculty.blcu.edu.cn/xinghb/zh_CN/article/167473/content/1437.htm)。 | 另见 Dvel 整理的[通用规范汉字表](https://github.com/iDvel/The-Table-of-General-Standard-Chinese-Characters)。 |
| [41448.dict.yaml](../../cn_dicts/41448.dict.yaml) | [Unihan](https://www.unicode.org/Public/) 提供汉字，汉典读音由 [mozillazg/pinyin-data](https://github.com/mozillazg/pinyin-data) 的 `zdic.txt` 提供。 | Unihan：[Unicode License](https://www.unicode.org/license.txt)；pinyin-data：[MIT](https://github.com/mozillazg/pinyin-data/blob/master/LICENSE)。文件名沿用历史名称，不代表当前字数。 |
| [base.dict.yaml](../../cn_dicts/base.dict.yaml) | [华宇野风词库](http://bbs.pinyin.thunisoft.com/forum.php?mod=viewthread&tid=30049)（野风）、[清华大学开源词库 THUOCL](https://github.com/thunlp/THUOCL)（THUNLP）、[现代汉语常用词表](https://gist.github.com/indiejoseph/eae09c673460aa0b56db)（国家语言文字工作委员会，indiejoseph 整理）、[腾讯词向量](https://ai.tencent.com/ailab/nlp/zh/download.html)（Tencent AI Lab，感谢 @Huandeep [整理](https://github.com/iDvel/rime-ice/issues/24)）。 | 野风：Public Domain；THUOCL：[MIT](https://github.com/thunlp/THUOCL/blob/master/LICENSE)；腾讯词向量：[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)。 |
| [ext.dict.yaml](../../cn_dicts/ext.dict.yaml) | [rime-ice](https://github.com/iDvel/rime-ice) 持续整理的扩展词条、腾讯词向量中的多音字词，以及 [rime/rime-essay-simp（简化字八股文）](https://github.com/rime/rime-essay-simp)。 | 简化字八股文：[LGPL-3.0](https://github.com/rime/rime-essay-simp/blob/master/LICENSE)。 |
| [cpd.dict.yaml](../../cn_dicts/cpd.dict.yaml) | [wuhgit/CustomPinyinDictionary（CPD）](https://github.com/wuhgit/CustomPinyinDictionary)。 | [CC BY-SA 4.0](https://github.com/wuhgit/CustomPinyinDictionary/blob/main/LICENSE)。 |
| [others.dict.yaml](../../cn_dicts/others.dict.yaml) | [rime-ice](https://github.com/iDvel/rime-ice) 的杂项词条；叠字条目参考维基百科的[二叠字](https://zh.wikipedia.org/zh-cn/%E4%BA%8C%E5%8F%A0%E5%AD%97)、[三叠字](https://zh.wikipedia.org/wiki/%E4%B8%89%E5%8F%A0%E5%AD%97)和[四叠字](https://zh.wikipedia.org/wiki/%E5%9B%9B%E5%8F%A0%E5%AD%97)。 | 来源链接亦保留在词库注释中。 |
| [hotwords.dict.yaml](../../cn_dicts/hotwords.dict.yaml) | [搜狗输入法「网络流行新词」](https://pinyin.sogou.com/dict/detail/index/4)。 | 从搜狗细胞词库转换，使用条件以来源网站声明为准。 |
| [moegirl.dict.yaml](../../cn_dicts/moegirl.dict.yaml) | [萌娘百科](https://zh.moegirl.org.cn/)的数据，由 [outloudvi/mw2fcitx](https://github.com/outloudvi/mw2fcitx) 构建；使用其[发布的 Rime 词库](https://github.com/outloudvi/mw2fcitx/releases/latest/download/moegirl.dict.yaml)。 | 参见[词库项目说明](https://github.com/outloudvi/mw2fcitx/wiki/fcitx5-pinyin-moegirl)；构建程序与词库数据的许可须分别查看。 |
| [minecraft-cn.dict.yaml](../../cn_dicts/minecraft-cn.dict.yaml) | [中文 Minecraft Wiki](https://zh.minecraft.wiki/)的页面标题；从 [LIPiston/fcitx5-pinyin-minecraft](https://github.com/LIPiston/fcitx5-pinyin-minecraft) 的 [nightly 词库](https://github.com/LIPiston/fcitx5-pinyin-minecraft/releases/tag/nightly)转换，保留原项目 [oldherl/fcitx5-pinyin-minecraft](https://github.com/oldherl/fcitx5-pinyin-minecraft) 的贡献。 | 词库项目注明生成数据采用 [CC BY-NC-SA 3.0](https://zh.minecraft.wiki/w/Minecraft_Wiki:著作权)；构建代码采用 [Unlicense](https://github.com/LIPiston/fcitx5-pinyin-minecraft/blob/master/LICENSE)。 |

## 英文、中英混输和映射

| 本仓库数据 | 来源与贡献者 | 许可或来源说明 |
| --- | --- | --- |
| [en.dict.yaml](../../en_dicts/en.dict.yaml) | [first20hours/google-10000-english](https://github.com/first20hours/google-10000-english) 的常见英文词表，以及 [tumuyan/rime-melt](https://github.com/tumuyan/rime-melt) 的部分英文词汇。 | 英文词表参见其[许可说明](https://github.com/first20hours/google-10000-english/blob/master/LICENSE.md)；rime-melt：[Apache 2.0](https://github.com/tumuyan/rime-melt/blob/master/LICENSE)。 |
| [en_ext.dict.yaml](../../en_dicts/en_ext.dict.yaml) 和 [cn_en*.txt](../../en_dicts/) | [rime-ice](https://github.com/iDvel/rime-ice) 整理的英文补充词汇及全拼、双拼中英混输词库。 | 保留上游来源及许可说明。 |
| [opencc/emoji.txt](../../opencc/emoji.txt) 和 [opencc/others.txt](../../opencc/others.txt) | [rime-ice](https://github.com/iDvel/rime-ice) 的 Emoji 和特殊词映射。 | 保留上游来源及许可说明。 |

## 词库构建工具

自动更新的数据来源及转换命令见 [Update-dicts 工作流](../../.github/workflows/Update-dicts.yml)：

- [深蓝词库转换（studyzy/imewlconverter）](https://github.com/studyzy/imewlconverter)：将搜狗细胞词库和 Minecraft 词库转换为 Rime 格式。
- [libime](https://github.com/fcitx/libime)：通过 `libime_pinyindict` 解码 Minecraft 的 Fcitx5 拼音词库。
- [mw2fcitx](https://github.com/outloudvi/mw2fcitx)：提供萌娘百科 Rime 词库的构建与发布，也被 Minecraft 词库原项目作为基础。

## 方案和功能

- [melt_eng](https://github.com/tumuyan/rime-melt)（@tumuyan | [Apache 2.0](https://github.com/tumuyan/rime-melt/blob/master/LICENSE)）：提供了小部分（约 1000 条）英文词汇以及原始英文方案参考
- [部件拆字方案](https://github.com/mirtlecn/rime-radical-pinyin)（@mirtlecn | [GPL 3.0](https://github.com/mirtlecn/rime-radical-pinyin/blob/master/LICENSE)）：提供的拆字反查和候选筛选插件
- [长词优先插件](https://github.com/tumuyan/rime-melt/blob/master/lua/melt.lua)（@tumuyan | [Apache 2.0](https://github.com/tumuyan/rime-melt/blob/master/LICENSE)）
- [Unicode 插件](https://github.com/shewer/librime-lua-script/blob/main/lua/component/unicode.lua)（@shewer | [MIT](https://github.com/shewer/librime-lua-script/blob/main/lua/component/unicode.lua)）
- [数字、人民币大写插件](https://github.com/yanhuacuo/98wubi/blob/master/lua/number.lua)（@98wubi | [LGPL-3.0](https://github.com/yanhuacuo/98wubi?tab=LGPL-3.0-1-ov-file)）

部分引用的脚本作者、协议标注在本库源码中。
