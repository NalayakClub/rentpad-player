"""Writes the preview's key list from the app's own tables, so the preview always shows the real keys."""
import json, re
from pathlib import Path
root = Path(__file__).resolve().parents[2]
prof = (root / "gui/src/kbmprofile.cpp").read_text(encoding="utf-8")
rp = (root / "gui/src/rentpad.cpp").read_text(encoding="utf-8")
texts = re.findall(r'R"INI\((.*?)\)INI"', prof, re.S)
actions = re.findall(r'\{ "(\w+)", "([^"]*)", "([^"]*)", "([^"]*)" \}', rp)
gta = {m[0]: m[1:] for m in re.findall(r'\{ "(\w+)", \{ "([^"]*)", "([^"]*)", "([^"]*)" \} \}', rp)}
names = dict(re.findall(r'\{ QStringLiteral\("(\w+)"\), QStringLiteral\("([^"]*)"\) \}', rp))
def keys(text, is_gta):
    out = []
    for n, section in enumerate(["bindings", "driving", "flying"]):
        m = re.search(r"^\[%s\]\n(.*?)(?=^\[|\Z)" % section, text, re.S | re.M)
        if not m: continue
        binds = {k: [v.strip() for v in vs.split(",") if v.strip()] for k, vs in re.findall(r"^(\w+) = (.*)$", m[1], re.M)}
        used = [i for v in binds.values() for i in v]
        assert len(used) == len(set(used)), (section, [i for i in used if used.count(i) > 1])
        for a, label, pad, group in actions:
            if a == "flying_keys" and not is_gta: continue
            if is_gta and gta.get(a, ("",) * 3)[n]: label = gta[a][n]
            if (n, a) in ((1, "driving_keys"), (2, "flying_keys")): label = "Back to walking keys"
            assert a in binds, (section, a, "has no key")
            out.append({"set": n, "action": a, "label": label, "pad": pad, "group": group, "inputs": [names.get(i.lower(), i) for i in binds[a]]})
        assert set(binds) <= {a[0] for a in actions}, set(binds) - {a[0] for a in actions}
    return out
data = {str(g).lower(): keys(texts[g], g) for g in (0, 1)}
(Path(__file__).parent / "mock/rentpad/player/Keys.js").write_text(".pragma library\nvar data = " + json.dumps(data, ensure_ascii=False) + "\nfunction make(gta) { return data[gta ? 1 : 0]; }\n", encoding="utf-8")
print({k: len(v) for k, v in data.items()})
