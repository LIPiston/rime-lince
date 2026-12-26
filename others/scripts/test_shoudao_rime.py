#!/usr/bin/env python3
"""在隔离用户目录部署真实 Rime，验证首道键位、预编辑、混输、拆字和功能。"""
import argparse
import json
from pathlib import Path
import shutil

from build_shoudao_mixed import ROOT, encode
from rime_test_helpers import Probe, stage
from test_english_rime import lookup, check_initials


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True)
    parser.add_argument("--native", type=Path, required=True)
    parser.add_argument("--shared", type=Path, default=Path("/usr/share/rime-data"))
    parser.add_argument("--lua", type=Path, required=True)
    parser.add_argument("--cache-user", type=Path)
    args = parser.parse_args()
    args.work = args.work.resolve()
    args.work.mkdir(parents=True, exist_ok=False)
    user = args.work / "user"
    stage(user, args.cache_user)
    # 只保留首道及其英文／拆字依赖，防止再次依赖自然码或其他中文主方案。
    schemas = {"double_pinyin_shoudao", "melt_eng_shoudao", "melt_eng",
               "radical_pinyin_shoudao", "radical_pinyin"}
    for source in user.glob("*.schema.yaml"):
        if source.name.removesuffix(".schema.yaml") not in schemas:
            source.unlink()
    (user / "default.custom.yaml").write_text(
        "patch:\n  schema_list:\n    - schema: double_pinyin_shoudao\n", encoding="utf-8")
    # 共享目录也去除方案和编译产物，避免已安装的配置掩盖缺失依赖。
    shared = args.work / "shared"
    shutil.copytree(args.shared, shared, ignore=shutil.ignore_patterns("*.schema.yaml", "build"))
    args.shared = shared
    transcript = []
    report = {"syllables": {}, "samples": []}
    probe = Probe(args, user, transcript)
    try:
        assert probe.send("schema:double_pinyin_shoudao")["ok"]
        for option in ("ascii_mode", "emoji", "traditionalization"):
            probe.send(f"option:{option}:0")
        report["initials"] = check_initials(probe, "double_pinyin_shoudao")
        representatives = {}
        for line in (ROOT / "cn_dicts/8105.dict.yaml").read_text().splitlines():
            fields = line.split("\t")
            if len(fields) >= 3 and len(fields[0]) == 1 and fields[1] not in ("m", "n", "ng", "hm", "hng"):
                representatives.setdefault(fields[1], fields[0])
        preedit_errors = []
        for syllable, word in sorted(representatives.items()):
            code = encode(syllable)
            assert len(code) == 2, (syllable, code)
            sample = lookup(probe, code, word)
            probe.send("clear:")
            state = probe.send("keys:" + code)
            # 如 dk 同时对应 dia/den，固定预编辑规则显示其中一种合法读音。
            expected = {s for s in representatives if encode(s) == code}
            if state["preedit"] not in expected:
                preedit_errors.append((syllable, code, sorted(expected), state))
            report["syllables"][syllable] = sample
        assert not preedit_errors, preedit_errors
        for code, word in [
            ("nihd", "你好"), ("vhgowkzi", "中国文字"),
            ("ju", "句"), ("jv", "句"), ("qu", "去"), ("qv", "去"),
            ("hello", "hello"), ("world", "world"), ("windowsei", "Windows 10"),
            ("Cjkjk", "C++"), ("Cjg", "C#"),
            ("ljbuff", "蓝Buff"), ("ldbaby", "老Baby"),
            ("lambdayjst", "lambda演算"), ("wmefsuByi", "维生素B1"),
            ("uUevevev", "淼"), ("uUnvzi", "好"), ("uUriay", "昂"),
            ("hu`ev", "湖"), ("U62fc", "拼"), ("cC1+2*3", "7"),
            ("eiei", "试试"),
        ]:
            report["samples"].append(lookup(probe, code, word))
        for code in ("uhelp", "time", "date", "lunar", "uuid", "uvv", "Vhelp"):
            probe.send("clear:")
            state = probe.send("keys:" + code)
            assert state["candidates"], (code, state)
            report["samples"].append({"input": code, "candidates": state["candidates"]})
        # 独立配置保留直接翻页绑定；实际候选翻页也必须能工作。
        probe.send("clear:")
        first = probe.send("keys:ei")
        second = probe.send("key:61 0")  # =
        assert second["candidates"] and second["candidates"] != first["candidates"]
        assert probe.send("key:45 0")["candidates"] == first["candidates"]  # -
        probe.send("clear:")
        probe.send("option:traditionalization:1")
        report["samples"].append(lookup(probe, "vhgo", "中國"))
        report["passed"] = True
    finally:
        probe.close()
        (args.work / "transcript.json").write_text(json.dumps(transcript, ensure_ascii=False, indent=2) + "\n")
        (args.work / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"passed": report["passed"], "syllables": len(report["syllables"]),
                      "samples": len(report["samples"]), "report": str(args.work / "report.json")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
