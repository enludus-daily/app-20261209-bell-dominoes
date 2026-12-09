"""App/Sources の日本語の文字（Text・Label・Button などのキー）を集め、Localizable.xcstrings を作る。
英語の抜けがあれば exit 1。 python3 scripts/strings.py [--write]"""
import json, re, sys, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
from strings_en import EN, STRING_ARGS

def keys():
    found = set()
    for f in sorted((root / "App/Sources").glob("*.swift")):
        for line in f.read_text().splitlines():
            code = line.split("//")[0] if '"' not in line.split("//")[0][-1:] else line
            for m in re.finditer(r'"((?:[^"\\]|\\\(.*?\)|\\.)*)"', code):
                s = m.group(1)
                if not re.search(r'[぀-ヿ一-鿿]', s):
                    continue
                def rep(mm):
                    return "%@" if mm.group(1).strip() in STRING_ARGS else "%lld"
                found.add(re.sub(r'\\\((.*?)\)', rep, s).replace('\\n', '\n'))
    return found

ks = keys()
missing = sorted(k for k in ks if k not in EN)
if missing:
    print("英語がない:"); [print(" ", repr(k)) for k in missing]
out = {"sourceLanguage": "ja", "strings": {}, "version": "1.0"}
for k in sorted(ks):
    if k in EN:
        out["strings"][k] = {"localizations": {"en": {"stringUnit": {"state": "translated", "value": EN[k]}}}}
if "--write" in sys.argv:
    (root / "App/Resources/Localizable.xcstrings").write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n")
    print("wrote", len(out["strings"]))
sys.exit(1 if missing else 0)
