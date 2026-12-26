#!/usr/bin/env python3
"""从现有全拼／自然码成品表对齐音节，派生首道混输表，不增删词条。"""
import argparse
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "en_dicts/cn_en_shoudao.txt"
INITIALS = {"zh": "v", "ch": "i", "sh": "e"}
FINALS = {
    "iu": "q", "ua": "w", "ia": "k", "uan": "t", "van": "t",
    "ue": "l", "ve": "b", "ing": "g", "uai": "g", "uo": "o",
    "un": "z", "vn": "z", "ong": "h", "iong": "h", "iang": "x",
    "uang": "x", "en": "k", "eng": "f", "ang": "y", "ian": "n",
    "an": "j", "iao": "p", "ao": "d", "ai": "l", "ei": "m",
    "ie": "r", "ui": "v", "ou": "s", "in": "c",
}
ZERO = {"a": "aa", "o": "oo", "e": "ue", "ei": "ui", "eng": "uf",
        "ang": "ay", **{s: s for s in ("ai", "ao", "an", "en", "ou", "er")}}
NATURAL = dict(FINALS, ia="w", uan="r", van="r", ue="t", ve="t", ing="y",
               uai="y", un="p", vn="p", ong="s", iong="s", iang="d",
               uang="d", en="f", eng="g", ang="h", ian="m", ao="k",
               ai="l", ei="z", ie="x", ou="b", iao="c", **{"in": "n"})
DIGITS = dict(zip("0123456789ⅠⅡ", ("ling", "yi", "er", "san", "si", "wu",
                                   "liu", "qi", "ba", "jiu", "yi", "er")))


def encode(syllable, natural=False):
    if syllable in ("nue", "lue"):
        syllable = syllable[0] + "ve"
    if syllable in ZERO:
        return ({"a": "aa", "e": "ee", "o": "oo", "ang": "ah", "eng": "eg"}
                .get(syllable, syllable) if natural else ZERO[syllable])
    initial = syllable[:2] if syllable.startswith(("zh", "ch", "sh")) else syllable[:1]
    final = syllable[len(initial):]
    keys = {"zh": "v", "ch": "i", "sh": "u"} if natural else INITIALS
    return keys.get(initial, initial) + (NATURAL if natural else FINALS).get(final, final)


def rows(name, root=ROOT):
    result = []
    for number, line in enumerate((root / "en_dicts" / name).read_text(encoding="utf-8").splitlines(), 1):
        if not line or line.startswith("#"):
            continue
        fields = line.split("\t")
        if len(fields) < 2 or not fields[0] or not fields[1]:
            raise ValueError(f"{name}:{number}: 混输词条缺少文字或编码")
        result.append(fields)
    return result


def build(root=ROOT):
    readings = {}
    # 音节边界由单字读音和两张既有成品码表共同确定；不重新注音、不调整排序或权重。
    for line in (root / "cn_dicts/8105.dict.yaml").read_text(encoding="utf-8").splitlines():
        fields = line.split("\t")
        if len(fields) >= 2 and len(fields[0]) == 1:
            readings.setdefault(fields[0], set()).add(fields[1])
    full, natural = rows("cn_en.txt", root), rows("cn_en_double_pinyin.txt", root)
    if len(full) != len(natural):
        raise ValueError("全拼与自然码表条数不一致，请先核对上游成品")
    result = []
    for source, reference in zip(full, natural):
        word, code, *extra = source
        if word != reference[0] or extra != reference[2:]:
            raise ValueError(f"成品表词条或权重不一致：{source!r} / {reference!r}")
        ref_code = reference[1]

        @lru_cache(None)
        def align(index, left, right):
            if index == len(word):
                return {""} if left == len(code) and right == len(ref_code) else set()
            char = word[index]
            alternatives = [(char, char, char), (char.lower(), char.lower(), char.lower())]
            for syllable in readings.get(char, set()) | ({DIGITS[char]} if char in DIGITS else set()):
                alternatives.append((syllable, encode(syllable, True), encode(syllable)))
            if char in "·.-":
                alternatives.append(("", "", ""))
            found = set()
            for a, b, replacement in alternatives:
                if code.startswith(a, left) and ref_code.startswith(b, right):
                    found.update(replacement + suffix for suffix in
                                 align(index + 1, left + len(a), right + len(b)))
            return found

        candidates = align(0, 0, 0)
        if len(candidates) != 1:
            raise ValueError(f"无法唯一对齐 {word}: {code} / {ref_code}: {sorted(candidates)}")
        result.append("\t".join([word, candidates.pop(), *extra]))
    header = """# Rime table
# coding: utf-8
#@/db_name\tcn_en_shoudao.txt
#@/db_type\ttabledb
#
# 来源：https://github.com/iDvel/rime-ice，保留现有 cn_en.txt 的词条、大小写、顺序及权重。
# 首道键位参考 amzxyz/rime-wanxiang（amzxyz 及其贡献者，CC BY 4.0）：
# https://github.com/amzxyz/rime-wanxiang/blob/95cb5af0583c52dc7df2569395561b519c0c4020/wanxiang_algebra.yaml
# https://creativecommons.org/licenses/by/4.0/
# LIPiston 适配首道编码，由 others/scripts/build_shoudao_mixed.py 派生，不独立维护词条。
# 此行之后不能写注释
"""
    return header + "\n".join(result) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="仅核对现有产物")
    args = parser.parse_args()
    content = build()
    if args.check:
        if not OUTPUT.is_file() or OUTPUT.read_text(encoding="utf-8") != content:
            raise SystemExit("首道混输表需重新派生：python3 -B others/scripts/build_shoudao_mixed.py")
    else:
        OUTPUT.write_text(content, encoding="utf-8")
    print(f"首道混输表核对通过：{len(rows('cn_en.txt'))} 条")


if __name__ == "__main__":
    main()
