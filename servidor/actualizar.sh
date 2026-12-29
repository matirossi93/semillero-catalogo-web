#!/usr/bin/env bash
# Regenera el catálogo (/catalogo de semilleroelmanantial.com.ar) desde la lista de
# precios mayorista y lo publica. Corre por cron todos los días a las 6:30.
#
# Reemplaza al cron del VPS Oracle (/opt/catalogo/actualizar.sh), que se cayó el
# 18/08/2026 junto con el servidor: desde entonces el catálogo quedó congelado
# diciendo "se sincroniza solo". Instalado en el Hostinger el 28/09/2026.
#
# Publicar = commit + push al repo de la web (llave de despliegue propia, con
# escritura sólo sobre ese repo). El deploy a Vercel lo hace el GitHub Action del
# repo: el plan gratis de Vercel no despliega solo desde repos privados de una
# organización.
#
# Resguardos: no publica si la planilla no responde, si el catálogo sale con
# menos de MINIMO_PRODUCTOS productos, ni si lo único que cambió es la fecha.
set -euo pipefail

BASE=/opt/catalogo
GEN="$BASE/generador"
WEB="$BASE/web"
DESTINO="$WEB/public/catalogo/index.html"
MINIMO_PRODUCTOS=500
export GIT_SSH_COMMAND="ssh -i $BASE/.ssh/deploy_web -o IdentitiesOnly=yes"

# El catálogo publicado queda como estaba (última copia buena). Antes esto sólo se veía en el log.
no_publico() {
  echo "$1: no publico"
  python3 -I "$GEN/servidor/avisar.py" "Catálogo web: hoy no se actualizó. $1. Sigue publicado el anterior." || true
  exit 1
}

echo "=== $(date '+%F %T') ==="
git -C "$GEN" pull -q --ff-only || no_publico "No se pudo traer el generador de GitHub"
git -C "$WEB" pull -q --ff-only || no_publico "No se pudo traer la web de GitHub"

cd "$GEN"
if ! "$BASE/.venv/bin/python" build.py > "$BASE/logs/ultimo_build.log" 2>&1; then
  tail -5 "$BASE/logs/ultimo_build.log"
  no_publico "No se pudo leer la planilla mayorista o falló el generador"
fi
[ -s index.html ] || no_publico "El catálogo salió vacío"

N=$(grep -oP '\d+(?= productos · )' "$BASE/logs/ultimo_build.log" | head -1 || true)
if [ "${N:-0}" -lt "$MINIMO_PRODUCTOS" ]; then
  no_publico "La planilla trae sólo ${N:-0} productos (mínimo $MINIMO_PRODUCTOS)"
fi

# La fecha cambia todos los días: se compara sin ella, así sólo se publica cuando
# cambió la lista y "Actualizado el" queda como la fecha del último cambio real.
sin_fecha() { sed -E 's#Actualizado el [0-9]{2}/[0-9]{2}/[0-9]{4}#Actualizado el X#g' "$1"; }
if cmp -s <(sin_fecha index.html) <(sin_fecha "$DESTINO"); then
  echo "sin cambios en la lista ($N productos): nada que publicar"
  exit 0
fi

cp index.html "$DESTINO"
cd "$WEB"
git add public/catalogo/index.html
git commit -q -m "catalogo: actualización automática desde la lista de precios ($N productos)"
if ! git push -q origin HEAD:master; then
  # Se deshace sólo este commit: si queda, mañana la comparación da «sin cambios» y no se vuelve a intentar.
  git reset -q --hard HEAD~1
  no_publico "Falló la subida a GitHub"
fi
echo "publicado: $(git log --oneline -1)"
