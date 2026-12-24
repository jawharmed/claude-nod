# Développement

## Compiler

Il vous faut Xcode 26 ou plus récent. Il n'y a aucune dépendance à installer.

```sh
swift build                      # compiler
swift test                       # lancer les tests
scripts/build-app.sh --debug     # construction rapide de dist/Claude Nod.app
scripts/build-app.sh             # construction universelle, comme pour une version
scripts/package.sh               # .dmg, .zip et sommes de contrôle dans dist/
```

## Lancer une copie séparée

Définissez `CLAUDE_NOD_HOME` pour laisser de côté vos vrais réglages et serveurs. La copie utilise son propre dossier de données et ses propres noms de LaunchAgents.

```sh
CLAUDE_NOD_HOME=/tmp/nod-dev "dist/Claude Nod.app/Contents/MacOS/ClaudeNod"
```

## Tests

Les tests utilisent un faux `claude`, dans `Tests/NodCoreTests/Fixtures` : ils n'ont besoin ni de compte, ni de réseau. Un test supplémentaire pilote le vrai launchd avec le faux `claude` :

```sh
NOD_LAUNCHD_TESTS=1 swift test --filter LaunchdTests
```

## Vérifications avant une pull request

```sh
scripts/lint.sh                  # style Swift et shell, --fix pour reformater
scripts/check-docs.sh            # mêmes pages dans les deux langues, aucun lien cassé
scripts/sync-strings.sh --check  # chaque texte est dans le catalogue et en français
```

Après avoir changé un texte de l'interface, lancez `scripts/sync-strings.sh` sans `--check` et ajoutez sa traduction française dans `Resources/Localizable.xcstrings`.

## Images

Les icônes sont dessinées par du code, dans `scripts/draw-icons.swift` : lancez `scripts/make-icons.sh` après un changement. Les captures montrent des données inventées et demandent une version de debug :

```sh
scripts/screenshot.sh panel docs/images/panel.png
```

## Publier une version

1. Déplacez les entrées **Unreleased** de `CHANGELOG.md` sous la nouvelle version.
2. Poussez un tag comme `v1.2.0`. GitHub Actions construit l'app et crée la version.

L'app reçoit une signature ad hoc. Si le dépôt possède ces secrets, le workflow signe avec un Developer ID et demande à Apple de notarier l'app : `DEVELOPER_ID_CERTIFICATE` (un `.p12` en Base64), `DEVELOPER_ID_PASSWORD`, `NOTARY_APPLE_ID`, `NOTARY_TEAM_ID` et `NOTARY_PASSWORD`.
