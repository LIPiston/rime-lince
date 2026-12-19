# 英语主词库：固定 SCOWL size 35

猞猁拼音使用 `en_dicts/scowl.dict.yaml`，字典名为 `scowl`。旧 `en_dicts/en.dict.yaml` 已移除，`melt_eng.dict.yaml` 按 software、en_ext、scowl 顺序导入。普通部署直接使用仓库中的生成文件，不联网下载 SCOWL，也不需要数据库或生成工具。

重新部署后生效。配置助手更新既有用户目录时可能保留旧 `en.dict.yaml`，但本项目默认词典已不再引用它；若自定义补丁直接引用旧库，需改为 `en_dicts/scowl`，确认无其他用途后可自行移除旧文件。

## 来源和转换

来源为 [en-wl/wordlist](https://github.com/en-wl/wordlist/tree/92f7c7b7943e0f51d29a267cb5f402d5ed78f28b)（SCOWL / English Speller Database，ESDB），固定提交 `92f7c7b7943e0f51d29a267cb5f402d5ed78f28b`。参数固定为 size 35、美式拼写 A、变体级别 1、去重音：

```sh
./scowl --db ./scowl.db word-list 35 A 1 --deaccent
```

stdout 包含 43,735 个词形，其中 4,815 个含撇号；这是词形集合，不是词根数或词频排名。以 ASCII 字节序排序、去重，保留大小写和撇号，每行转换为 `词形<Tab>词形<Tab>100`，不推测词频。生成器拒绝空词、制表符、非预期字符、错误条数或摘要。完整替换旧主词库，没有读取旧 Google/Norvig 或 rime-melt 词条、权重和排序。

固定来源、命令参数及摘要保存在 [source.lock.json（仓库）](https://github.com/LIPiston/rime-lince/blob/main/others/scowl/source.lock.json)，转换工具为 [build_scowl.py（仓库）](https://github.com/LIPiston/rime-lince/blob/main/others/scripts/build_scowl.py)。原始导出和排序去重后的纯词表恰好相同，均为 391,792 字节，SHA-256：

```text
37f2b85490dc1c9fed2917241de77a0e069db5b14bf92a399b312ff3e6f874bb
```

## 许可与分发范围

Copyright 2000–2026 Kevin Atkinson；其他贡献者和原始数据说明详见逐字节保留的[完整 SCOWL Copyright](licenses/SCOWL-Copyright.txt)。其 SHA-256 为：

```text
9101b00a7d504f925073d1360c4745c58bd76329f163542ab01fb8de710ad96a
```

原始声明允许使用、复制、修改、分发和销售 ESDB 或其生成词表，须在副本及配套文档保留指定的版权和许可声明。这是 SCOWL/ESDB 的原始宽松条款，不简化标为 MIT。原文说明，未含澳式英语的普通生成词表仅需首个 `===` 之前的声明；本仓库仍附上完整原文。这里仅使用美式普通词表，不分发数据库、澳式词表、affix 文件或 WordNet 词性数据。原文亦说明其 COCA 数据处理不要求另购 COCA 许可，相关声明继续完整保留。

Nightly 各 ZIP、CyIME、Plum 两版配方及配置助手均携带本说明、致谢和许可原文。CyIME 将词典放在 `lince_en_dicts/scowl.dict.yaml`，本说明与原文位于 `lince/others/docs/` 及其 `licenses/` 子目录。单独复制词典分发时也须附上原始声明和来源说明。

`en_ext.dict.yaml`、`software.dict.yaml`、`cn_en*.txt`、英文方案及 Lua 保持各自来源和许可，不因本次替换获得新授权。Easy English 可见历史已提供 LGPLv3 文本和 Patrick 署名的具体依据；`rime-melt` 分支的新增改动、旧主词库和长词 Lua 仍须按各自来源边界核对，详见[致谢与许可](Credits.md)。本次未对整个仓库或 APK 作发行许可结论。

## 重建与核对

以下在仓库根目录执行。获取源码需要网络；随后重建离线运行。依赖 Git、Python 3 和其 SQLite 模块，以及该固定源码的构建输入；数据库每次在临时目录从源码重新建立，不复用 checkout 中的 `scowl.db`。临时空间不足或挂载不支持 SQLite 写入时，可将 `TMPDIR` 指向有空间的磁盘目录。

```sh
git clone https://github.com/en-wl/wordlist /path/to/scowl-source
git -C /path/to/scowl-source checkout --detach 92f7c7b7943e0f51d29a267cb5f402d5ed78f28b
python3 -B others/scripts/build_scowl.py --source /path/to/scowl-source
python3 -B others/scripts/build_scowl.py --source /path/to/scowl-source --output /path/to/second.dict.yaml
cmp en_dicts/scowl.dict.yaml /path/to/second.dict.yaml
python3 -B others/scripts/build_scowl.py --source /path/to/scowl-source --check
```

生成器核对 Git HEAD、已跟踪文件未修改、完整许可、原始导出及排序后摘要，再检查 Rime 产物；`--check` 不写文件。更新固定来源时须重新核实许可、参数、条数和摘要，并完整重建。rime-ice 触及旧 `en.dict.yaml` 或新 `scowl.dict.yaml` 都会停止自动同步，要求人工适配；不得自动恢复旧库。

## 验证

2026-12-19 的生成文件为 959,167 字节，统一权重 100；单独 ZIP deflate 的条目压缩数据为 217,336 字节（含 ZIP 目录及文件名共 217,482 字节）。产物 SHA-256：

```text
466088d61c35105f3092915b2db00fe666eaeda97f0b8f605b2205f1df1a56e2
```

真实 Rime 验证工具为 [test_english_rime.py（仓库）](https://github.com/LIPiston/rime-lince/blob/main/others/scripts/test_english_rime.py)。在 Linux 安装 librime 开发文件与 Lua 插件后，可在新的隔离目录运行，不操作日常用户词库：

```sh
mkdir -p /path/to/native-tools
g++ -std=c++17 -O2 others/prediction/rime_probe.cc -lrime -ldl -o /path/to/native-tools/rime_probe
python3 -B others/scripts/test_english_rime.py --work /path/to/new-rime-test \
  --native /path/to/native-tools --lua /path/to/librime-lua.so
python3 -B others/scripts/test_sync_upstream.py
python3 -B others/scripts/test_update_dicts.py
```

Linux librime 1.18.0 与 Lua 插件的隔离部署验证通过，共检查 5 个方案、104 次候选上屏；覆盖常用词、大小写、专名、去撇号派生、补充词库与软件名保留，以及重码补充词的优先顺序。全大写输入在中文方案中由既有英语过滤器输出为全大写，独立英文方案保留词典大小写。测试验证候选可查询、可上屏，不要求全部位于首页；全拼的 `cant`、`dont` 样本需翻页。词汇覆盖和排序会变化，SCOWL 不提供旧词库的词频信息。

本机编译的 `melt_eng.table.bin` 为 1,235,468 字节、`melt_eng.reverse.bin` 为 437,008 字节、`melt_eng.prism.bin` 为 16,735,388 字节，合计 18,407,864 字节；这包含补充词库和现有拼写派生，不是 SCOWL 裸词表大小，也不等于运行内存或 APK 增量。各平台客户端 UI、Android APK 增量与运行内存仍需在相应平台验证；独立资源修改不会自动更新 Android 固定子模块版本。

[文档中心（在线）](https://github.com/LIPiston/rime-lince/blob/main/others/docs/README.md)
