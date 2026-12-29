#!/usr/bin/env bash
# Prueba de scripts/extras.py: literales, globs y rechazos. La corre check.sh en pj-template (y CI).
# Imprime ok/FALLA; sale con 1 si algo falla.
set -euo pipefail
T="$(cd "$(dirname "$0")/.." && pwd)"
PY="${PY:-$(bash "$T/scripts/py.sh")}"
fallas=0; ok(){ echo "ok   $*"; }; mal(){ echo "FALLA $*"; fallas=$((fallas+1)); }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cd "$tmp"; git init -q
mkdir -p docs/adr
for f in GLOSSARY.md CLAUDE.md demo.code-workspace docs/adr/0001-a.md docs/agents.md pj Makefile proyecto.yml; do
  printf 'x\n' > "$f"
done
git add -A; git add -f demo.code-workspace   # el gitignore global suele ignorar *.code-workspace
escribe(){ printf 'extras:\n' > proyecto.yml; local e; for e in "$@"; do printf '  - "%s"\n' "$e" >> proyecto.yml; done; }
corre(){ "$PY" "$T/scripts/extras.py" proyecto.yml; }

if [ "$(escribe GLOSSARY.md CLAUDE.md; corre)" = $'GLOSSARY.md\nCLAUDE.md' ]; then
  ok "extras literales"; else mal "extras literales"; fi
if [ "$(escribe 'docs/**' '*.code-workspace'; corre)" = $'docs/adr/0001-a.md\ndocs/agents.md\ndemo.code-workspace' ]; then
  ok "extras con globs"; else mal "extras con globs"; fi
if [ "$(escribe 'docs/*' GLOSSARY.md 'docs/**'; corre)" = $'docs/adr/0001-a.md\ndocs/agents.md\nGLOSSARY.md' ]; then
  ok "sin duplicados entre glob y literal"; else mal "sin duplicados entre glob y literal"; fi

rechaza(){ local d="$1"; shift; escribe "$@"
  if corre >/dev/null 2>&1; then mal "aceptó: $d"; else ok "rechaza: $d"; fi; }
rechaza "glob sin coincidencias" 'nope/**'
rechaza "glob que pisa un archivo de pj-template" '*'
rechaza "literal sin versionar" 'NOEXISTE.md'
rechaza "literal de pj-template" 'pj'
rechaza "ruta con .." '../x'

echo "prueba-extras: casos --con-zonas"
mkdir -p "$tmp/zonas/docs" "$tmp/zonas/issues"
cd "$tmp/zonas"; git init -q
printf 'notas\n' > docs/nota.md
printf 'iss\n' > issues/1.md
printf 'c\n' > CLAUDE.md
printf '{}\n' > demo.code-workspace
printf 'x\n' > pj
printf 'extras: []\n' > proyecto.yml
git add -A; git add -f demo.code-workspace

got="$("$PY" "$T/scripts/extras.py" --con-zonas proyecto.yml)"
esperado=$'CLAUDE.md\ndemo.code-workspace\ndocs/nota.md\nissues/1.md'
if [ "$got" = "$esperado" ]; then
  ok "--con-zonas incluye zonas presentes, ignora research/ vacía y excluye reservados"; else
  echo "  esperado: $(echo $esperado)"; echo "  obtenido: $(echo $got)"
  mal "--con-zonas"; fi

# Sin --con-zonas, extras: [] sigue devolviendo vacío y extras: explícito sigue siendo estricto.
if [ -z "$("$PY" "$T/scripts/extras.py" proyecto.yml)" ]; then
  ok "sin --con-zonas no agrega zonas implícitas"; else mal "sin --con-zonas"; fi
printf 'extras:\n  - "research/*"\n' > proyecto.yml
if "$PY" "$T/scripts/extras.py" --con-zonas proyecto.yml >/dev/null 2>&1; then
  mal "--con-zonas aceptó glob explícito sin coincidencias"; else
  ok "--con-zonas mantiene estricto extras: explícito"; fi

# Zona que contiene un archivo reservado (p.ej. docs/pj) no lo expone si fuera reservado;
# si se agrega un reservado en raíz nunca sale en --con-zonas.
mkdir -p "$tmp/zonas_vacio"; cd "$tmp/zonas_vacio"; git init -q
printf 'extras: []\n' > proyecto.yml; printf 'x\n' > README.md; git add -A
if [ -z "$("$PY" "$T/scripts/extras.py" --con-zonas proyecto.yml)" ]; then
  ok "--con-zonas con todas las zonas vacías no falla ni expone reservados"; else
  mal "--con-zonas zonas vacías"; fi

echo "prueba-extras: $fallas fallas"
[ "$fallas" -eq 0 ]
