#!/bin/zsh
# Connecte, ou déconnecte, le Claude Code fourni avec l'application Claude :
#   ./connect.sh            ouvre la page de connexion officielle
#   ./connect.sh status     indique si Claude Code est connecté
#   ./connect.sh logout     supprime la connexion
# Claude Code gère la connexion lui-même : ce script ne la lit pas.
ROOT="$HOME/Library/Application Support/Claude/claude-code"
RULE='anchor apple generic and identifier "com.anthropic.claude-code" and certificate leaf[subject.OU] = "Q6L2SF6YDW"'

# La version la plus récente d'abord, et seulement si Anthropic l'a signée.
for claude in "$ROOT"/*/*/claude.app/Contents/MacOS/claude(NnOn); do
  codesign --verify "-R=$RULE" "$claude" 2>/dev/null || continue
  case "${1:-login}" in
    login) exec "$claude" auth login --claudeai ;;
    status)
      if "$claude" auth status 2>/dev/null | grep -q '"loggedIn": true'; then
        echo "Claude Code est connecté."
      else
        echo "Claude Code n'est pas connecté."
      fi
      exit 0 ;;
    logout) exec "$claude" auth logout ;;
    *) echo "Utilisation : ./connect.sh [login|status|logout]"; exit 1 ;;
  esac
done
echo "Claude Code est introuvable. Installe l'application Claude, ouvre une session dans l'onglet Code, puis recommence."
exit 1
