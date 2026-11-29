#!/usr/bin/env bash
set -uo pipefail

cd "$(dirname "$0")/.."

verificaciones=0
fallas=0

reportar() {
  verificaciones=$((verificaciones + 1))
  if [ "$1" -eq 0 ]; then
    echo "OK    $2"
  else
    echo "FALLA $2"
    fallas=$((fallas + 1))
  fi
}

usuario=$(grep -E '^[[:space:]]*USER[[:space:]]+' Dockerfile 2>/dev/null | tail -1 | awk '{print $2}')
if [ -n "$usuario" ] && [ "$usuario" != "root" ] && [ "$usuario" != "0" ]; then
  reportar 0 "Dockerfile declara un usuario no root ($usuario)"
else
  reportar 1 "Dockerfile declara un usuario no root"
fi

# Nombres de variable que indican una credencial. El escaneo es insensible a
# mayusculas, asi que cubre password, DB_PASSWORD, Api_Key, SECRET, etc.
nombres='(password|passwd|secret|api[_-]?key|access[_-]?key|token)'

# Valores que no son credenciales: referencias a variables ("$VAR", ${VAR}),
# marcadores de plantilla (<clave>), cadenas vacias y secretos de GitHub Actions.
marcadores="${nombres}[[:space:]]*=[[:space:]]*([\"']?[\$<]|''|\"\")"

# .env.example si entra al escaneo: es un archivo versionado con valores
# literales. Solo se permiten los dos valores de ejemplo del stack local, que
# son los que docker compose usa para la PostgreSQL y el Grafana de pruebas.
ejemplos_permitidos='^\.env\.example:[0-9]+:(DB_PASSWORD=postgres|GRAFANA_PASSWORD=admin)[[:space:]]*$'

if ! git rev-parse --is-inside-work-tree > /dev/null 2>&1; then
  reportar 1 "Sin credenciales en claro en archivos versionados"
  echo "No se pudo consultar el indice de git"
else
  # -H obliga a grep a imprimir el nombre del archivo: xargs puede entregar un
  # solo archivo en el ultimo lote y sin -H esa linea saldria sin prefijo, con
  # lo que los filtros por ruta de mas abajo dejarian de aplicarse.
  credenciales=$(git ls-files -z \
    | xargs -0 grep -HnIiE "${nombres}[[:space:]]*=[[:space:]]*[^[:space:]]" -- 2>/dev/null \
    | grep -vE '^scripts/auditoria\.sh:' \
    | grep -viE "$marcadores" \
    | grep -vE '\$\{\{[[:space:]]*secrets\.' \
    | grep -vE "$ejemplos_permitidos" || true)
  if [ -z "$credenciales" ]; then
    reportar 0 "Sin credenciales en claro en archivos versionados"
  else
    reportar 1 "Sin credenciales en claro en archivos versionados"
    echo "$credenciales"
  fi
fi

grep -q -- '-Dsonar.qualitygate.wait=true' .github/workflows/ci.yml 2>/dev/null
reportar $? "ci.yml espera el quality gate de SonarCloud"

grep -q -- '--severity-threshold=high' .github/workflows/ci.yml 2>/dev/null
reportar $? "ci.yml aplica el umbral de severidad de Snyk"

[ -f .github/dependabot.yml ]
reportar $? "Existe .github/dependabot.yml"

grep -q 'jacoco-maven-plugin' pom.xml 2>/dev/null
reportar $? "pom.xml declara JaCoCo"

grep -q '<minimum>' pom.xml 2>/dev/null
reportar $? "pom.xml fija un umbral minimo de cobertura"

grep -q 'logging.structured.format' src/main/resources/application.properties 2>/dev/null
reportar $? "La aplicacion emite logs estructurados"

echo "Verificaciones: $verificaciones, fallas: $fallas"

if [ "$fallas" -ne 0 ]; then
  exit 1
fi
