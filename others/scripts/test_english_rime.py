#!/usr/bin/env python3
"""Deploy the English dictionaries in a NEW isolated Rime directory and query them.

Uses the repository's real C API probe; no active user data or mocked engine.
An optional cache supplies Chinese binaries only; English is always rebuilt.
"""
import argparse
import json
from pathlib import Path

from rime_test_helpers import Probe, SCHEMAS, stage


def check_initials(probe, schema):
    """Catch complete Latin syllables suppressing Chinese initials on a cold start."""
    result = {}
    for code in "abcdefghijklmnopqrstuvwxyz":
        probe.send("clear:")
        state = probe.send("keys:" + code)
        candidates = state["candidates"]
        result[code] = candidates
        if schema == "lince" and code == "v":
            continue  # Full pinyin reserves v for symbols.
        assert candidates and "\u3400" <= candidates[0][0] <= "\u9fff", (schema, code, state)
        if code == "l":
            assert {"来", "了"}.issubset(candidates), (schema, state)
    probe.send("clear:")
    return result


def lookup(probe, code, expected):
    probe.send("clear:")
    state = probe.send("keys:" + code)
    offset = 0
    seen = set()
    for page in range(40):
        candidates = state["candidates"]
        if expected in candidates:
            index = offset + candidates.index(expected)
            result = probe.send("select:" + str(index))
            assert result["ok"] and result["commit"] == expected, result
            return {"input": code, "commit": expected, "page": page, "index": index}
        signature = tuple(candidates)
        if not candidates or signature in seen:
            break
        seen.add(signature)
        offset += len(candidates)
        state = probe.send("key:65366 0")  # Page_Down through the native selector.
    raise AssertionError((code, expected, state))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True, help="must not already exist")
    parser.add_argument("--native", type=Path, required=True, help="directory with rime_probe")
    parser.add_argument("--shared", type=Path, default=Path("/usr/share/rime-data"))
    parser.add_argument("--lua", type=Path, required=True)
    parser.add_argument("--cache-user", type=Path)
    args = parser.parse_args()
    args.work = args.work.resolve()
    args.work.mkdir(parents=True, exist_ok=False)
    user = args.work / "user"
    stage(user, args.cache_user)
    for pattern in ("melt_eng.*", "en.*", "scowl.*", "en_dicts/*", "en_dicts_en*"):
        for path in (user / "build").glob(pattern):
            if path.is_file():
                path.unlink()
    schemas = ["melt_eng", *SCHEMAS]
    (user / "default.custom.yaml").write_text("patch:\n  schema_list:\n" +
        "".join(f"    - schema: {schema}\n" for schema in schemas), encoding="utf-8")
    transcript = []
    report = {"schemas": {}, "initials": {}, "english_cache_reused": False}
    probe = Probe(args, user, transcript)
    try:
        for schema in schemas:
            assert probe.send("schema:" + schema)["ok"], schema
            for option in ("ascii_mode", "emoji", "traditionalization"):
                probe.send(f"option:{option}:0")
            if schema in SCHEMAS:
                report["initials"][schema] = check_initials(probe, schema)
            samples = [("hello", "hello"), ("world", "world"), ("rime", "rime"),
                       ("rime", "rime-ice"), ("rime", "rime-lince"),
                       ("rimelince", "rime-lince"),
                       ("English", "English"), ("english", "English"),
                       ("ENGLISH", "English" if schema == "melt_eng" else "ENGLISH"),
                       ("Christmas", "Christmas"),
                       ("christmas", "Christmas"), ("cant", "can't"),
                       ("dont", "don't"), ("Im", "I'm"),
                       ("github", "GitHub"), ("freecad", "FreeCAD"),
                       ("obsstudio", "OBS Studio"), ("iphone", "iPhone")]
            if schema in SCHEMAS:
                samples.append((SCHEMAS[schema], "你好"))
                # Exact mixed codes must remain usable after fixing short prefixes.
                samples.extend([
                    ("lanbuff" if schema == "lince" else "ljbuff", "蓝Buff"),
                    ("laobaby" if schema == "lince" else
                     "lkbaby" if schema == "double_pinyin" else
                     "ldbaby" if schema == "double_pinyin_shoudao" else "lcbaby", "老Baby"),
                    ("lambdayansuan" if schema == "lince" else
                     "lambdayjst" if schema == "double_pinyin_shoudao" else "lambdayjsr", "lambda演算"),
                    ("weishengsuByi" if schema == "lince" else
                     "wzugsuByi" if schema == "double_pinyin" else
                     "wmefsuByi" if schema == "double_pinyin_shoudao" else "wwugsuByi", "维生素B1"),
                ])
            report["schemas"][schema] = [lookup(probe, code, word) for code, word in samples]
            # These overlapping supplemental entries intentionally have weights 2/1.
            # Main-dictionary weight 100 must not override their established order.
            for code, first, second in [("hell", "hell", "he'll"),
                                        ("shell", "shell", "she'll"),
                                        ("well", "well", "we'll")]:
                a, b = lookup(probe, code, first), lookup(probe, code, second)
                assert a["index"] < b["index"], (schema, a, b)
                report["schemas"][schema].extend([a, b])
            if schema in SCHEMAS:
                probe.send("option:emoji:1")
                report["schemas"][schema].extend(
                    lookup(probe, "rime", word)
                    for word in ("rime", "㞢", "rime-ice", "rime-lince"))
                probe.send("option:emoji:0")
            for sample in report["schemas"][schema]:
                if sample["input"] == "rime":
                    assert sample["page"] == 0, (schema, sample)
        report["compiled_english_bytes"] = {
            path.name: path.stat().st_size for path in sorted((user / "build").glob("melt_eng.*.bin"))}
        report["passed"] = True
    finally:
        probe.close()
        (args.work / "transcript.json").write_text(
            json.dumps(transcript, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        (args.work / "report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"passed": report["passed"], "schemas": len(report["schemas"]),
                      "commits_checked": sum(map(len, report["schemas"].values())),
                      "report": str(args.work / "report.json")}, ensure_ascii=False))


if __name__ == "__main__":
    main()
