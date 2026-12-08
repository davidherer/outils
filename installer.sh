#!/bin/bash
# Installe, ou met à jour, les outils du poste de Manille Studio sur un Mac :
#
#   terminaux   les terminaux dans le navigateur, sur http://127.0.0.1:3050
#   miroir      la copie en continu de ~/projects vers Proton Drive
#
# Première fois, dans le Terminal :
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/davidherer/outils/main/installer.sh)"
# Mise à jour, plus tard :
#   ~/outils/installer.sh
#
# Le script se relance sans risque : ce qui est déjà en place est gardé.
set -euo pipefail

OUTILS="$HOME/outils"
PROJECTS="$HOME/projects"
# Le script et sa notice sont publics ; les deux outils sont privés, dans l'organisation du studio.
INSTALLATION=davidherer/outils
ORGANISATION=manille-studio
# Le détail des constructions, lu seulement quand une étape échoue.
JOURNAL="${TMPDIR:-/tmp}/outils-installation.log"
export NPM_CONFIG_UPDATE_NOTIFIER=false

etape() { printf '\n\033[1m— %s\033[0m\n' "$1"; }
stop() { printf '\n\033[31m%s\033[0m\n' "$1" >&2; exit 1; }

# Un dépôt : cloné s'il manque, mis à jour sinon.
depot() {
  local nom=$1 dossier=$2
  if [ -d "$dossier/.git" ]; then
    git -C "$dossier" pull --ff-only --quiet || stop "La mise à jour de $dossier n'a pas pu se faire (une modification locale, ou pas de réseau) : elle s'arrête là."
  else
    gh repo clone "$nom" "$dossier" -- --quiet ||
      stop "Pas d'accès au dépôt $nom : accepter l'invitation reçue de GitHub, puis relancer."
  fi
}

# Tout le déroulé est dans une fonction, lue en entier avant de commencer : la mise à
# jour réécrit ce fichier pendant qu'il tourne.
main() {
  [ "$(uname)" = Darwin ] || stop "Ce script est fait pour un Mac."

  etape "Homebrew"
  if ! command -v brew >/dev/null 2>&1; then
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && eval "$("$b" shellenv)"; done
  fi
  if ! command -v brew >/dev/null 2>&1; then
    # Son installeur pose aussi les outils de développement d'Apple (git compris).
    echo "Homebrew demande le mot de passe de la session du Mac."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do [ -x "$b" ] && eval "$("$b" shellenv)"; done
    # Pour les prochains terminaux.
    grep -q "brew shellenv" "$HOME/.zprofile" 2>/dev/null || echo "eval \"\$($(command -v brew) shellenv)\"" >> "$HOME/.zprofile"
  fi
  echo "En place."

  etape "Node, pnpm, tmux, GitHub"
  for f in node pnpm tmux gh; do
    # Déjà là, par Homebrew ou autrement (nvm pour Node) : rien à installer.
    command -v "$f" >/dev/null 2>&1 || brew install "$f"
  done
  echo "En place."

  etape "Connexion à GitHub"
  if ! gh auth status >/dev/null 2>&1; then
    echo "Un code va s'afficher : le copier dans la page GitHub qui s'ouvre."
    gh auth login --web --git-protocol https --hostname github.com
  fi
  gh auth setup-git
  echo "Connecté."

  etape "Récupération des outils dans $OUTILS"
  depot "$INSTALLATION" "$OUTILS"
  depot "$ORGANISATION/terminaux" "$OUTILS/terminaux"
  depot "$ORGANISATION/miroir" "$OUTILS/miroir"
  echo "À jour."

  etape "Claude Code"
  if ! command -v claude >/dev/null 2>&1 && [ ! -x "$HOME/.local/bin/claude" ]; then
    curl -fsSL https://claude.ai/install.sh | bash
  fi
  # Le hook qui permet à terminaux de reprendre une conversation Claude, et des
  # conversations gardées un an au lieu de 30 jours.
  node - "$OUTILS/terminaux/scripts/claude-session.sh" <<'NODE'
  const fs = require("fs");
  const hook = process.argv[2];
  const file = `${process.env.HOME}/.claude/settings.json`;
  let s = {};
  if (fs.existsSync(file)) {
    try { s = JSON.parse(fs.readFileSync(file, "utf8")); }
    catch { console.error(`${file} n'est pas lisible : le hook n'est pas posé.`); process.exit(0); }
  }
  s.hooks ??= {};
  s.hooks.SessionStart ??= [];
  const posed = JSON.stringify(s.hooks.SessionStart).includes("claude-session.sh");
  if (!posed) s.hooks.SessionStart.push({ hooks: [{ type: "command", command: hook }] });
  if (!(s.cleanupPeriodDays >= 365)) s.cleanupPeriodDays = 365;
  fs.mkdirSync(`${process.env.HOME}/.claude`, { recursive: true });
  fs.writeFileSync(file, JSON.stringify(s, null, 2) + "\n");
NODE
  echo "En place."

  etape "Arborescence de $PROJECTS"
  mkdir -p "$PROJECTS"
  depot "$ORGANISATION/arborescence" "$OUTILS/arborescence"
  # Les notes pour Claude, remplacées à chaque passage : elles disent comment ranger.
  (cd "$OUTILS/arborescence/projects" && find . -name CLAUDE.md) | while read -r f; do
    mkdir -p "$PROJECTS/$(dirname "$f")"
    cp "$OUTILS/arborescence/projects/$f" "$PROJECTS/$f"
  done
  # Les dossiers, puis les dépôts : un dépôt déjà là n'est jamais touché.
  grep -v -e '^#' -e '^[[:space:]]*$' "$OUTILS/arborescence/arborescence.txt" | while read -r sorte chemin source; do
    case "$sorte" in
      dossier) mkdir -p "$PROJECTS/$chemin" ;;
      depot)
        if [ -e "$PROJECTS/$chemin" ]; then
          echo "Déjà là : $chemin"
        elif gh repo view "$source" >/dev/null 2>&1; then
          gh repo clone "$source" "$PROJECTS/$chemin" -- --quiet && echo "Récupéré : $chemin"
        else
          echo "Pas encore d'accès à $source : $chemin viendra à une prochaine mise à jour."
        fi
        ;;
    esac
  done

  etape "terminaux"
  cd "$OUTILS/terminaux"
  pnpm install --frozen-lockfile --silent >"$JOURNAL" 2>&1 || stop "L'installation de terminaux a échoué : voir $JOURNAL"
  pnpm -s build >"$JOURNAL" 2>&1 || stop "La construction de terminaux a échoué : voir $JOURNAL"
  pnpm -s service install

  etape "miroir (la construction télécharge environ 1 Go, compter une dizaine de minutes la première fois)"
  cd "$OUTILS/miroir"
  sh scripts/setup.sh >"$JOURNAL" 2>&1 || stop "La préparation de miroir a échoué : voir $JOURNAL"
  npm run -s build >"$JOURNAL" 2>&1 || stop "La construction de miroir a échoué : voir $JOURNAL"
  if ! security find-generic-password -s miroir/proton-drive-session >/dev/null 2>&1; then
    echo "Connexion à Proton : une page s'ouvre dans le navigateur."
    echo "Si le Mac demande l'accès au trousseau, répondre « Toujours autoriser »."
    release/miroir login ||
      stop "La connexion à Proton n'a pas abouti (elle expire après quelques minutes). Relancer : ~/outils/installer.sh"
  fi
  sh scripts/install-agent.sh
  echo "miroir recopie $PROJECTS vers Proton Drive, dans « Mes fichiers/projects »."

  etape "C'est prêt"
  echo "terminaux : http://127.0.0.1:3050 (à garder en favori)"
  echo "Vos projets vont dans $PROJECTS : tout ce qui y est part dans Proton Drive."
  echo "Claude Code : au premier lancement de « claude » dans un terminal, il demande de se connecter."
  echo "Pour mettre à jour plus tard : ~/outils/installer.sh"
  open "http://127.0.0.1:3050"
}

main "$@"
exit
