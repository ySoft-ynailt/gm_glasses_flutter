#!/bin/bash
# =============================================================================
# Push su GitHub di questo progetto.
#
# Si lancia con doppio clic dal Finder oppure dal terminale di VS Code:
#   tool/PushGitHub.command            (chiede il messaggio del commit)
#   tool/PushGitHub.command "messaggio"
#
# SOLO PUSH: non fa mai pull, merge o force. Se su GitHub c'e' qualcosa che
# qui non hai, si ferma e non tocca niente.
# =============================================================================

fine() { echo; read -r -p "Premi Invio per chiudere..." _; exit "${1:-0}"; }

cd "$(dirname "$0")" || fine 1
ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "Questa cartella non e' un repository git."; fine 1; }
cd "$ROOT" || fine 1

BR=$(git branch --show-current)
URL=$(git remote get-url origin 2>/dev/null) || { echo "Nessun remoto 'origin' configurato."; fine 1; }
[ -z "$BR" ] && { echo "Non sei su un ramo (HEAD staccato): niente push."; fine 1; }

echo "Progetto : $ROOT"
echo "Ramo     : $BR"
echo "GitHub   : $URL"
echo

# 1. Commit delle modifiche locali (se ce ne sono)
if [ -n "$(git status --porcelain)" ]; then
  echo "Modifiche da salvare:"
  git status --short
  echo
  git add -A

  # Blocco di sicurezza: chiavi e segreti non vanno mai su GitHub
  SEGRETI=$(git diff --cached --name-only | grep -E '(^|/)key\.properties$|\.jks$|\.keystore$|\.p8$|\.p12$|\.pem$|(^|/)\.env(\.|$)|credentials' || true)
  if [ -n "$SEGRETI" ]; then
    git reset -q
    echo "STOP: tra le modifiche ci sono file che sembrano chiavi o segreti:"
    echo "$SEGRETI"
    echo "Aggiungili a .gitignore (o .git/info/exclude) e rilancia. Nessun commit fatto."
    fine 1
  fi

  MSG="$1"
  if [ -z "$MSG" ]; then
    read -r -p "Messaggio del commit (Invio = data e ora): " MSG
  fi
  [ -z "$MSG" ] && MSG="Aggiornamento del $(date '+%Y-%m-%d %H:%M')"
  git commit -q -m "$MSG" || { echo "Commit non riuscito."; fine 1; }
  echo "Commit fatto: $(git log --oneline -1)"
else
  echo "Nessuna modifica locale da salvare."
fi
echo

# 2. Controllo che GitHub non abbia commit che qui mancano (solo lettura)
git fetch -q origin || { echo "Impossibile contattare GitHub."; fine 1; }
if git rev-parse -q --verify "refs/remotes/origin/$BR" >/dev/null; then
  MANCANTI=$(git rev-list --count "HEAD..origin/$BR")
  if [ "$MANCANTI" -gt 0 ]; then
    echo "STOP: su GitHub il ramo '$BR' ha $MANCANTI commit che qui non ci sono."
    echo "Non faccio pull ne' force per non sovrascrivere niente."
    echo "Il tuo lavoro locale e' salvato nel commit; controlla prima su GitHub."
    fine 1
  fi
  DA_INVIARE=$(git rev-list --count "origin/$BR..HEAD")
  if [ "$DA_INVIARE" -eq 0 ]; then
    echo "GitHub e' gia' allineato: niente da inviare."
    fine 0
  fi
  echo "Invio $DA_INVIARE commit su GitHub..."
fi

# 3. Push normale (mai --force)
if git push -u origin "$BR"; then
  echo
  echo "Fatto: '$BR' e' allineato su GitHub."
  fine 0
else
  echo
  echo "Push non riuscito: nessuna modifica forzata, controlla il messaggio sopra."
  fine 1
fi
