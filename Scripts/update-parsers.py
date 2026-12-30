#!/usr/bin/env python3
"""Copies Tree-sitter and its parsers into Sources/MarkdownRendererTreeSitter.

    Scripts/update-parsers.py                  Downloads the versions in parsers.json and checks that nothing in them changed.
    Scripts/update-parsers.py --accept Swift   Accepts new content after you changed the version of a language, or `runtime`.

Only needed after a change of parsers.json. The copies are a part of the repository, so nobody needs this script to build.

All C symbols get the prefix `markdown_`. An app could otherwise not contain another copy of Tree-sitter, such as the one of
a code editor. The queries in Sources/MarkdownRendererSyntax/Queries are our own files and stay as they are. The tests find out
whether they still match a new parser.
"""

import argparse
import hashlib
import io
import json
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parent.parent
LIST = ROOT / "Scripts" / "parsers.json"
TARGET = ROOT / "Sources" / "MarkdownRendererTreeSitter"
PREFIX = "markdown_"


def download(entry):
    """Returns the files of a release by their path, without the folder that contains all of them."""
    url = f"https://codeload.github.com/{entry['repository']}/tar.gz/refs/tags/{entry['version']}"
    with urllib.request.urlopen(url, timeout=60) as response:
        archive = tarfile.open(fileobj=io.BytesIO(response.read()), mode="r:gz")
    # The files are only read into memory, so paths and links in the archive cannot do any harm.
    return {
        "/".join(PurePosixPath(member.name).parts[1:]): archive.extractfile(member).read()
        for member in archive
        if member.isfile()
    }


def runtime_files(files):
    result = {}
    for path, content in files.items():
        if path.startswith("lib/src/"):
            name = path.removeprefix("lib/src/")
            # lib.c contains all other files. The standard library is only for parsers in the WebAssembly format.
            if name.endswith((".c", ".h")) and name != "lib.c" and not name.startswith("wasm-stdlib/"):
                result[f"Runtime/{name}"] = content
        elif path == "lib/include/tree_sitter/api.h":
            result["include/tree_sitter/api.h"] = content
    result["Licenses/Tree-sitter.txt"] = files["LICENSE"]
    result["Licenses/ICU.txt"] = files["lib/src/unicode/LICENSE"]
    return result


def language_files(entry, files):
    result = {}
    for folder in entry["folders"]:
        for path, content in files.items():
            name = path.removeprefix(folder + "/")
            # Some parsers come in several formats. parser.c is always the current one.
            if name != path and name.endswith((".c", ".h")) and not re.fullmatch(r"parser_abi\d+\.c", name):
                result[f"Languages/{entry['name']}/{name}"] = content
    result[f"Licenses/{entry['name']}.txt"] = files["LICENSE"]
    return result


def apply_fixes(entry, files):
    """Corrects mistakes that are not corrected in a release yet. Each one has a reason and a link in the list."""
    for fix in entry.get("fixes", []):
        path = f"Languages/{entry['name']}/{fix['file']}"
        text = files[path].decode()
        if text.count(fix["find"]) != 1:
            sys.exit(f"{entry['name']} {entry['version']} does not contain this mistake anymore: {fix['reason']} {fix['link']}")
        files[path] = text.replace(fix["find"], fix["replace"]).encode()


def checksum(files):
    digest = hashlib.sha256()
    for path, content in sorted(files.items()):
        digest.update(f"{path}\0{len(content)}\0".encode() + content)
    return digest.hexdigest()


def adapted(path, content):
    """Changes the names of all symbols and includes that do not match the new places of the files, and hides warnings."""
    if not path.endswith((".c", ".h")):
        return content
    text = content.decode()
    # The name of a file is not a symbol, such as the one in `#include "./ts_assert.h"`.
    symbol = r"\btree_sitter_(?=\w)" if path.startswith("Languages/") else r"(?<!/)\bts_(?=\w)"
    text = re.sub(symbol, rf"{PREFIX}\g<0>", text)
    text = text.replace('#include "../../common/', '#include "')
    if path.endswith(".c"):
        text = '#pragma clang diagnostic ignored "-Weverything"\n' + text
    return text.encode()


def umbrella_header(languages):
    functions = "\n".join(f"const TSLanguage *{PREFIX}{function}(void);" for function in languages)
    return f"""// Created by Scripts/update-parsers.py
#ifndef MARKDOWN_RENDERER_TREE_SITTER_H
#define MARKDOWN_RENDERER_TREE_SITTER_H

#include "tree_sitter/api.h"

{functions}

#endif
"""


def language_function(files):
    """Returns the name of the function that provides a language."""
    parser = next(content for path, content in files.items() if path.endswith("/parser.c")).decode()
    return re.search(r"TS_PUBLIC const TSLanguage \*(tree_sitter_\w+)\(void\)", parser).group(1)


def symbols_without_prefix(folder):
    """Compiles everything and returns the names that other code could define as well, by the file that defines them."""
    with tempfile.TemporaryDirectory() as objects:
        sources = sorted(folder.rglob("*.c"))
        processes = [
            subprocess.Popen(
                ["xcrun", "clang", "-O0", "-w", "-DNDEBUG", "-I", folder / "include", "-c", source, "-o", f"{objects}/{index}.o"]
            )
            for index, source in enumerate(sources)
        ]
        if any([process.wait() for process in processes]):
            sys.exit("The files do not compile.")
        result = {}
        for index, source in enumerate(sources):
            command = ["xcrun", "nm", "-gUj", f"{objects}/{index}.o"]
            names = subprocess.run(command, check=True, capture_output=True, text=True).stdout.split()
            # C adds an underscore to every name.
            if names := {name.removeprefix("_") for name in names if not name.startswith("_" + PREFIX)}:
                result[source] = names
    return result


def add_prefix(names, source):
    """Renames symbols that do not follow the naming scheme of Tree-sitter, such as constants of a scanner."""
    prefix = PREFIX + (source.parent.name.lower() + "_" if source.parent.parent.name == "Languages" else "")
    pattern = re.compile(r"\b(" + "|".join(map(re.escape, sorted(names))) + r")\b")
    for file in source.parent.iterdir():
        if file.suffix in (".c", ".h"):
            file.write_text(pattern.sub(rf"{prefix}\1", file.read_text()))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--accept", nargs="*", default=[], metavar="NAME", help="accept new content for these entries")
    accepted = set(parser.parse_args().accept)

    versions = json.loads(LIST.read_text())
    result, functions = {}, []
    for entry in [versions["runtime"], *versions["languages"]]:
        name = entry.get("name", "runtime")
        files = download(entry)
        files = language_files(entry, files) if "name" in entry else runtime_files(files)
        digest = checksum(files)
        if entry["sha256"] != digest:
            if name not in accepted:
                sys.exit(f"{name} {entry['version']} is not the content that was checked before. See --help.")
            entry["sha256"] = digest
        if "name" in entry:
            functions.append(language_function(files))
            apply_fixes(entry, files)
        result |= {path: adapted(path, content) for path, content in files.items()}
    result["include/MarkdownRendererTreeSitter.h"] = umbrella_header(functions).encode()
    result["include/module.modulemap"] = b'module MarkdownRendererTreeSitter {\n    header "MarkdownRendererTreeSitter.h"\n    export *\n}\n'

    with tempfile.TemporaryDirectory(dir=TARGET.parent) as temporary:
        folder = Path(temporary) / TARGET.name
        for path, content in result.items():
            file = folder / path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(content)
        for source, names in symbols_without_prefix(folder).items():
            add_prefix(names, source)
        if remaining := symbols_without_prefix(folder):
            sys.exit(f"These symbols still need a prefix: {remaining}")
        shutil.rmtree(TARGET, ignore_errors=True)
        folder.rename(TARGET)
    LIST.write_text(json.dumps(versions, indent=4) + "\n")


if __name__ == "__main__":
    main()
