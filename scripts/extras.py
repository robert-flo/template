#!/usr/bin/env python3
"""Expande los extras de proyecto.yml contra los archivos versionados.

Un extra es un archivo literal o un patrón glob (``*``, ``?``, ``[..]``) estilo
fnmatch: ``*`` también cruza ``/``, así que ``docs/*`` cubre todo docs/.
Imprime un archivo por línea, sin repetir, o sale con 1 explicando el problema.
"""
import fnmatch
import pathlib
import subprocess
import sys

import yaml

# Archivos que manda pj-template: el hijo no puede declararlos como propios.
RESERVADOS = {
    ".github/workflows/pj-template.yml",
    ".gitignore",
    "AGENTS.md",
    "Makefile",
    "README.md",
    "pj",
    "proyecto.yml",
}


# Zonas propias que todo hijo puede versionar sin declararlas en extras:
# (match opcional: si no hay archivos en la zona, no es error; nunca incluye RESERVADOS).
ZONAS_HIJO = (
    "CLAUDE.md",
    "*.code-workspace",
    "docs/*",
    "issues/*",
    "research/*",
)


def main():
    args = sys.argv[1:]
    con_zonas = "--con-zonas" in args
    posicionales = [a for a in args if a != "--con-zonas"]
    ruta = pathlib.Path(posicionales[0] if posicionales else "proyecto.yml")
    doc = yaml.safe_load(ruta.read_text()) or {}
    raw = doc.get("extras") or []
    tracked = subprocess.check_output(["git", "ls-files"], text=True).splitlines()

    vistos, salida = set(), []
    for pat in raw:
        if pat.startswith("/") or ".." in pathlib.PurePosixPath(pat).parts:
            sys.exit(f"extras: {pat!r} sale del repo")
        if pat in RESERVADOS:
            sys.exit(f"extras: {pat!r} es un archivo de pj-template")
        if any(c in pat for c in "*?["):
            match = sorted(f for f in tracked if fnmatch.fnmatchcase(f, pat))
            if not match:
                sys.exit(f"extras: {pat!r} no matchea ningún archivo versionado")
            malos = [f for f in match if f in RESERVADOS]
            if malos:
                sys.exit(f"extras: {pat!r} incluye un archivo de pj-template: {malos[0]}")
        else:
            if pat not in tracked:
                sys.exit(f"extras: {pat!r} no está versionado")
            match = [pat]
        for f in match:
            if f not in vistos:
                vistos.add(f)
                salida.append(f)

    if con_zonas:
        for pat in ZONAS_HIJO:
            match = sorted(
                f for f in tracked
                if fnmatch.fnmatchcase(f, pat) and f not in RESERVADOS
            )
            for f in match:
                if f not in vistos:
                    vistos.add(f)
                    salida.append(f)
    print("\n".join(salida))


if __name__ == "__main__":
    main()
