"""Prepares the symbol graphs of a build for DocC. Usage: filter-symbols.py <directory> <module>...

Only the graphs of the given modules stay. If a module exports another one, the compiler also writes the symbols of the other
one into its graph. DocC then chooses the module of these symbols at random, so each symbol only stays in the first module that
contains it. Put a module before those that export it.

DocC reads the graphs in the order of their names. If a module extends a type of another one, DocC only adds the new members to
this type if it already knows the graph of the other module. The names therefore get a number, such as
0.MarkdownRendererCore.symbols.json.
"""

import json
import re
import sys
from pathlib import Path


def filter_graphs(directory: Path, modules: list[str]) -> None:
    # The preview uses a directory again, and only modules that were compiled again have a new graph without a number.
    for path in sorted(directory.glob("*.symbols.json")):
        original = path.with_name(re.sub(r"^\d+\.", "", path.name))
        if original == path:
            continue
        if original.exists():
            path.unlink()
        else:
            path.rename(original)

    # Extensions of types from other modules have graphs such as MarkdownRenderer@SwiftUICore.symbols.json.
    graphs = {module: [] for module in modules}
    for path in sorted(directory.glob("*.symbols.json")):
        module = path.name.removesuffix(".symbols.json").split("@")[0]
        if module in graphs:
            graphs[module].append(path)
        else:
            path.unlink()

    symbols = set()
    relationships = set()
    for module, paths in graphs.items():
        if not (directory / f"{module}.symbols.json").exists():
            sys.exit(f"❌ Error: no symbols of {module} in {directory}")

        module_symbols = set()
        module_relationships = set()
        for path in paths:
            graph = json.loads(path.read_text())
            graph["symbols"] = [item for item in graph["symbols"] if symbol_id(item) not in symbols]
            graph["relationships"] = [item for item in graph["relationships"] if relationship_id(item) not in relationships]
            module_symbols.update(map(symbol_id, graph["symbols"]))
            module_relationships.update(map(relationship_id, graph["relationships"]))
            path.write_text(json.dumps(graph))
        symbols |= module_symbols
        relationships |= module_relationships

    for index, module in enumerate(modules):
        path = directory / f"{module}.symbols.json"
        path.rename(path.with_name(f"{index}.{path.name}"))


def symbol_id(symbol: dict) -> str:
    return symbol["identifier"]["precise"]


def relationship_id(relationship: dict) -> tuple[str, str, str]:
    return relationship["kind"], relationship["source"], relationship["target"]


filter_graphs(Path(sys.argv[1]), sys.argv[2:])
