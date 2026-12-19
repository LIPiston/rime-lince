"""词库去重和分项提交的本地回归测试。"""

import contextlib
import io
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

import update_dicts


class DictionaryUpdateTests(unittest.TestCase):
    def setUp(self):
        self.workspace = tempfile.TemporaryDirectory(prefix="rime-dict-test-")
        self.addCleanup(self.workspace.cleanup)
        self.root = Path(self.workspace.name)
        self.staging = self.root / "staged"
        (self.root / "cn_dicts").mkdir()
        for name in (*update_dicts.DICTIONARIES, "base", "ext"):
            self.dictionary(name, "原词\tyuan ci\t1\n")

    def dictionary(self, name, body):
        path = self.root / "cn_dicts" / f"{name}.dict.yaml"
        path.write_text(
            f'---\nname: {name}\nversion: "2000-01-01"\nsort: by_weight\n...\n{body}',
            encoding="utf-8",
        )
        return path

    def source(self, body):
        path = self.root / "source.txt"
        path.write_text(body, encoding="utf-8")
        return path

    def prepare(self, name, source):
        with contextlib.redirect_stdout(io.StringIO()):
            update_dicts.prepare(name, source, self.staging, self.root)

    def git(self, *args):
        return subprocess.run(
            ["git", *args], cwd=self.root, check=True, capture_output=True, text=True,
        ).stdout.strip()

    def test_cpd_preserves_readings_higher_weights_and_unique_words(self):
        self.dictionary("base", "重重\tchong chong\t100\n高频\tgao pin\t1\n重\tchong\t100\n")
        self.dictionary("ext", "同频\ttong pin\t1\n")
        source = self.source(
            "重重\tchong chong\t1\n重重\tzhong zhong\t1\n"
            "同频\ttong pin\t1\n高频\tgao pin\t2\n"
            "独有词\tdu you ci\t1\n重\tchong\t1\n"
        )
        self.prepare("cpd", source)
        self.assertEqual(list(update_dicts.entries(self.staging / "cpd.dict.yaml")), [
            ("重重", "zhong zhong", "1"), ("高频", "gao pin", "2"),
            ("独有词", "du you ci", "1"), ("重", "chong", "1"),
        ])
        self.assertEqual(json.loads((self.staging / "cpd.json").read_text()), {
            "retained": 4, "removed": 2,
        })

    def test_full_source_restores_words_removed_from_core(self):
        source = self.source("覆盖词\tfu gai ci\t1\n独有词\tdu you ci\t1\n")
        self.dictionary("base", "覆盖词\tfu gai ci\t100\n")
        self.prepare("cpd", source)
        self.assertEqual(len(list(update_dicts.entries(self.staging / "cpd.dict.yaml"))), 1)
        self.dictionary("base", "另一个词\tling yi ge ci\t100\n")
        self.prepare("cpd", source)
        self.assertEqual(len(list(update_dicts.entries(self.staging / "cpd.dict.yaml"))), 2)

    def test_unchanged_entries_ignore_headers_dates_and_clear_stale_updates(self):
        self.prepare("moegirl", self.source("新词\txin ci\n"))
        self.assertTrue((self.staging / "moegirl.json").exists())
        source = self.source(
            '\ufeff# 上游注释\n---\nname: moegirl\nversion: "2099-01-01"\n...\n'
            "\n原词\tyuan ci\t1\n"
        )
        self.prepare("moegirl", source)
        self.assertFalse((self.staging / "moegirl.json").exists())
        self.assertFalse((self.staging / "moegirl.dict.yaml").exists())

    def test_wiki_dictionary_headers_keep_source_scope_and_attribution_limits(self):
        for name, expected in (
            ("moegirl", "示例只说明链接写法，不代表全词库已逐词匹配原页面"),
            ("minecraft-cn", "https://meta.weirdgloop.org/w/Licensing?oldid=1299"),
        ):
            with self.subTest(name=name):
                self.prepare(name, self.source("新词\txin ci\n"))
                header = (self.staging / f"{name}.dict.yaml").read_text(encoding="utf-8").split("...\n", 1)[0]
                self.assertIn(expected, header)
                self.assertIn("非商业自用和免费分享", header)

    def test_weight_and_tied_order_changes_are_real_updates(self):
        self.dictionary("minecraft-cn", "甲词\tjia ci\t100\n乙词\tyi ci\t100\n")
        for body in (
            "甲词\tjia ci\t101\n乙词\tyi ci\t100\n",
            "乙词\tyi ci\t100\n甲词\tjia ci\t100\n",
        ):
            with self.subTest(body=body):
                self.prepare("minecraft-cn", self.source(body))
                self.assertTrue((self.staging / "minecraft-cn.json").exists())

    def test_invalid_downloads_do_not_modify_repository_or_remain_publishable(self):
        before = (self.root / "cn_dicts/moegirl.dict.yaml").read_bytes()
        for body in (
            "", "<html>download error</html>", "不应自动注音\n", "---\nname: broken\n",
            "词\tci\tNaN\n", "词\tci\t-1\n", "词\tci\t100\textra\n",
            "---\ncolumns: [code, text]\n...\nci\t词\n",
        ):
            with self.subTest(body=body):
                self.prepare("moegirl", self.source("待更新\tdai geng xin\n"))
                with self.assertRaises(ValueError):
                    self.prepare("moegirl", self.source(body))
                self.assertFalse((self.staging / "moegirl.json").exists())
                self.assertEqual((self.root / "cn_dicts/moegirl.dict.yaml").read_bytes(), before)

    def test_publish_preserves_rime_ice_files_and_commits_each_updated_dictionary(self):
        for name in ("8105", "41448", "others"):
            self.dictionary(name, "原词\tyuan ci\t100\n原词\tyuan ci\t100\n")
        for relative in ("en_dicts/scowl.dict.yaml", "en_dicts/cn_en.txt", "opencc/emoji.txt"):
            path = self.root / relative
            path.parent.mkdir(exist_ok=True)
            path.write_text("保留的 rime-ice 原始内容\n", encoding="utf-8")
        self.git("init", "-b", "main")
        self.git("config", "user.name", "Dictionary Test")
        self.git("config", "user.email", "dict-test@example.invalid")
        self.git("add", "cn_dicts", "en_dicts", "opencc")
        self.git("commit", "-m", "initial")
        self.dictionary("base", "覆盖词\tfu gai ci\t100\n")
        self.git("add", "cn_dicts/base.dict.yaml")
        self.git("commit", "-m", "core")
        baseline = self.git("rev-parse", "HEAD")
        protected = {
            path: path.read_bytes()
            for directory in ("cn_dicts", "en_dicts", "opencc")
            for path in (self.root / directory).iterdir()
            if path.stem.removesuffix(".dict") not in update_dicts.DICTIONARIES
        }
        sources = {}
        for name in update_dicts.DICTIONARIES:
            source = self.root / f"{name}.source.txt"
            body = "新词\txin ci\t1\n"
            if name == "cpd":
                body += "覆盖词\tfu gai ci\t1\n"
            source.write_text(body, encoding="utf-8")
            sources[name] = source
            self.prepare(name, source)
        update_dicts.publish(self.staging, self.root)
        commits = self.git("rev-list", "--reverse", f"{baseline}..HEAD").splitlines()
        self.assertEqual(len(commits), 3)
        for revision, name in zip(commits, update_dicts.DICTIONARIES):
            with self.subTest(name=name):
                self.assertEqual(self.git("diff-tree", "--no-commit-id", "--name-only", "-r", revision),
                                 f"cn_dicts/{name}.dict.yaml")
                label = update_dicts.DICTIONARIES[name][0]
                spacing = " " if name in ("minecraft-cn", "cpd") else ""
                suffix = "并去重" if name == "cpd" else ""
                self.assertEqual(self.git("show", "-s", "--format=%s", revision),
                                 f"chore(dict(cn)): 更新{spacing}{label}{spacing}词库{suffix}")
        self.assertIn("移除 1 条", self.git("log", "-1", "--format=%b"))
        for path, original in protected.items():
            with self.subTest(protected=path.relative_to(self.root)):
                self.assertEqual(path.read_bytes(), original)
        # 再次从完整来源准备，已发布的内容不能只因生成日期而再次提交。
        for name, source in sources.items():
            self.prepare(name, source)
        update_dicts.publish(self.staging, self.root)
        self.assertEqual(self.git("rev-parse", "HEAD"), commits[-1])
        self.assertEqual(self.git("status", "--porcelain", "--untracked-files=no"), "")


if __name__ == "__main__":
    unittest.main()
