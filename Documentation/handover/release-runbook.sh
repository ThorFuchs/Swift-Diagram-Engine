#!/usr/bin/env bash
# Release-Runbook für das Engine-Portfolio, Stand 13. Dezember 2026 (Wellenplan).
# Auf dem Mac ausführen, mit gh (angemeldet, Schreibrechte) und Xcode.
# Jeder Schritt bricht beim ersten Fehler ab; einzeln aufrufen:
#   Welle 1: vectorkit | graphviz-bridge, dann graphviz-release | highlight
#   Welle 2: mermaid | katex | echarts | vegalite | antv
#   Welle 3: plantuml | typst <ci-run>
# Gemergt wird jeweils nur der oberste Branch (claude/example-catalog bzw. bei
# VectorKit claude/platform-floor, bei Swift-Highlight PR #23); er enthält die
# darunterliegenden Branches schon.
# REPOS zeigt auf den Ordner mit den Klonen (Swift-GraphViz, Swift-ECharts, ...).
set -euo pipefail
REPOS=${REPOS:-$HOME/Developer}

# Prüft: main ist ausgecheckt, sauber, aktuell, und die CI ist auf genau diesem Commit grün.
main_ready() {
  cd "$REPOS/$1"
  git checkout -q main && git pull -q --ff-only
  [ -z "$(git status --porcelain)" ] || { echo "$1: Arbeitsverzeichnis nicht sauber" >&2; exit 1; }
  local ci
  ci=$(gh run list --workflow ci.yml --commit "$(git rev-parse HEAD)" --limit 1 --json conclusion --jq '.[0].conclusion // "none"')
  [ "$ci" = success ] || { echo "$1: CI auf main ist '$ci', nicht success" >&2; exit 1; }
}

# Tag und GitHub-Release mit dem CHANGELOG-Abschnitt "## <version> …" als Text.
tag_release() {
  local repo=$1 version=$2 notes
  main_ready "$repo"
  notes=$(mktemp)
  awk -v v="$version" 'index($0, "## " v " ") == 1 { f = 1; next } f && /^## / { exit } f' CHANGELOG.md > "$notes"
  [ -s "$notes" ] || { echo "$repo: kein CHANGELOG-Abschnitt für $version" >&2; exit 1; }
  git tag -a "$version" -m "$repo $version"
  git push -q origin "$version"
  gh release create "$version" --verify-tag --title "$version" --notes-file "$notes"
  echo "$repo $version veröffentlicht."
}

case "${1:-}" in
  cleanup)
    # Vega-Lite öffentlich machen, damit die CI läuft, und gemergte Alt-Branches löschen.
    gh repo edit ThorFuchs/Swift-Vega-Lite --visibility public --accept-visibility-change-consequences
    for ref in Swift-VectorKit:claude/dependabot-policy Swift-VectorKit:claude/initial-core \
               Swift-VectorKit:claude/link-probe Swift-Vega-Lite:claude/engine-spike \
               Swift-PlantUML:claude/architecture-plan; do
      gh api -X DELETE "repos/ThorFuchs/${ref%%:*}/git/refs/heads/${ref#*:}" && echo "gelöscht: $ref"
    done ;;
  vectorkit)
    # Voraussetzung: claude/platform-floor ist in Swift-VectorKit gemergt (enthält die 0.2.0-Metadaten).
    tag_release Swift-VectorKit 0.2.0 ;;
  graphviz-bridge)
    # Voraussetzung: claude/example-catalog ist in Swift-GraphViz gemergt.
    main_ready Swift-GraphViz
    Scripts/publish-bridge-release.sh bridge-v0.1.0
    echo "Jetzt den geöffneten PR mergen, CI auf main abwarten, dann: $0 graphviz-release" ;;
  graphviz-release)
    main_ready Swift-GraphViz
    Scripts/publish-release.sh 0.1.0 ;;
  highlight)
    # Voraussetzung: PR #23 (claude/diagram-grammars, enthält die 1.6.0-Metadaten) ist gemergt.
    # Swift-Highlight nimmt die Release Notes aus Documentation/RELEASE-NOTES-1.6.0.md (siehe RELEASING.md).
    main_ready Swift-Highlight
    git show HEAD:CHANGELOG.md | grep -q '^## 1.6.0$' || { echo "Swift-Highlight: kein CHANGELOG-Abschnitt 1.6.0" >&2; exit 1; }
    git tag -a 1.6.0 -m "Swift-Highlight 1.6.0"
    git push -q origin 1.6.0
    gh release create 1.6.0 --verify-tag --title 1.6.0 --notes-file Documentation/RELEASE-NOTES-1.6.0.md ;;
  mermaid)
    # Voraussetzung: claude/example-catalog ist in Swift-Mermaid gemergt (PR #6 wird damit überflüssig).
    tag_release Swift-Mermaid 0.4.0 ;;
  katex)
    # Voraussetzung: claude/example-catalog ist in Swift-KaTeX gemergt.
    tag_release Swift-KaTeX 0.7.0 ;;
  echarts)
    # Voraussetzung: claude/example-catalog ist in Swift-ECharts gemergt.
    tag_release Swift-ECharts 0.2.0 ;;
  vegalite)
    # Voraussetzung: claude/example-catalog ist in Swift-Vega-Lite gemergt.
    tag_release Swift-Vega-Lite 0.1.0 ;;
  antv)
    # Voraussetzung: claude/example-catalog ist in Swift-AntV gemergt.
    tag_release Swift-AntV 0.1.0 ;;
  plantuml)
    # Voraussetzungen: Swift-GraphViz 0.1.0 ist veröffentlicht, claude/example-catalog ist in Swift-PlantUML gemergt.
    tag_release Swift-PlantUML 0.1.0 ;;
  typst)
    # Voraussetzung: claude/example-catalog ist in Swift-Typst gemergt.
    # $2 ist der CI-Lauf aus Documentation/RELEASE-2.0.0.md.
    cd "$REPOS/Swift-Typst" && git checkout -q main && git pull -q --ff-only
    Scripts/publish-release.sh 2.0.0 "${2:?CI-Lauf aus RELEASE-2.0.0.md angeben}" ;;
  *)
    echo "usage: $0 cleanup | vectorkit | graphviz-bridge | graphviz-release | highlight | mermaid | katex | echarts | vegalite | antv | plantuml | typst <ci-run>" >&2; exit 1 ;;
esac
