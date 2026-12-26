"""仅合并有明确归属规则的 rime-ice 成品数据，保留上游原始提交。"""

import argparse
import json
import subprocess
from pathlib import Path

from update_dicts import entries
from build_shoudao_mixed import build as build_shoudao_mixed


DATA_FILES = frozenset({
    *(f"cn_dicts/{name}.dict.yaml" for name in ("8105", "41448", "base", "ext", "others")),
    # en.dict.yaml was replaced by scowl.dict.yaml; neither accepts upstream edits.
    "en_dicts/en_ext.dict.yaml",
    *(f"en_dicts/{name}.txt" for name in (
        "cn_en", "cn_en_double_pinyin", "cn_en_flypy",
    )),
    "opencc/emoji.json", "opencc/emoji.txt", "opencc/others.txt",
})
# 仅保留以下明确退出维护的文件删除；其他同目录新增文件仍需人工审查。
RETIRED_FILES = {
    "cn_dicts/tencent.dict.yaml": "腾讯词库尚未启用，维持删除；未来启用须完整引入并验证排序和体积",
    "others/script/rime/错别字.txt": "上游构建检查素材，不是运行时词库，维持删除",
    "en_dicts/cn_en_abc.txt": "智能 ABC 双拼已不再维护，维持删除",
    "en_dicts/cn_en_jiajia.txt": "拼音加加双拼已不再维护，维持删除",
    "en_dicts/cn_en_sogou.txt": "搜狗双拼已不再维护，维持删除",
    "en_dicts/cn_en_ziguang.txt": "紫光双拼已不再维护，维持删除",
    "en_dicts/cn_en_mspy.txt": "微软双拼已不再维护，维持删除",
}
GUIDE = "https://github.com/LIPiston/rime-lince/blob/main/others/docs/Upstream-Integration.md"
SHOUDAO_TABLE = "en_dicts/cn_en_shoudao.txt"
SHOUDAO_INPUTS = {"en_dicts/cn_en.txt", "en_dicts/cn_en_double_pinyin.txt", "cn_dicts/8105.dict.yaml"}


class SyncError(RuntimeError):
    pass


def git(root, *args, check=True):
    result = subprocess.run(
        ["git", "-c", "core.quotePath=false", *args], cwd=root,
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    if check and result.returncode:
        raise SyncError(f"git {' '.join(args)}\n{result.stdout}{result.stderr}")
    return result


def tree_entry(root, revision, path):
    """返回模式、类型、对象 ID；缺失文件返回空字符串。"""
    output = git(root, "ls-tree", revision, "--", path).stdout
    return output.split("\t", 1)[0] if output else ""


def code_block(text):
    # 路径和提交说明也可能含反引号，选择不会提前关闭的围栏。
    fence = "```"
    while fence in text:
        fence += "`"
    return f"{fence}\n{text.rstrip()}\n{fence}\n"


def synchronize(root, upstream, report):
    notes = ["# rime-ice 同步明细\n"]
    merging = False
    try:
        if git(root, "status", "--porcelain").stdout:
            raise SyncError("工作区不干净；请先保存现有改动，本脚本不会清理它们。")
        if git(root, "rev-parse", "--verify", "MERGE_HEAD", check=False).returncode == 0:
            raise SyncError("已有未完成的 merge；请先处理，本脚本不会取消它。")
        if git(root, "rev-parse", "--is-shallow-repository").stdout.strip() != "false":
            raise SyncError("需要完整历史，请先 fetch --unshallow。")
        head = git(root, "rev-parse", "HEAD").stdout.strip()
        target = git(root, "rev-parse", "--verify", "--end-of-options", f"{upstream}^{{commit}}").stdout.strip()
        notes += [f"本地起点：`{head}`\n", f"上游目标：`{target}`\n"]
        ancestor = git(root, "merge-base", "--is-ancestor", target, head, check=False)
        if ancestor.returncode == 0:
            notes.append("上游目标已在本地历史中，无需同步。\n")
            return
        if ancestor.returncode != 1:
            raise SyncError(ancestor.stderr)
        bases = git(root, "merge-base", "--all", head, target).stdout.splitlines()
        if len(bases) != 1:
            raise SyncError("没有唯一共同祖先，需要人工检查历史关系。")
        base = bases[0]
        notes += [f"共同祖先：`{base}`\n", "## 尚未纳入的上游提交\n", code_block(
            git(root, "log", "--reverse", "--format=%H %an <%ae>%n    %s", f"{head}..{target}").stdout
        ), "## 上游文件变化与决定\n"]
        fields = git(root, "diff", "--no-renames", "--name-status", "-z", base, target).stdout.split("\0")
        changes = list(zip(fields[0:-1:2], fields[1:-1:2]))
        blocked = []
        accepted = []
        retired = []
        for status, path in changes:
            before = tree_entry(root, base, path)
            local = tree_entry(root, head, path)
            after = tree_entry(root, target, path)
            if path in DATA_FILES:
                if status != "M" or not before.startswith("100644 blob ") or not after.startswith("100644 blob "):
                    decision = "停止：数据文件新增、删除或类型变化，须核对引用和格式"
                    blocked.append(path)
                elif local not in (before, after):
                    decision = "停止：本地数据有定制，即使无文本冲突也须人工适配"
                    blocked.append(path)
                else:
                    decision = "采用上游成品数据（合并后须与上游逐字节一致）"
                    accepted.append(path)
            elif path in RETIRED_FILES and not local:
                decision = RETIRED_FILES[path]
                retired.append(path)
            else:
                decision = "停止：没有自动处理规则，须人工适配（方案、Lua、工作流及未知文件均如此）"
                blocked.append(path)
            notes.append(code_block(f"{status} {path}\n{decision}"))
        if blocked:
            raise SyncError("以下文件需要人工适配，本轮未执行 merge：\n" + "\n".join(blocked))

        # 即使最终文件树不变，也要记录已审查的上游祖先关系。
        # CPD 与已删除的腾讯词库有大量共有文本，不能让相似度推断跨来源改名。
        # 上游真实改名在前面的 --no-renames 路径检查中会按删除／新增阻塞。
        result = git(root, "-c", "rerere.enabled=false", "-c", "merge.renames=false",
                     "merge", "--no-ff", "--no-commit", "--no-verify", target, check=False)
        merging = git(root, "rev-parse", "--verify", "MERGE_HEAD", check=False).returncode == 0
        notes += ["## Git 合并输出\n", code_block(result.stdout + result.stderr)]
        if not merging:
            raise SyncError("merge 未进入预期的待提交状态。")
        conflicts = git(root, "diff", "--name-only", "--diff-filter=U", "-z").stdout.rstrip("\0").split("\0")
        unknown_conflicts = [path for path in conflicts if path and path not in retired]
        if unknown_conflicts:
            raise SyncError("未解决的冲突：\n" + "\n".join(unknown_conflicts))
        if result.returncode and not any(conflicts):
            raise SyncError("Git 合并失败，请查看合并输出。")
        for path in retired:
            git(root, "rm", "-f", "--ignore-unmatch", "--", path)
        if git(root, "ls-files", "-u").stdout:
            raise SyncError("仍有未解决的冲突，停止提交。")
        changed = set(git(root, "diff", "--cached", "--name-only", "-z", head).stdout.rstrip("\0").split("\0")) - {""}
        if changed - set(accepted):
            raise SyncError("合并产生了未批准的文件变化：\n" + "\n".join(sorted(changed - set(accepted))))
        for path in accepted:
            index = git(root, "ls-files", "-s", "--", path).stdout.split()
            expected = tree_entry(root, target, path).split()
            if index[:2] != [expected[0], expected[2]]:
                raise SyncError(f"{path}: 合并结果与上游成品不一致。")
            source = root / path
            if not source.stat().st_size:
                raise SyncError(f"{path}: 文件为空。")
            if path.endswith(".dict.yaml"):
                count = sum(1 for _ in entries(source, allow_unencoded=(path == "cn_dicts/others.dict.yaml")))
                notes.append(f"`{path}`：词库格式检查通过，{count} 条。\n")
            elif path.endswith(".json"):
                json.loads(source.read_text(encoding="utf-8"))
        derived = []
        if SHOUDAO_INPUTS.intersection(accepted) and tree_entry(root, head, SHOUDAO_TABLE):
            source = root / SHOUDAO_TABLE
            content = build_shoudao_mixed(root)
            if source.read_text(encoding="utf-8") != content:
                source.write_text(content, encoding="utf-8")
                git(root, "add", "--", SHOUDAO_TABLE)
                derived.append(SHOUDAO_TABLE)
                notes.append(f"`{SHOUDAO_TABLE}`：按本轮全拼／自然码成品重新派生，保留词条和顺序。\n")
        git(root, "diff", "--cached", "--check")
        message = (
            f"chore(upstream): 同步 rime-ice 至 {target[:12]}\n\n"
            "使用普通 merge 保留上游原始提交、作者和历史。\n"
            + "\n".join(f"采纳：{path}" for path in accepted) + "\n"
            + "\n".join(f"派生：{path}（沿用上游词条，仅转换首道编码）" for path in derived) + "\n"
            + "\n".join(f"保留删除：{path}；{RETIRED_FILES[path]}" for path in retired)
            + f"\n\n校验：路径规则、成品一致性、词库格式和 diff --check；未执行客户端部署。\n"
            f"Rime-Ice-Upstream: {target}\n"
        )
        git(root, "-c", "commit.gpgSign=false", "commit", "--no-verify", "-m", message)
        merging = False
        parents = git(root, "show", "-s", "--format=%P", "HEAD").stdout.split()
        if parents != [head, target]:
            raise SyncError("merge 双亲关系异常，禁止推送。")
        notes += ["## 本地合并成功\n", f"合并提交：`{git(root, 'rev-parse', 'HEAD').stdout.strip()}`\n",
                  "上游原始提交保持不变。推送是否成功请查看工作流最终日志。\n"]
    except (SyncError, ValueError, OSError) as error:
        notes += ["## 同步失败\n", code_block(str(error))]
        if merging:
            aborted = git(root, "merge", "--abort", check=False)
            notes.append("已取消本轮未提交的 merge。\n" if not aborted.returncode else
                         "取消 merge 失败，请检查工作区：\n" + code_block(aborted.stdout + aborted.stderr))
        raise
    finally:
        notes.append(f"[人工／AI 合并指南]({GUIDE})\n")
        text = "\n".join(notes)
        report.write_text(text, encoding="utf-8")
        print(text, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path.cwd())
    parser.add_argument("--upstream", default="refs/remotes/rime-ice/main")
    parser.add_argument("--report", type=Path, required=True, help="报告应放在工作区外，避免影响干净检查")
    args = parser.parse_args()
    try:
        synchronize(args.repo.resolve(), args.upstream, args.report)
    except (SyncError, ValueError, OSError):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
