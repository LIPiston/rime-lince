"""生成可与 CyIME 内置雾凇拼音共存的方案包。"""

import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "dist/rime-lince-cyime.zip"


def adapt_t9(text):
    """启用 CyIME 内置的九键日期翻译器和过滤器。"""
    # 原生日期翻译器必须排在第一位，过滤器在简繁和 Emoji 转换前读取拼音。
    additions = """\
  joint_decoder: true
  source_budget: 128
  pool_budget: 64
  dictionary_beam: 16
  sentence_beam: 24
  result_budget: 12
  enable_date_translator: true
  enable_abbrev_recall: true
  date_translator:
    date: riqi
    time: sj
    week: xq
    datetime: dt
    timestamp: ts
    lunar: nl
    idx: 2

"""
    for section, content in (
        ("t9", additions),
        ("  translators", "    - t9_date_translator\n"),
        ("  filters", "    - t9_filter\n"),
    ):
        marker = f"\n{section}:\n"
        if text.count(marker) != 1:
            raise ValueError(f"九键方案中找不到唯一的 {section.strip()} 配置段")
        text = text.replace(marker, marker + content)
    return text


def adapt_keyboard(text):
    # CyIME 仅按自定义编码方案的字母表转发大写字母、数字和符号键。
    text, schemes = re.subn(r"(?m)^  input_scheme: (?:double_)?pinyin$", "  input_scheme: external", text)
    text, alphabets = re.subn(r"(?m)^(  alphabet: [a-zA-Z;`]+)$", r"\g<1>0123456789+-*/^%!.(),", text)
    # recognizer 优先处理功能编码，其余数字和运算符仍用于选词和标点。
    processors = "    - speller\n    - punctuator\n    - selector\n"
    if schemes != 1 or alphabets != 1 or text.count(processors) != 1:
        raise ValueError("无法适配 CyIME 的输入类型、拼写字母表或按键处理顺序")
    text = text.replace(processors, "    - selector\n    - lua_processor@*cyime_punct\n    - speller\n    - punctuator\n")
    # 客户端的 default.custom.yaml 将 / 改成顿号；保留猞猁半角斜杠，
    # 也让普通拼音后的 / 与计算器中的除号保持一致。
    text, slashes = re.subn(
        r"(?m)^(    __include: default:/punctuator/half_shape[^\n]*\n)",
        r"\g<1>    '/': '/'\n", text,
    )
    if slashes != 1:
        raise ValueError("无法适配 CyIME 的半角斜杠")
    return text + "\nusage_help:\n  inline_description: true\n"


def adapt_schema(text, modules):
    # t9 会被客户端归并为内置 t9_pinyin，必须使用独立 ID 并显式绑定键盘。
    # 保留 lince 和 lince_14jian。仅重命名资源引用，
    # 不改 melt_eng 翻译器的配置节点或 algebra_double_pinyin 等拼写规则。
    text = re.sub(
        r"(?m)^( +(?:schema_id: |prism: |dictionary: |- ))(double_pinyin\w*|melt_eng|radical_pinyin|t9)\b",
        r"\1lince_\2", text,
    )
    text = text.replace("__include: symbols_", "__include: lince_symbols_")
    text = text.replace("user_dict: en_dicts/", "user_dict: lince_en_dicts/")
    text = text.replace("opencc_config: emoji.json", "opencc_config: lince_emoji.json")

    # Lua 模块改名后仍用原配置节，例如 *lince_date_translator@date_translator。
    def lua_component(match):
        component, module, namespace = match.groups()
        modules.add(module)
        if namespace == "radical_pinyin":
            namespace = "lince_radical_pinyin"
        return f"{component}lince_{module}@{namespace or module}"

    return re.sub(r"(?m)^( +- lua_\w+@\*)(\w+)(?:@(\w+))?", lua_component, text)


def pack(archive):
    def add(name, data):
        archive.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED)

    # CyIME 只从 default.yaml 读取首选方案，客户端管理全局配置和自定义短语。
    add("default.yaml", "schema_list:\n  - schema: lince\n")
    add(
        "xime.custom.yaml",
        "# 将猞猁九键和 14 键绑定到 CyIME 对应键盘；内置绑定由客户端保留。\n"
        "keyboard:\n"
        "  t9:\n"
        "    schemas: [lince_t9]\n"
        "  qwerty_14:\n"
        "    schemas: [pinyin_14jian, double_pinyin_flypy_14jian, lince_14jian]\n",
    )
    for path in (ROOT / "LICENSE", ROOT / "others/docs/Credits.md",
                 ROOT / "others/docs/English-Dictionary.md",
                 ROOT / "others/docs/licenses/Language-Models-NOTICE.md",
                 *sorted(ROOT.glob("others/docs/licenses/*.txt"))):
        data = path.read_bytes()
        if path.name == "Credits.md":
            # English dictionaries live outside lince/ in the CyIME archive.
            data = data.replace(b"](../../en_dicts/", b"](../../../lince_en_dicts/")
        add("lince/" + path.relative_to(ROOT).as_posix(), data)
    modules = {"convert_ar_num_to_zh"}
    schemas = ["lince", "t9", "lince_14jian", "melt_eng", "radical_pinyin"]
    schemas += sorted(p.name.removesuffix(".schema.yaml") for p in ROOT.glob("double_pinyin*.schema.yaml"))
    required = set()
    for schema in schemas:
        name = f"{schema}.schema.yaml"
        text = (ROOT / name).read_text(encoding="utf-8")
        if schema == "lince" or schema.startswith("double_pinyin"):
            text = adapt_keyboard(text)
        if schema == "t9":
            text = adapt_t9(text)
        text = adapt_schema(text, modules)
        if schema not in ("lince", "lince_14jian"):
            name = "lince_" + name
        if schema.startswith("double_pinyin") or schema in ("t9", "lince_14jian"):
            text = text.replace("  name: ", "  name: 猞猁拼音 · ", 1)
        schema_id = re.search(r"(?m)^  schema_id: ([\w-]+)", text)
        if not schema_id or name != f"{schema_id[1]}.schema.yaml":
            raise ValueError(f"{name} 与 schema_id 不匹配")
        for ref in re.findall(r"(?m)^  dictionary: ([\w/-]+)", text):
            required.add(f"{ref}.dict.yaml")
        for ref in re.findall(r"(?m)^  user_dict: (\S+/\S+)", text):
            required.add(f"{ref}.txt")
        add(name, text)

    for schema in ("lince", "melt_eng", "radical_pinyin"):
        name = f"{schema}.dict.yaml"
        header, separator, entries = (ROOT / name).read_bytes().partition(b"\n...")
        if schema != "lince":
            name = "lince_" + name
            header = header.replace(b"\nname: ", b"\nname: lince_", 1)
        header = header.replace(b"- cn_dicts/", b"- lince_cn_dicts/")
        header = header.replace(b"- en_dicts/", b"- lince_en_dicts/")
        for table in re.findall(rb"(?m)^  - ([\w/-]+)", header):
            required.add(table.decode() + ".dict.yaml")
        add(name, header + separator + entries)
    for pattern in ("cn_dicts/*.dict.yaml", "en_dicts/*.dict.yaml", "en_dicts/cn_en*.txt"):
        for path in sorted(ROOT.glob(pattern)):
            add("lince_" + path.relative_to(ROOT).as_posix(), path.read_bytes())

    for module in sorted(modules):
        text = (ROOT / f"lua/{module}.lua").read_text(encoding="utf-8")
        text = text.replace('require("convert_ar_num_to_zh")', 'require("lince_convert_ar_num_to_zh")')
        text = text.replace("lua/lunar.db", "lua/lince_lunar.db")
        add(f"lua/lince_{module}.lua", text)
    add("lua/lince_lunar.db", (ROOT / "lua/lunar.db").read_bytes())
    for name in ("symbols_v.yaml", "symbols_caps_v.yaml"):
        add("lince_" + name, (ROOT / name).read_bytes())
    emoji = (ROOT / "opencc/emoji.json").read_text(encoding="utf-8")
    for name in ("emoji.txt", "others.txt"):
        emoji = emoji.replace(f'"{name}"', f'"lince_{name}"')
        add("opencc/lince_" + name, (ROOT / "opencc" / name).read_bytes())
    add("opencc/lince_emoji.json", emoji)
    missing = required.difference(archive.namelist())
    if missing:
        raise ValueError(f"方案包缺少依赖文件 {sorted(missing)}")


if __name__ == "__main__":
    OUTPUT.parent.mkdir(exist_ok=True)
    with ZipFile(OUTPUT, "w") as archive:
        pack(archive)
    print(OUTPUT)
