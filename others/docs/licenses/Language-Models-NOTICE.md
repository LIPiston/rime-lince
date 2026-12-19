# 猞猁拼音 helper 可选长句模型

本文登记模型来源、校验值、许可依据与再分发边界。

[致谢与许可](../Credits.md)

- 登记日期：2026-12-20
- 维护者：LIPiston
- 提供方式：helper 默认选择 Qwen 蒸馏版，并保留华宇标准版与 compact 版。模型从固定上游按需下载；本仓库、Plum 配方和配置安装包不内置 `.gram` 文件，本项目不修改或重新训练这些模型。
- 下载校验：helper 下载模型和许可全文后校验 SHA-256，并在模型旁生成 `<模型文件名>.LICENSE.txt`，附上来源、校验值和许可全文。切换模型不会删除其他版本；替换同名文件或方案补丁前会先备份。
- 名称说明：“华宇”是沿用的历史菜单名称；当前对应文件来自 Rime octagram-data 的“八股文”简化字二元词模型。旧的 `zh-hans-t-huayu-v7-bgw.gram` 地址已失效，本项目没有重新发布该旧文件，也不以旧文件名推定当前模型的来源或许可。

本项目的 GPL-3.0-only 不替代模型和底层内容各自适用的条款。

## Qwen 蒸馏版（默认）

| 项目 | 记录 |
| --- | --- |
| 文件 | `qwen-zh-hans.gram` |
| 大小 | 21,443,628 字节（20.45 MiB） |
| SHA-256 | `a8f3b5ca80dd1754b103bb760b24472a022bf45bc6d2f5f3f9bd60c1726ab173` |
| 作者／发布者 | LufsX 及其贡献者 |
| 固定提交 | [`01f2125a13f0d8feb22c2582d2e2582c133ba320`](https://github.com/LufsX/rime/tree/01f2125a13f0d8feb22c2582d2e2582c133ba320) |
| 模型文件 | [qwen-zh-hans.gram](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/qwen-zh-hans.gram) |
| 固定下载地址 | [raw 文件](https://raw.githubusercontent.com/LufsX/rime/01f2125a13f0d8feb22c2582d2e2582c133ba320/qwen-zh-hans.gram) |
| 许可依据 | [上游根 LICENSE](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/LICENSE) |

该提交的仓库根 `LICENSE` 是 GNU General Public License 第 3 版全文，没有单独的 `.gram` 模型许可声明。全文原样保留于 [LufsX-rime-GPL-3.0.txt](LufsX-rime-GPL-3.0.txt)；helper 下载同一固定提交中的全文，其 SHA-256 为：

```text
3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986
```

这是上游仓库提供的许可依据，并非 Qwen 官方对该 `.gram` 的独立授权。本项目不把该文件按教师权重的许可重新标注为 Apache、MIT 或公共领域。

构建、蒸馏和训练输入的公开说明见：

- [gram 工具说明](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/tools/gram/README.md)
- [模型蒸馏说明](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/tools/docs/gram-distillation.md)
- [外部资源账本](https://github.com/LufsX/rime/blob/01f2125a13f0d8feb22c2582d2e2582c133ba320/tools/docs/assets-and-resources.md)

按上述固定说明，开放搭配来自 Qwen3.5-35B-A3B-Base 的 PMI 蒸馏，Qwen3.8-27B 与 Qwen4-35B-A3B 用于闭集复核；另结合多来源语料的词边界统计、频率标定和审计。公开列出的数据集包括：

- `silver/lccc`
- CLUE TNEWS、AFQMC
- `Tongjilibo/THUCNews`
- `liwu/MNBVC` 的知乎、IT／AI 博客及北大树洞分片
- `dirtycomputer/weibo_senti_100k`
- ChnSentiCorp
- `dirtycomputer/douban_movie_review`
- `FreedomIntelligence/Huatuo26M-Lite`
- `qhchina/100_top_chinese_novels`

取材范围、记录数和处理方式以固定上游说明为准。教师模型、数据集、其中的网站或文学作品各自保留其权利和使用条件；上游仓库的 GPL 声明不能消除已知第三方条件。公开说明尚未给出全部教师版本的权重快照与许可清单、各语料的冻结摘要和逐项再分发条件；资源账本还列有未随仓库提供的概率与语料缓存。因此，本项目不宣称仅凭构建脚本即可完全复现该模型，也不承诺所有底层训练输入均可商用或另行再分发。

本项目只提供未经修改的 `.gram` 下载和猞猁补丁，不下载或分发教师权重，不复制上述原始语料、上游词库、`predict.db`、`sentence_rank.bin` 或其 Lua 重排器。静态联想原型的 Tatoeba 与手工词对来源另行登记，不能替代本模型的来源说明。

## 华宇标准版与 compact 版

以下是 Rime octagram-data 当前发布的“八股文”简化字二元词模型。

| 项目 | 标准版 | compact 版 |
| --- | --- | --- |
| 文件 | `zh-hans-t-essay-bgw.gram` | `zh-hans-t-essay-bgw-compact.gram` |
| 大小 | 206,396,460 字节（196.84 MiB） | 40,925,228 字节（39.03 MiB） |
| SHA-256 | `b91e4be2d9fee62bfda0aa0d87df94ef95c8d7ffd7302365b90a3e888dc60773` | `d3cb2438c1fdcd6a855dd6ca8f5c1060a29273c6b64c2c2c69af67cd71b6aa7e` |
| 固定下载地址 | [标准版](https://github.com/lotem/rime-octagram-data/releases/download/20260712/zh-hans-t-essay-bgw.gram) | [compact 版](https://github.com/lotem/rime-octagram-data/releases/download/20260712/zh-hans-t-essay-bgw-compact.gram) |
| 上游权重阈值 | 100 | 1000 |

compact 版是上游提供的独立文件，本项目没有自行裁剪或重命名。

- 发布者：lotem 及 rime-octagram-data 贡献者
- 发布版本：[20260712](https://github.com/lotem/rime-octagram-data/releases/tag/20260712)
- 对应提交：[`8ceef1b42eb77e86501382a52e85c309c0f2f04c`](https://github.com/lotem/rime-octagram-data/tree/8ceef1b42eb77e86501382a52e85c309c0f2f04c)
- 许可与免责声明：[LICENSE](https://github.com/lotem/rime-octagram-data/blob/8ceef1b42eb77e86501382a52e85c309c0f2f04c/LICENSE) 和 [README](https://github.com/lotem/rime-octagram-data/blob/8ceef1b42eb77e86501382a52e85c309c0f2f04c/README.md)

该版本的 `LICENSE` 为 GNU Lesser General Public License 第 3 版，原文保存于 [Octagram-LGPL-3.0.txt](Octagram-LGPL-3.0.txt)，SHA-256 为：

```text
da7eabb7bafdf7d3ae5e9f223aa5bdc1eece45ac569dc21b3b037520b4464768
```

LGPL 是 GPL 第 3 版的补充条款，须与 GPL 全文一起阅读。仓库根 [LICENSE](../../../LICENSE) 和 [LufsX-rime-GPL-3.0.txt](LufsX-rime-GPL-3.0.txt) 均提供相同的 GPL 全文。helper 下载华宇模型时另从 [GNU 官方地址](https://www.gnu.org/licenses/gpl-3.0.txt)取得并校验 GPL 全文，再与 LGPL 原文一并写入模型附件。

上游 README 的免责声明原文：

> 配方中的文件乃以開放的互聯網語料精煉而成，只供參考之用。全程自動處理，絕無人工干預。內容如有不妥，製作者不承擔任何責任。

上游没有在该版本逐项列出互联网原始语料的快照和授权。本项目记录配方声明，不对未列出的底层语料补授许可。

## 使用、修改与再分发

再分发时保留作者与贡献者、固定来源、版权和许可声明及免责声明。修改时标明修改者和修改内容，并遵守适用 GPL／LGPL 条款，包括对应源码、安装信息及其他义务；仅附模型二进制或泛指构建仓库不当然满足全部要求。重新托管、改编或用于其他产品时，应核实模型、教师和实际取用语料的具体条件；本文不构成对未知第三方内容的新授权。

模型不提供准确率、适销性或特定用途适用性保证。完整免责和其他权利义务以相应许可原文为准。镜像只改变下载路径，不改变文件和许可。
