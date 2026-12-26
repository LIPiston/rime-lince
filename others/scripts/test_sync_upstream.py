"""用独立 Git 仓库验证同步边界、失败恢复和原始提交历史。"""

import contextlib
import io
import subprocess
import tempfile
import unittest
from pathlib import Path

import sync_upstream


class UpstreamSyncTests(unittest.TestCase):
    def setUp(self):
        self.workspace = tempfile.TemporaryDirectory(prefix="rime-upstream-test-")
        self.addCleanup(self.workspace.cleanup)
        self.root = Path(self.workspace.name) / "repo"
        self.root.mkdir()
        self.report = self.root.parent / "report.md"
        self.git("init", "-b", "main")
        self.git("config", "user.name", "Local Maintainer")
        self.git("config", "user.email", "local@example.invalid")
        self.git("config", "commit.gpgSign", "false")
        self.data = "cn_dicts/base.dict.yaml"
        self.original = '---\nname: base\nversion: "1"\n...\n原词\tyuan ci\t100\n'
        self.write(self.data, self.original)
        self.write("cn_dicts/others.dict.yaml", self.original.replace("name: base", "name: others"))
        for path in sync_upstream.RETIRED_FILES:
            self.write(path, "上游旧材料\n")
        self.write("rime_ice.schema.yaml", "schema: upstream\n")
        self.commit("initial")
        self.git("branch", "upstream")
        for path in sync_upstream.RETIRED_FILES:
            self.git("rm", "--", path)
        self.write("lince.schema.yaml", "schema: lince\n")
        self.commit("local layout")
        self.start = self.git("rev-parse", "HEAD")

    def git(self, *args, check=True):
        result = subprocess.run(
            ["git", *args], cwd=self.root, capture_output=True, text=True, check=check,
        )
        return result.stdout.strip()

    def write(self, path, text):
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")

    def commit(self, message):
        self.git("add", "-A")
        self.git("commit", "-m", message)

    def upstream(self, changes):
        self.git("switch", "upstream")
        for path, text in changes.items():
            if text is None:
                (self.root / path).unlink()
            else:
                self.write(path, text)
        self.git("add", "-A")
        self.git("-c", "user.name=Upstream Author", "-c", "user.email=upstream@example.invalid",
                 "commit", "-m", "dict(cn): 上游更新")
        target = self.git("rev-parse", "HEAD")
        self.git("switch", "main")
        return target

    def sync(self):
        with contextlib.redirect_stdout(io.StringIO()):
            sync_upstream.synchronize(self.root, "upstream", self.report)

    def assert_stopped_cleanly(self):
        self.assertEqual(self.git("rev-parse", "HEAD"), self.start)
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assertEqual(self.git("rev-parse", "--verify", "MERGE_HEAD", check=False), "")
        self.assertIn(sync_upstream.GUIDE, self.report.read_text())

    def test_merge_preserves_original_sha_author_and_local_layout(self):
        target = self.upstream({
            self.data: self.original + "新词\txin ci\t100\n",
            **{path: "上游新材料\n" for path in sync_upstream.RETIRED_FILES},
        })
        original_object = self.git("cat-file", "commit", target)
        self.sync()
        self.assertEqual(self.git("show", "-s", "--format=%P", "HEAD"), f"{self.start} {target}")
        self.assertEqual(self.git("cat-file", "commit", target), original_object)
        self.assertEqual(self.git("merge-base", "HEAD", target), target)
        self.assertEqual(self.git("show", "-s", "--format=%an", target), "Upstream Author")
        self.assertEqual(self.git("diff", "--name-only", self.start, "HEAD"), self.data)
        self.assertEqual((self.root / "lince.schema.yaml").read_text(), "schema: lince\n")
        for path in sync_upstream.RETIRED_FILES:
            self.assertFalse((self.root / path).exists())
        self.assertIn(target, self.report.read_text())
        self.assertIn("维持删除", self.report.read_text())

    def test_unknown_scheme_lua_and_new_build_files_block_even_without_conflict(self):
        for path in ("rime_ice.schema.yaml", "lua/new.lua", "others/script/new.go", "new.txt"):
            with self.subTest(path=path):
                self.upstream({path: "上游功能变化\n"})
                with self.assertRaises(sync_upstream.SyncError):
                    self.sync()
                self.assert_stopped_cleanly()
                self.assertIn(path, self.report.read_text())

    def test_disjoint_local_dictionary_customization_blocks(self):
        self.write(self.data, self.original + "本地词\tben di ci\t100\n")
        self.commit("local data customization")
        self.start = self.git("rev-parse", "HEAD")
        self.upstream({self.data: self.original.replace('version: "1"', 'version: "2"')})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertIn("本地数据有定制", self.report.read_text())

    def test_english_main_dictionary_always_requires_manual_review(self):
        # Even a new file with no merge conflict cannot silently restore Google/melt.
        path = "en_dicts/en.dict.yaml"
        self.upstream({path: "---\nname: en\n...\nlegacy\tlegacy\n"})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertFalse((self.root / path).exists())
        self.assertIn(path, self.report.read_text())

    def test_scowl_dictionary_is_preserved_when_upstream_changes_english(self):
        path = "en_dicts/en.dict.yaml"
        self.git("switch", "upstream")
        self.write(path, "---\nname: en\n...\nlegacy\tlegacy\n")
        self.commit("shared legacy English")
        self.git("switch", "main")
        self.git("merge", "--no-edit", "upstream")
        scowl_path = "en_dicts/scowl.dict.yaml"
        scowl = "---\nname: scowl\n...\nSCOWL\tSCOWL\t100\n"
        self.git("rm", path)
        self.write(scowl_path, scowl)
        self.commit("replace with pinned SCOWL")
        self.start = self.git("rev-parse", "HEAD")
        self.upstream({path: "---\nname: en\n...\nlegacy\tlegacy\nrestored\trestored\n"})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertFalse((self.root / path).exists())
        self.assertEqual((self.root / scowl_path).read_text(), scowl)

    def test_upstream_cannot_override_the_new_scowl_dictionary(self):
        path = "en_dicts/scowl.dict.yaml"
        self.upstream({path: "unapproved replacement\n"})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertFalse((self.root / path).exists())

    def stage_shoudao(self):
        self.git("switch", "upstream")
        self.write("cn_dicts/8105.dict.yaml", '---\nname: 8105\nversion: "1"\n...\n刀\tdao\t100\n')
        self.write("en_dicts/cn_en.txt", "A刀\tAdao\n")
        self.write("en_dicts/cn_en_double_pinyin.txt", "A刀\tAdk\n")
        self.commit("add mixed source baseline")
        self.git("switch", "main")
        self.git("merge", "--no-edit", "upstream")
        self.write(sync_upstream.SHOUDAO_TABLE, sync_upstream.build_shoudao_mixed(self.root))
        self.commit("add derived shoudao table")
        self.start = self.git("rev-parse", "HEAD")

    def test_mixed_source_updates_rebuild_only_the_shoudao_encoding(self):
        self.stage_shoudao()
        target = self.upstream({
            "en_dicts/cn_en.txt": "A刀\tAdao\nB刀\tBdao\n",
            "en_dicts/cn_en_double_pinyin.txt": "A刀\tAdk\nB刀\tBdk\n",
        })
        self.sync()
        self.assertEqual(self.git("merge-base", "HEAD", target), target)
        self.assertEqual((self.root / sync_upstream.SHOUDAO_TABLE).read_text(),
                         sync_upstream.build_shoudao_mixed(self.root))
        self.assertIn("A刀\tAdd\nB刀\tBdd\n", (self.root / sync_upstream.SHOUDAO_TABLE).read_text())
        self.assertIn("派生：", self.git("show", "-s", "--format=%B", "HEAD"))
        for path in ("en_dicts/cn_en.txt", "en_dicts/cn_en_double_pinyin.txt"):
            self.assertEqual((self.root / path).read_text(), self.git("show", f"{target}:{path}") + "\n")

    def test_unalignable_mixed_sources_abort_the_entire_merge(self):
        self.stage_shoudao()
        original = (self.root / sync_upstream.SHOUDAO_TABLE).read_text()
        self.upstream({"en_dicts/cn_en.txt": "A刀\tAdao\nB刀\tBdao\n"})
        with self.assertRaises(ValueError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertEqual((self.root / sync_upstream.SHOUDAO_TABLE).read_text(), original)

    def test_upstream_cannot_override_the_shoudao_derivative(self):
        self.stage_shoudao()
        original = (self.root / sync_upstream.SHOUDAO_TABLE).read_text()
        self.upstream({sync_upstream.SHOUDAO_TABLE: "unapproved encoding\n"})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertEqual((self.root / sync_upstream.SHOUDAO_TABLE).read_text(), original)

    def test_malformed_mixed_row_aborts_without_leaving_a_merge(self):
        self.stage_shoudao()
        self.upstream({"en_dicts/cn_en.txt": "A刀\n"})
        with self.assertRaises(ValueError):
            self.sync()
        self.assert_stopped_cleanly()

    def test_dictionary_deletion_blocks(self):
        self.upstream({self.data: None})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()

    def test_existing_others_format_allows_automatic_readings(self):
        path = "cn_dicts/others.dict.yaml"
        target = self.upstream({path: self.original.replace("name: base", "name: others") + "两个火\n两个厶\tliang ge si\n"})
        self.sync()
        self.assertEqual(self.git("merge-base", "HEAD", target), target)
        self.assertIn("3 条", self.report.read_text())

    def test_dictionary_rename_blocks_both_paths(self):
        self.upstream({self.data: None, "cn_dicts/renamed.dict.yaml": self.original})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertIn(self.data, self.report.read_text())
        self.assertIn("cn_dicts/renamed.dict.yaml", self.report.read_text())

    def test_new_allowlisted_file_still_needs_manual_reference_check(self):
        self.upstream({"cn_dicts/ext.dict.yaml": self.original})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()

    def test_retired_file_reintroduced_locally_is_no_longer_auto_deleted(self):
        path = "cn_dicts/tencent.dict.yaml"
        self.write(path, "本地决定启用\n")
        self.commit("enable tencent manually")
        self.start = self.git("rev-parse", "HEAD")
        self.upstream({path: "上游更新\n"})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertEqual((self.root / path).read_text(), "本地决定启用\n")

    def test_retired_shuangpin_tables_stay_deleted_when_upstream_changes_them(self):
        paths = (
            "en_dicts/cn_en_abc.txt",
            "en_dicts/cn_en_jiajia.txt",
            "en_dicts/cn_en_mspy.txt",
            "en_dicts/cn_en_sogou.txt",
            "en_dicts/cn_en_ziguang.txt",
        )
        target = self.upstream({path: "上游更新的双拼码表\n" for path in paths})
        self.sync()
        self.assertEqual(self.git("merge-base", "HEAD", target), target)
        for path in paths:
            self.assertFalse((self.root / path).exists())
            self.assertIn(sync_upstream.RETIRED_FILES[path], self.report.read_text())

    def test_only_excluded_changes_still_create_same_tree_merge(self):
        target = self.upstream({"others/script/rime/错别字.txt": "新检查材料\n"})
        self.sync()
        self.assertNotEqual(self.git("rev-parse", "HEAD"), self.start)
        self.assertEqual(self.git("rev-parse", "HEAD^{tree}"), self.git("rev-parse", f"{self.start}^{{tree}}"))
        self.assertEqual(self.git("show", "-s", "--format=%P", "HEAD"), f"{self.start} {target}")

    def test_similar_cpd_is_never_treated_as_renamed_tencent(self):
        # 单独构造足以触发 Git 默认改名检测的跨来源词库，模拟真实 CPD 去重后的结果。
        self.git("switch", "upstream")
        tencent = "cn_dicts/tencent.dict.yaml"
        body = "".join(f"共有词{i}\tgong you ci\t100\n" for i in range(100))
        self.write(tencent, body)
        self.commit("shared source")
        self.git("branch", "rename-baseline")
        self.write(tencent, body.replace("共有词50\t", "上游词50\t"))
        self.commit("upstream tencent update")
        target = self.git("rev-parse", "HEAD")
        self.git("switch", "-C", "main", "rename-baseline")
        self.git("rm", tencent)
        cpd = "cn_dicts/cpd.dict.yaml"
        local_body = body.replace("共有词50\t", "本地词50\t")
        self.write(cpd, local_body)
        self.commit("independent cpd replaces excluded source")
        self.start = self.git("rev-parse", "HEAD")
        # 先确认默认合并确实误认 CPD 是腾讯文件的改名，测试才具有区分力。
        self.git("-c", "merge.renames=true", "merge", "--no-ff", "--no-commit", target, check=False)
        self.assertIn(cpd, self.git("diff", "--name-only", "--diff-filter=U"))
        self.git("merge", "--abort")
        self.sync()
        self.assertEqual(self.git("merge-base", "HEAD", target), target)
        self.assertEqual((self.root / cpd).read_text(), local_body)
        self.assertFalse((self.root / tencent).exists())

    def test_already_integrated_target_does_not_create_commit(self):
        self.sync()
        self.assert_stopped_cleanly()
        self.assertIn("无需同步", self.report.read_text())

    def test_identical_content_applied_locally_still_records_upstream_ancestry(self):
        body = self.original + "新词\txin ci\t100\n"
        target = self.upstream({self.data: body})
        self.write(self.data, body)
        self.commit("apply data independently")
        self.start = self.git("rev-parse", "HEAD")
        self.sync()
        self.assertEqual(self.git("diff", self.start, "HEAD"), "")
        self.assertEqual(self.git("show", "-s", "--format=%P", "HEAD"), f"{self.start} {target}")

    def test_invalid_dictionary_aborts_merge_and_restores_worktree(self):
        self.upstream({self.data: self.original + "坏词\thuai ci\tNaN\n"})
        with self.assertRaises(ValueError):
            self.sync()
        self.assert_stopped_cleanly()
        self.assertEqual((self.root / self.data).read_text(), self.original)
        self.assertIn("已取消", self.report.read_text())

    def test_whitespace_validation_failure_also_aborts(self):
        self.upstream({self.data: self.original + "词\tci\t100 \n"})
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assert_stopped_cleanly()

    def test_dirty_worktree_is_preserved(self):
        self.write(self.data, "尚未保存的改动\n")
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assertEqual(self.git("rev-parse", "HEAD"), self.start)
        self.assertEqual((self.root / self.data).read_text(), "尚未保存的改动\n")

    def test_preexisting_merge_is_not_aborted(self):
        self.upstream({self.data: self.original + "新词\txin ci\t100\n"})
        self.git("merge", "--no-ff", "--no-commit", "upstream")
        pending = self.git("rev-parse", "MERGE_HEAD")
        with self.assertRaises(sync_upstream.SyncError):
            self.sync()
        self.assertEqual(self.git("rev-parse", "MERGE_HEAD"), pending)


if __name__ == "__main__":
    unittest.main()
