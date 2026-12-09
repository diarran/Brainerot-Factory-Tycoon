#!/usr/bin/env python3
"""Construit BrainrotFactory.rbxlx (fichier Roblox Studio) à partir du dossier src/.

Même résultat que `rojo build`, sans avoir besoin d'installer Rojo :
    python3 tools/build_place.py            -> build/BrainrotFactory.rbxlx
Ensuite : double-clic sur le fichier .rbxlx pour l'ouvrir dans Roblox Studio.

Règles (identiques à Rojo) :
  dossier            -> Folder
  X.luau / X.lua     -> ModuleScript
  X.server.luau      -> Script
  X.client.luau      -> LocalScript
  X.json             -> ModuleScript qui renvoie la table
  init.server.luau   -> le dossier devient un Script (ses fichiers sont ses enfants)
"""
import json
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_ref = 0


def ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:06d}"


def lua_value(v, indent=0):
    pad = "\t" * (indent + 1)
    end = "\t" * indent
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, list):
        if all(not isinstance(x, (dict, list)) for x in v):
            return "{ " + ", ".join(lua_value(x) for x in v) + " }"
        return "{\n" + "".join(f"{pad}{lua_value(x, indent + 1)},\n" for x in v) + end + "}"
    if isinstance(v, dict):
        items = []
        for k, x in v.items():
            if x is None:
                continue
            key = k if k.isidentifier() else f"[{json.dumps(k)}]"
            items.append(f"{pad}{key} = {lua_value(x, indent + 1)},\n")
        return "{\n" + "".join(items) + end + "}"
    raise TypeError(type(v))


def script_item(cls, name, source, children=""):
    if "]]>" in source:
        raise ValueError(f"{name}: ']]>' interdit dans le code")
    return (
        f'<Item class="{cls}" referent="{ref()}"><Properties>'
        f'<string name="Name">{escape(name)}</string>'
        f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
        f"</Properties>{children}</Item>"
    )


def file_item(path):
    base = os.path.basename(path)
    with open(path, encoding="utf-8") as f:
        text = f.read()
    for suffix, cls in ((".server.luau", "Script"), (".server.lua", "Script"),
                        (".client.luau", "LocalScript"), (".client.lua", "LocalScript"),
                        (".luau", "ModuleScript"), (".lua", "ModuleScript")):
        if base.endswith(suffix):
            return script_item(cls, base[: -len(suffix)], text)
    if base.endswith(".json"):
        src = "-- Généré automatiquement depuis " + base + " (ne pas modifier ici)\nreturn " + lua_value(json.loads(text)) + "\n"
        return script_item("ModuleScript", base[:-5], src)
    return ""


def dir_item(path, name):
    entries = sorted(os.listdir(path))
    init = next((e for e in entries if e.startswith("init.")), None)
    children = "".join(
        dir_item(os.path.join(path, e), e) if os.path.isdir(os.path.join(path, e)) else file_item(os.path.join(path, e))
        for e in entries if e != init
    )
    if init:
        cls = "Script" if ".server." in init else "LocalScript" if ".client." in init else "ModuleScript"
        with open(os.path.join(path, init), encoding="utf-8") as f:
            return script_item(cls, name, f.read(), children)
    return f'<Item class="Folder" referent="{ref()}"><Properties><string name="Name">{escape(name)}</string></Properties>{children}</Item>'


def node(name, spec):
    if "$path" in spec:
        p = os.path.join(ROOT, spec["$path"])
        return dir_item(p, name) if os.path.isdir(p) else file_item(p)
    cls = spec.get("$className", name)
    children = "".join(node(k, v) for k, v in spec.items() if not k.startswith("$"))
    return f'<Item class="{cls}" referent="{ref()}"><Properties><string name="Name">{escape(name)}</string></Properties>{children}</Item>'


def main():
    with open(os.path.join(ROOT, "default.project.json"), encoding="utf-8") as f:
        project = json.load(f)
    tree = project["tree"]
    body = "".join(node(k, v) for k, v in tree.items() if not k.startswith("$"))
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        + body + "</roblox>\n"
    )
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "BrainrotFactory.rbxlx")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        f.write(xml)
    print("OK ->", out)


if __name__ == "__main__":
    main()
