"""Shared real-Rime probe and staging helpers for disposable test directories."""
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SCHEMAS = {"lince": "nihao", "double_pinyin": "nihk",
           "double_pinyin_flypy": "nihc", "double_pinyin_shoudao": "nihd"}


class Probe:
    def __init__(self, args, user, transcript):
        self.log = (user / "probe-stderr.log").open("w")
        self.transcript = transcript
        self.process = subprocess.Popen(
            [str(args.native / "rime_probe"), str(args.shared), str(user), str(args.lua)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.log,
            text=True, bufsize=1)

    def send(self, command):
        self.process.stdin.write(command + "\n")
        self.process.stdin.flush()
        line = self.process.stdout.readline()
        if not line:
            raise RuntimeError(f"Rime exited: {self.process.poll()}; see {self.log.name}")
        result = json.loads(line)
        self.transcript.append({"command": command, **result})
        return result

    def close(self):
        self.process.stdin.close()
        try:
            code = self.process.wait(timeout=60)
        finally:
            self.log.close()
        if code:
            raise RuntimeError(f"probe exit {code}")


def stage(user, cache=None):
    """Copy current sources, optionally reusing only compiled dictionary binaries."""
    user.mkdir()
    for pattern in ("*.schema.yaml", "*.dict.yaml", "symbols*.yaml"):
        for source in ROOT.glob(pattern):
            shutil.copy2(source, user / source.name)
    for name in ("default.yaml", "custom_phrase.txt"):
        shutil.copy2(ROOT / name, user / name)
    for name in ("cn_dicts", "en_dicts", "opencc", "lua"):
        shutil.copytree(ROOT / name, user / name)
    if cache and (cache / "build").is_dir():
        (user / "build").mkdir()
        for pattern in ("*.table.bin", "*.reverse.bin", "*.prism.bin"):
            for source in (cache / "build").glob(pattern):
                shutil.copy2(source, user / "build" / source.name)
    (user / "default.custom.yaml").write_text("patch:\n  schema_list:\n" +
        "".join(f"    - schema: {schema}\n" for schema in SCHEMAS), encoding="utf-8")
