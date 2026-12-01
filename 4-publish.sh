#!/bin/bash
set -e

echo "Verifying location of Scratch source is known"
if [ -z "$SCRATCH_SRC_HOME" ]; then
    echo "Error: SCRATCH_SRC_HOME environment variable is not set."
    exit 1
fi

echo "Checking that Scratch has been patched"
if [ ! -f "$SCRATCH_SRC_HOME/patched" ]; then
    echo "Scratch has not yet been patched. Run ./0-setup.sh"
    exit 1
fi

# allow this script to be run from other locations, despite the
#  relative file paths used in it
if [[ $BASH_SOURCE = */* ]]; then
  cd -- "${BASH_SOURCE%/*}/" || exit
fi

DEVBRANCH=$(git rev-parse --abbrev-ref HEAD)

echo "Commit any changes"
git add your-scratch-extension
git add dependencies
# Solo se hace commit si hay algo nuevo (si no, "git commit" falla y detenía el script)
if git diff --cached --quiet; then
  echo "  (no hay cambios nuevos que guardar)"
else
  git commit -m "Update"
fi
git push origin "$DEVBRANCH"

echo "Building the Scratch fork"
./2-build.sh

echo "Preparing a gh-pages branch"
git fetch origin  # descubre qué hay en GitHub
if git show-ref --verify --quiet refs/heads/gh-pages; then
  : # ya existe la rama local
elif git show-ref --verify --quiet refs/remotes/origin/gh-pages; then
  # existe solo en GitHub: se crea la local siguiéndola (antes se creaba desde
  # la rama de desarrollo y el push a gh-pages fallaba o mezclaba historias)
  git branch --track gh-pages origin/gh-pages
else
  # no existe en ningún lado: rama nueva y vacía
  git branch gh-pages "$(git commit-tree "$(git hash-object -t tree /dev/null)" -m "Inicio gh-pages")"
fi

# Se trabaja en una carpeta aparte (worktree) para no cambiar de rama en la carpeta
# del proyecto: así no importa si hay cambios sin guardar y siempre se vuelve a la
# rama de desarrollo, aunque algo falle.
PUBLISH_DIR=$(mktemp -d)
cleanup() {
  git worktree remove --force "$PUBLISH_DIR" >/dev/null 2>&1 || true
  rm -rf "$PUBLISH_DIR"
}
trap cleanup EXIT
git worktree add --quiet "$PUBLISH_DIR" gh-pages
if git show-ref --verify --quiet refs/remotes/origin/gh-pages; then
  git -C "$PUBLISH_DIR" pull origin gh-pages --rebase
fi

echo "Preparing a publish folder"
rm -rf "$PUBLISH_DIR/scratch"
mkdir "$PUBLISH_DIR/scratch"

echo "Publishing the Scratch fork"
cp -rf "$SCRATCH_SRC_HOME"/scratch-gui/build/* "$PUBLISH_DIR/scratch/."
git -C "$PUBLISH_DIR" add -A scratch
if git -C "$PUBLISH_DIR" diff --cached --quiet; then
  echo "  (la versión publicada ya estaba al día)"
else
  git -C "$PUBLISH_DIR" commit -m "Update"
fi
git -C "$PUBLISH_DIR" push origin gh-pages

echo "Done. Still on branch $DEVBRANCH"
