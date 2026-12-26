# 上游更新与适配

本文说明猞猁拼音与雾凇拼音的来源关系，以及将上游改动纳入猞猁拼音时需要完成的检查和适配。

## 文档导航

- [文档中心](README.md)
- [仓库协作指南](../../AGENTS.md)
- [仓库文件说明](Repository-Guide.md)
- [致谢与许可](Credits.md)

## 项目来源

猞猁拼音从原始上游 [iDvel/rime-ice（雾凇拼音）](https://github.com/iDvel/rime-ice) 分支发展而来，当前由 [LIPiston/rime-lince](https://github.com/LIPiston/rime-lince) 独立维护。上游贡献和第三方代码的来源、版权及许可信息应随相关内容保留。

Git 远程约定如下：

| 远程 | 仓库 | 用途 |
| --- | --- | --- |
| `origin` | `LIPiston/rime-lince` | 猞猁拼音的开发、提交和发布。 |
| `rime-ice` | `iDvel/rime-ice` | 查看和获取雾凇拼音原始上游的变更。 |

## 纳入上游变更

猞猁拼音基于 rime-ice 的成品配置和数据进行修改。[Sync rime-ice 工作流](../../.github/workflows/sync-upstream.yml) 每周三 01:30 UTC 运行，也可在 `main` 手动触发。有明确规则的数据更新自动合并并推送 `main`；涉及功能、未知文件或未解决冲突时，整轮停止，由维护者配合 AI 审查适配。

同步使用普通 `git merge --no-ff`，保留上游原始 SHA、作者、提交者和提交说明。不要只复制文件、cherry-pick、squash 或 rebase 来代替历史整合。合并提交的中文正文记录采纳和不采用的文件及原因；方案署名保留本仓库修改者 LIPiston 在最前，再列原作者。

## 自动同步的边界

处理代码为 [sync_upstream.py](../scripts/sync_upstream.py)。工作流完整获取历史，固定本地起点、上游目标和唯一共同祖先，检查共同祖先到上游目标的全部文件变化，然后应用以下规则：

| 文件 | 自动处理方式 |
| --- | --- |
| `cn_dicts/` 下 `8105`、`41448`、`base`、`ext`、`others` 五份 `*.dict.yaml` | 接受现有文件的内容更新；上游增加、删除或改变文件类型时停止。 |
| `en_dicts/en_ext.dict.yaml` 及现有三个中英混输码表 | 同上，精确文件清单见脚本；不按通配符接收新文件。微软、智能 ABC、搜狗、紫光和拼音加加双拼的码表已退出维护；这些明确文件的上游更新会保留本地删除。搜狗网络热词词库也已按维护者决定从资源仓库排除，不由上游同步或更新工作流恢复。 |
| `en_dicts/cn_en_shoudao.txt` | 本地编码派生产物，不接受上游覆盖。同步全拼／自然码混输源表或 `8105` 时，用 `build_shoudao_mixed.py` 保留本轮源表词条、顺序和权重重新派生；对齐失败则取消整轮 merge。其他原有码表仍须与上游逐字节一致。 |
| `en_dicts/en.dict.yaml`、`en_dicts/scowl.dict.yaml` | 旧 `en` 已删除，英文方案改用本地固定 SCOWL/ESDB 的 `scowl`。上游触及任一文件时，即使无文本冲突，也停止整轮同步并要求人工适配，不自动恢复旧库或覆盖新库。来源与重建规则见[英语主词库](English-Dictionary.md)。 |
| `opencc/emoji.json`、`emoji.txt`、`others.txt` | 同上。 |
| `cn_dicts/tencent.dict.yaml` | 本地仍不存在时维持删除。暂不启用；未来若决定启用，应完整引入并重新评估排序、体积和去重。 |
| `others/script/rime/错别字.txt` | 本地仍不存在时维持删除。这是上游构建检查素材，并非 Rime 加载的词库。 |
| 其余文件，包括方案、Lua、主词典、默认配置、README、工作流、许可和新文件 | 即使 Git 能无冲突合并，也停止并要求人工适配。 |

数据文件若存在与共同祖先不同的本地改动，也停止；本地内容已逐字节等于目标上游时例外。合并阶段关闭 Git 的相似度改名推断，避免将已删除的腾讯词库误认成独立来源的 CPD；上游真实改名按删除和新增检查，仍需人工处理。合并后检查暂存区只含批准的数据变化、上游成品逐字节一致、词库列及词频格式、JSON 语法和 `git diff --check`；首道编码派生是上表列明的本地适配。使用本仓库的首道派生器，不运行已删除的上游生成工具，不改写 CPD，也不在 Action 中部署 Rime 客户端。

只有所有变化均有明确决定且检查通过，才创建双亲 merge 并普通推送 `main`，不创建 PR、不申请 PR 权限、不自动强推。`contents: write` 是推送代码所必需的权限，与现有词库更新流程相同。保护规则拒绝推送或 `main` 在运行期间前进时，工作流失败，核对远端后重新运行或人工合并。

仅有已排除文件变化、最终文件树不变时，也创建 merge 来记录已审查的祖先关系。**merge 会将整个上游目标记为已整合**，不能把尚未适配的方案或 Lua 简单选为本地版本后当作完成，否则后续同步不会再次提示这些改动。暂缓项应先完成适配，或明确记录固定 SHA、文件和后续任务后再由维护者决定。

## Action 失败后配合 AI 合并

工作流最后的 **Final log and manual merge guide** 步骤和运行摘要会显示失败日志及本文链接。报告列出本地起点、上游 SHA、共同祖先、原始提交作者、全部变化文件及决定；获取上游或推送失败时，也会保留相应日志。GitHub 是否通知取决于账号的 Actions 通知设置。

将失败运行链接、最后一步日志和下面这段请求交给有仓库访问权限的 AI：

> 请先阅读 AGENTS.md 和 others/docs/Upstream-Integration.md，按本次 Action 日志固定的上游 SHA 审查同步。使用完整 Git 历史和普通 merge 保留原始上游提交；先检查当前工作区与远端 main，在独立分支或 worktree 操作。逐项处理所有变化，保留猞猁拼音定制及 LIPiston 在最前的署名顺序，维持尚未启用的腾讯词库和错别字素材的删除。不要用统一 ours/theirs 跳过未知功能变更，不要只复制词库或 squash。完成相关 Rime 部署和输入检查，报告采纳、适配、不采用的内容及验证结果；推送前遵循我在本次会话中的授权范围。

人工或 AI 的操作步骤：

1. 先运行 `git status --short --branch`，保存已有工作，检查 `origin` 与 `rime-ice` 地址。获取当前 `origin/main` 和真实上游的完整历史，记录远端是否已在失败后发生变化。不要对脏工作区使用 reset 或直接重开 merge。
2. 从最新 `origin/main` 创建独立工作分支，例如 `git switch -c review/rime-ice-YYYYMMDD origin/main`。若要保护当前工作区，改用 `git worktree add -b review/rime-ice-YYYYMMDD <新目录> origin/main`。
3. 从日志复制完整上游 SHA，用 `git show <上游SHA>` 核实对象，再运行 `git merge-base --all HEAD <上游SHA>`、`git log --reverse HEAD..<上游SHA>`、`git diff --name-status <共同祖先> <上游SHA>`。日志目标已被远端改写或无法获取时，先说明历史差异，不静默改为最新版本。
4. 使用 `git -c rerere.enabled=false -c merge.renames=false merge --no-ff --no-commit <上游SHA>`。查看全部差异及 `git diff --name-only --diff-filter=U`；既处理冲突，也审查无冲突的方案和 Lua 改动。可用 `git show <上游SHA>:<文件>` 核对原始实现。没有完成适配就使用 `git merge --abort` 退出本轮，不为消除报错扩大自动处理范围。
5. 只有本地仍删除时，对明确已排除文件保留删除。其他内容按下方适配清单处理，检查主词典引用、功能依赖、来源及许可；大型词库先读文件头、用 `rg` 定位，按上游成品核对，不另行生成或清理核心数据。英语主词库保留固定 SCOWL 来源，不能回退为上游 Google/melt 合并数据；处理上游该文件的原因和取舍须显式记录。
6. 运行 `git diff --cached --check`，检查无未解决冲突；在本地 Rime 客户端重新部署，验证涉及的全拼／双拼、词条和功能。修改了同步规则时还应运行 `python3 -B others/scripts/test_sync_upstream.py`。Action 的格式检查不能代替输入行为验证。
7. 用 Conventional Commits 标题和中文正文提交 merge，说明固定 SHA、文件取舍和验证范围。用 `git show -s --format='%H %P' HEAD` 检查双亲，再用 `git merge-base --is-ancestor <上游SHA> HEAD` 确认原提交为祖先。若通过 PR 落地，应选择 **Create a merge commit**；squash/rebase 会丢失所需的原始祖先关系。
8. 按维护者授权普通推送，拒绝强推。若远端 main 已前进，先合并并重新验证。人工合并完成后，重新运行 Action，应报告上游目标已在历史中；若阻塞来自本地定制，需明确继续人工维护还是调整对应的精确文件规则。

## 猞猁拼音适配清单

### 项目名称和链接

面向用户和 GitHub 的项目名称使用“猞猁拼音”与 `rime-lince`。同步上游文档或工作流时，检查并适配：

- 仓库 URL、README 文档和安装说明中的下载地址。
- Release、Nightly 构建和工作流中的仓库条件、产物名称及发布链接。
- Issue 模板、配置助手、版本检查和安装脚本中的项目地址。
- 显示给用户的项目名称和说明。

### 兼容性标识

猞猁拼音的全拼方案 ID、主词典名和 Plum 配方 ID 统一为 `lince`，对应 `lince.schema.yaml`、`lince.dict.yaml` 和 `lince.custom.yaml`。仓库和发行物仍使用 `rime-lince`。旧 ID 和 userdb 数据按[安装指南](Installation.md#从旧-id-迁移)迁移。移入上游变更时检查方案 ID、词典名、配置节点、安装路径和版本状态文件，避免重新引入上游标识；来源链接及兼容旧数据所需的标识应保留。

### 方案菜单

同步默认配置和全拼／双拼方案时，保留 `default.yaml` 的 selector 直接翻页、各方案先于标点执行的翻页绑定，以及“正常／单字”后的单项分隔占位；在本地 Rime 中检查一级／二级菜单、候选翻页和分隔项不提交文字的行为。双拼适配小鹤、自然码、首道，不恢复已移除方案。三者各自维护完整方案配置，不通过 `__include` 继承其他中文主方案；通用功能调整须分别适配并验证。保留首道独立的英文、拆字 prism 和辅码过滤器引用，不改回全拼或其他双拼，并验证移除其他中文主方案后仍能部署。混输源表更新后检查首道派生产物，勿独立修改首道词条。

### 自动化工作流

处理上游工作流时，逐项确认其触发条件、权限、目标仓库和输出目标。rime-ice 同步只按本页的精确文件规则自动处理；词库更新与 Nightly 发布继续按本仓库设置独立维护，不自动引入上游工作流。功能改动通过本地 Rime 客户端部署验证。

## 更新记录

纳入的上游修复或功能如果会影响用户行为、配置兼容性或安装方式，应在提交说明中记录结果和兼容性提示。词库、脚本或功能来源有变化时，同步检查[致谢与许可](Credits.md)。

## 相关主题

- 文件和源数据归档：参阅[仓库文件说明](Repository-Guide.md)。
- 验证方式和提交约定：参阅[仓库协作指南](../../AGENTS.md)。
- 安装与更新方式：参阅[安装指南](Installation.md)。
