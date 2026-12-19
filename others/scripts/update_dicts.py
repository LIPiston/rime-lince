"""准备词库更新，裁剪 CPD 中被核心词库覆盖的记录，并按词库分别提交。"""

import argparse
import itertools
import json
import math
import re
import shutil
import subprocess
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[2]
DICTIONARIES = {
    "moegirl": (
        "萌娘百科",
        "https://github.com/outloudvi/mw2fcitx/releases/latest/download/moegirl.dict.yaml",
        "CC BY-NC-SA（上游数据未指定版本）；站点文本为 CC BY-NC-SA 4.0 https://creativecommons.org/licenses/by-nc-sa/4.0/",
    ),
    "minecraft-cn": (
        "Minecraft 中文 Wiki",
        "https://github.com/LIPiston/fcitx5-pinyin-minecraft/releases/download/nightly/minecraft-cn.dict",
        "CC BY-NC-SA 3.0 https://creativecommons.org/licenses/by-nc-sa/3.0/",
    ),
    "cpd": (
        "CPD",
        "https://github.com/wuhgit/CustomPinyinDictionary/releases/latest/download/CustomPinyinDictionary_Fcitx.dict",
        "CC BY-SA 4.0 https://creativecommons.org/licenses/by-sa/4.0/",
    ),
}


def entries(path, *, allow_unencoded=False):
    """读取词条；仅检查上游 others 时显式允许 Rime 自动注音的单列词条。"""
    in_header = False
    count = 0
    with path.open(encoding="utf-8-sig") as source:
        for number, line in enumerate(source, 1):
            line = line.rstrip()
            if line == "---":
                if in_header or count:
                    raise ValueError(f"{path}:{number}: 意外的词库头")
                in_header = True
                continue
            if in_header:
                if line == "...":
                    in_header = False
                elif re.match(r"^(columns|encoder|use_preset_vocabulary|vocabulary):", line):
                    raise ValueError(f"{path}:{number}: 不支持自定义列或自动注音设置")
                continue
            if not line or line.startswith("#"):
                continue
            parts = line.split("\t")
            if allow_unencoded and len(parts) == 1:
                count += 1
                yield parts[0], "", ""
                continue
            if len(parts) not in (2, 3) or not parts[0] or not parts[1].strip():
                raise ValueError(f"{path}:{number}: 词条必须包含文字和拼音，可选第三列词频")
            text, code = parts[:2]
            weight = parts[2] if len(parts) == 3 else ""
            value = float(weight or 0)
            if not math.isfinite(value) or value < 0:
                raise ValueError(f"{path}:{number}: 无效词频 {weight!r}")
            count += 1
            yield text, " ".join(code.split()), weight
    if in_header or not count:
        raise ValueError(f"{path}: 词库为空或文件头未结束")


def core_weights(root):
    # 保留的 rime-ice 原有词库仅作只读比对，去重结果只写回 CPD。
    weights = {}
    for name in ("base", "ext"):
        for text, code, weight in entries(root / "cn_dicts" / f"{name}.dict.yaml"):
            key = text, code
            weights[key] = max(weights.get(key, 0), float(weight or 0))
    return weights


def prepare(name, source, staging, root=ROOT):
    label, url, license_note = DICTIONARIES[name]
    staging.mkdir(parents=True, exist_ok=True)
    output = staging / f"{name}.dict.yaml"
    manifest = staging / f"{name}.json"
    # 重试准备时不能留下上一次的待提交结果。
    output.unlink(missing_ok=True)
    manifest.unlink(missing_ok=True)
    references = core_weights(root) if name == "cpd" else {}
    retained = removed = 0
    date = datetime.now(ZoneInfo("Asia/Shanghai")).date().isoformat()
    with output.open("w", encoding="utf-8", newline="\n") as target:
        target.write(
            f"# Rime dictionary\n# encoding: utf-8\n# 自动构建于 {date}\n# {label}\n"
            f"# 来源：{url}\n# 许可：{license_note}\n"
            "# 猞猁拼音：转换为 Rime 格式并整理文件头。\n"
        )
        if name == "moegirl":
            target.write(
                "# 内容来源：萌娘百科及其贡献者 https://zh.moegirl.org.cn/\n"
                "# 收录范围：页面标题、模板链接名称等，由上游清理并注音生成词条。\n"
                "# 构建及补充词条来源：https://github.com/outloudvi/mw2fcitx/wiki/fcitx5-pinyin-moegirl\n"
                "# 本仓库按非商业自用和免费分享范围再分发，保留署名并注明清理、简繁转换、注音和补充名称等修改。\n"
                "# 代表页面链接（署名写法示例）：https://zh.moegirl.org.cn/稗田阿求\n"
                "# 示例只说明链接写法，不代表全词库已逐词匹配原页面；不含百科正文或图片。\n"
            )
        elif name == "minecraft-cn":
            target.write(
                "# 内容来源：中文 Minecraft Wiki 贡献者 https://zh.minecraft.wiki/\n"
                "# 词库项目：https://github.com/LIPiston/fcitx5-pinyin-minecraft\n"
                "# 原项目：https://github.com/oldherl/fcitx5-pinyin-minecraft\n"
                "# 本仓库按非商业自用和免费分享范围再分发，保留署名并注明名称清理、简繁转换、注音和格式转换等修改。\n"
                "# 附加条款：https://meta.weirdgloop.org/w/Licensing?oldid=1299\n"
                "# 代表页面链接（署名写法示例）：https://zh.minecraft.wiki/w/钻石；贡献历史：https://zh.minecraft.wiki/w/钻石?action=history\n"
                "# 示例只说明链接写法，不代表全词库已逐词匹配原页面；中文 Minecraft Wiki 与 Minecraft、Mojang、微软没有从属关系。\n"
            )
        if name in ("moegirl", "minecraft-cn"):
            target.write("# 完整来源及使用说明：others/docs/Credits.md\n")
        if name == "cpd":
            target.write("# 修改：移除被 base/ext 相同文字、相同拼音且词频不低的多音节记录覆盖的条目。\n")
        target.write(f'---\nname: {name}\nversion: "{date}"\nsort: by_weight\n...\n')
        for text, code, weight in entries(source):
            # 单音节有编译期去重；只裁剪多音节词，保留更高词频及其他读音。
            if (name == "cpd" and " " in code
                    and references.get((text, code), -1) >= float(weight or 0)):
                removed += 1
                continue
            row = [text, code] + ([weight] if weight else [])
            target.write("\t".join(row) + "\n")
            retained += 1
    if not retained:
        raise ValueError(f"{label}: 处理后没有词条，停止更新")
    current = root / "cn_dicts" / output.name
    # 顺序参与比较，保留同权重词条的先后关系；忽略日期、注释和空行变化。
    if all(a == b for a, b in itertools.zip_longest(entries(current), entries(output))):
        output.unlink()
        print(f"{label}：词条、拼音、词频和顺序均未变化，不提交。")
        return
    manifest.write_text(json.dumps({"retained": retained, "removed": removed}), encoding="utf-8")
    print(f"{label}：保留 {retained} 条，移除 {removed} 条被核心词库覆盖的记录。")


def publish(staging, root=ROOT):
    def git(*args):
        return subprocess.run(["git", *args], cwd=root, check=True)

    git("diff", "--cached", "--exit-code", "--quiet")
    updates = []
    for name in DICTIONARIES:
        manifest = staging / f"{name}.json"
        if manifest.exists():
            data = json.loads(manifest.read_text(encoding="utf-8"))
            source = staging / f"{name}.dict.yaml"
            if not source.is_file() or data["retained"] <= 0 or data["removed"] < 0:
                raise ValueError(f"{name}: 待更新文件或统计无效")
            updates.append((name, source, data))
    for name, source, data in updates:
        label, url, _ = DICTIONARIES[name]
        relative = f"cn_dicts/{name}.dict.yaml"
        shutil.copyfile(source, root / relative)
        git("add", "--", relative)
        body = f"来源：{url}\n\n保留 {data['retained']} 条词条。"
        suffix = ""
        if name == "cpd":
            suffix = "并去重" if data["removed"] else ""
            body += (
                f"\n移除 {data['removed']} 条被 base/ext 同词同音且词频不低的记录覆盖的多音节条目。"
                "\n从完整上游重建，保留独有词、不同读音和更高词频。"
            )
        spacing = " " if label[0].isascii() else ""
        git("commit", "-m", f"chore(dict(cn)): 更新{spacing}{label}{spacing}词库{suffix}", "-m", body)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="仓库根目录")
    commands = parser.add_subparsers(dest="command", required=True)
    prepare_parser = commands.add_parser("prepare", help="验证、处理并暂存一份词库")
    prepare_parser.add_argument("dictionary", choices=DICTIONARIES)
    prepare_parser.add_argument("--source", type=Path, required=True)
    prepare_parser.add_argument("--staging", type=Path, required=True)
    publish_parser = commands.add_parser("publish", help="将准备好的词库分别提交，不推送")
    publish_parser.add_argument("--staging", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(args.dictionary, args.source, args.staging, args.root)
    else:
        publish(args.staging, args.root)


if __name__ == "__main__":
    main()
