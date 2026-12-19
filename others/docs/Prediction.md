# 可选静态联想原型

本文介绍猞猁联想词的启用、构建和验证。当前提供原创功能样本和来源冻结的公共统计试验库，尚无经过独立质量验收的正式预测库或猞猁长句模型；不默认开启，不依赖万象模型。

[文档中心](README.md) | [实施方案](Prediction-Plan.md) | [资源与评测契约](Prediction-Resources.md) | [宿主验证记录](Prediction-Validation.md)

## 范围与要求

使用 Rime 原生 `predict.db`，中文词上屏后最多显示 4 个中文接续，点选后继续联想，最多连续选择 4 次。整句拼音解码与下一词预测是两种能力；本原型不需要 `.gram`。

支持全拼 `lince`，以及 `double_pinyin`、`double_pinyin_abc`、`double_pinyin_flypy`、`double_pinyin_jiajia`、`double_pinyin_mspy`、`double_pinyin_sogou`、`double_pinyin_ziguang` 七种双拼。九键、14 键和 CyIME 专用包暂不接入该可选补丁。

客户端需要 `librime-lua` 的 `Component.Processor` 接口，以及官方 `librime-predict`，或支持静态 legacy 库的 fxliang fork。主机验证使用 librime 1.18.0；其他版本需实际部署确认。Android 固定 fork 的源码在 Linux 主机编译验证通过，尚未进行 Android SDK 二进制或手机验收。

没有 predictor 时使用现有基础方案即可；根方案文件没有增加插件依赖。仅安装配置文件不会启用联想。开关默认关闭并在切换方案时重置。

## 生成和启用功能样本

下列操作面向开发者，先在临时用户目录试验。`fixture.tsv` 的人为分数只用于联想链、裁剪与边界测试，不能作为日常输入质量的依据。

在本仓库根目录构建 Linux 主机工具与样本：

```sh
# 要求 Python 3.12+、本机 librime 1.18.0 和相应 C++ 开发依赖；只下载固定的小型源码归档。
python3 -B others/scripts/prepare_prediction_native.py --work /tmp/lince-prediction-tools
python3 -B others/scripts/prediction.py build \
  --input others/prediction/fixture.tsv \
  --sources others/prediction/sources.json \
  --native-tool /tmp/lince-prediction-tools/native_tool \
  --dictionary cn_dicts/base.dict.yaml \
  --output dist/prediction-fixture
python3 -B others/scripts/prediction.py verify dist/prediction-fixture
```

构建器拒绝覆盖已有产物目录；重新构建请指定新的输出目录。`--dictionary` 可重复传入，用于只读覆盖审计；它不参与生成接续关系。单传基础词库与核对全部词库会产生不同的覆盖报告，数据库内容相同。

确认客户端有插件后，将完整猞猁配置及生成的 `predict.db` 复制到**测试 Rime 用户目录根部**。同时把 `lince_prediction.reverse.bin` 安装为用户目录下的 `lince-prediction-resources/keys.bin`。保留 `manifest.json`、来源、署名和许可说明供核验；不要直接加载来源不明的二进制数据库。原生 loader 并非通用的损坏文件验证器，先运行 `verify`，并确认 manifest 来源可信。

在需要启用的 `<方案ID>.custom.yaml` 中合并以下内容，再重新部署：

```yaml
patch:
  __include: lince_prediction:/patch
```

已有 `patch`、`__include`、语言模型或键位设置时，应合并到原补丁，不要整文件覆盖。所有八个方案共用同一份数据库。普通 helper／Plum 安装会带上可选配置和 Lua，但不下载预测数据，也不替用户写入此补丁；CyIME 专用包暂不带此入口。

进入方案选单打开联想。桌面默认选单保持折叠：第一项是当前方案，第二项是当前方案的设置，第三项起是其他方案。按 `F4`，选择第二项后，在二级菜单第一页选择「联想关 → 联想开」（默认第 3 项）；显示「联想开 → 联想关」时选择它即可关闭。联想开关排在中英文开关之后，不展开或替换一级菜单。二级第一页第 6 项保留 Emoji；不再提供「持续联想／关联优先」开关，开启联想后统一按最多四次连续选择运行。个人 `page_size`／开关数量可能影响位置；此开关默认关闭，切换方案后重置关闭。

全拼输入 `nihao` 并选择「你好」，应看到「学习、朋友、世界、再见」。连续点选首项得到：

```text
你好 → 学习 → 中文 → 输入法 → 测试
       第1次   第2次   第3次     第4次，停止
```

最后「测试」在样本库中仍有下一项「结束」，用于确认停止确实由四次上限触发。样本中的「学习中文→错误」用于排除累积前文查询；它不是正常推荐内容。

## 公共统计试验库

当前试用库从冻结的 Tatoeba 中文句子统计，并加入 LufsX 手工日常词对的审核子集；未引入其生成预测库或 `.gram`。可离线复现：

```sh
python3 -B others/scripts/build_prediction_public.py \
  --native-tool /tmp/lince-prediction-tools/native_tool \
  --output dist/prediction-public
python3 -B others/scripts/prediction.py verify dist/prediction-public/bundle
```

该入口还需要已安装的 OpenCC Python 绑定（本机验证为 1.4.2）。冻结输入、许可和数据规模见[资源契约](Prediction-Resources.md)。须随数据库保留 `attribution.tsv.bz2`、两份 NOTICE、GPL 全文、manifest 与对应构建源码；不能仅分发数据库后丢弃署名。

查询顺序为本次提交的完整中文键、审核允许的 4／3／2 字词尾，最后才是明确标注「通用」的「的／了／呢／吗」。普通合法中文提交可使用通用兜底，联想选择自身不会无限触发通用兜底。无关通用词的出现不代表预测准确率提高。

## 操作语义

| 操作 | 联想菜单中的行为 |
| --- | --- |
| 点击／原生候选选择 API | 只上屏所选接续，再以本次提交查下一轮 |
| 先按反引号，再按 `1`～`4`，如 `` `1 `` | 显式选择对应联想项；原 Alt／Ctrl + 数字已取消 |
| 普通数字、空格、回车 | 取消联想，进入基础方案原有处理路径；不选择联想首项 |
| 新拼音、英文、符号或功能编码 | 取消旧联想并正常输入 |
| 退格、Delete | 取消联想，将本次按键交还宿主，以便删除编辑器文字 |
| Esc | 取消联想，消费本次 Esc |
| 无结果、第四次选择后 | 清空菜单 |
| 普通中文重新上屏 | 从零开始新一轮，最多再次选择四次 |
| 关闭／重新开启、切方案、外部清空 | 不重放陈旧的 commit 历史 |
| 切简繁／中英文或启用隐私选项 | 清除旧菜单；下次合法提交后再判断是否联想 |

反引号是数字 `1` 左侧的键。只在联想菜单可见时启用此前缀；Esc、退格、开关或清空均取消等待。方案选单保持每页六项：按 F4 后选第 2 项进入当前方案设置，按 `=` 下一页、`-` 上一页，或用 Page Down／Page Up；半角／全角位于设置第二页。

“正常／单字”后有“──── 其他方案 ────”分隔占位，误选只退出选单，不切换方案或功能；其他方案排在分隔项后。

简繁转换沿现有 OpenCC 过滤器进行。查询使用本次提交尾部同类型词段的简体原文，显示与提交可以是繁体。只在原生查询回调内暂时替换历史记录，回调结束即恢复显示历史；不把整句历史改写成简体，也不把多个独立 commit 累积成句子。原生零长度联想分段仍由 predictor 创建，候选仍走 Rime 原生提交路径。

候选最终过滤器在 Emoji、简繁和去重之后执行，保证保留最多四个中文接续，避免 Emoji 扩增打破限制。普通组字的 Emoji 行为仍沿基础方案执行。

## 隐私与宿主边界

本原型固定 `legacy_mode: true`，不创建 `predict.userdb`，不做个人联想学习。`private_mode`、`_no_learning` 或 `ascii_mode` 为真时清除并抑制联想；恢复后须发生新的合法提交，不因清空或刷新重现旧菜单。

这些是**联想模块**的保证。现有输入统计仍在 `private_mode`／`_no_learning` 下累计普通中文输入，主机实测每次「你好」计数增加 2；既有主词库学习与宿主日志也不能由联想开关统一控制。不能将本补丁称为完整的无痕模式。

移动光标、换编辑器、隐藏键盘、提交失败以及敏感输入类型的识别由客户端现有 owner 处理。Android 后续需在这些边界清除 Rime 状态，并校验候选版本／会话 generation；敏感编辑器、Direct Boot 和 `IME_FLAG_NO_PERSONALIZED_LEARNING` 不能只靠方案推断。退格的 C API 返回值已验证为“不消费”，真实编辑器是否正确收到删除仍需宿主验收。

## 验证与卸载

运行[真实 Rime 测试](Prediction-Validation.md#复现命令)，测试会复制完整方案和原词库到新的临时目录，显式加载 Lua 和两个固定 predictor，不修改运行中的用户配置。

撤销时，从个人补丁中移除 `lince_prediction:/patch` 引用并重新部署；如需保留其他自定义，保留其余补丁内容。预测库可在不再被任何方案使用后移出用户目录。基础方案本身无需恢复文件。
