<p align="center"><img src="docs/images/icon.png" width="128" alt=""></p>

<h1 align="center">Claude Nod</h1>

<p align="center">Démarrez et pilotez Claude Code sur votre Mac depuis votre téléphone, sans garder de terminal ouvert.</p>

<p align="center"><a href="README.md">English</a> · <b>Français</b></p>

Claude Nod est une app native de la barre des menus, pour les personnes qui utilisent [Claude Code](https://code.claude.com/docs/fr) sur un Mac et veulent y accéder depuis l'app mobile Claude. Elle fait tourner `claude remote-control` en arrière-plan, le relance après un plantage ou une coupure réseau, et vous prévient quand il faut agir.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-fr-dark.png">
    <img src="docs/images/panel-fr.png" width="406" alt="Le panneau de Claude Nod : Remote Control est actif, avec trois dossiers, trois sessions et leur mémoire.">
  </picture>
</p>

> [!NOTE]
> Projet indépendant, non affilié à Anthropic ni approuvé par Anthropic. Claude est une marque d'Anthropic.

## Installer

Il vous faut macOS 14 ou plus récent, et [Claude Code](https://code.claude.com/docs/fr/setup) 2.1.284 ou plus récent, connecté avec un compte claude.ai.

1. Téléchargez `Claude-Nod.dmg` depuis la [dernière version](https://github.com/jawharmed/claude-nod/releases/latest) et glissez l'app dans **Applications**.
2. Ouvrez-la. macOS bloque la première ouverture, car Apple n'a pas notarié l'app. Allez dans **Réglages Système** > **Confidentialité et sécurité** et cliquez sur **Ouvrir quand même**.

La page [Installation](docs/fr/installation.md) détaille chaque étape, la vérification du téléchargement et la désinstallation.

## Démarrage rapide

1. Choisissez le dossier qui contient vos projets et cliquez sur **Démarrer**.
2. Si Claude Code demande si vous faites confiance à ce dossier, cliquez sur **Approuver dans le terminal…** et répondez. Cela arrive une fois par dossier.
3. Sur votre téléphone, ouvrez l'app Claude, puis **Code**. Votre session y est. Vous pouvez aussi scanner le QR code du panneau.

Activez ensuite [Require trusted devices](https://code.claude.com/docs/fr/remote-control#appareils-de-confiance) dans votre compte Claude : toute personne qui peut utiliser votre compte peut agir sur votre Mac.

## Fonctions

- **Pas de terminal.** Les serveurs tournent grâce à launchd. Si l'app se ferme ou plante, vos sessions continuent.
- **Relance automatique** après un plantage, une coupure réseau ou une veille, avec un délai croissant. Après plusieurs échecs, l'app cesse d'essayer et vous le dit.
- **Un serveur par dossier**, chacun avec son mode de permission, sa limite de sessions et ses noms. Un avertissement apparaît au-delà de 4 dossiers.
- **Des problèmes clairs.** Claude Code absent ou trop ancien, déconnecté, dossier non approuvé : une phrase et un bouton.
- **Ouvrir un autre projet depuis le téléphone** avec la [commande `nod`](docs/fr/nod-command.md), facultative et limitée aux dossiers que vous autorisez.
- **Des sessions à la demande.** Un dossier en attente utilise environ 25 Mo. Sa session démarre quand vous lui écrivez.
- **Les sessions en un coup d'œil** : projet, durée, mémoire, et un bouton pour terminer chacune.
- **Vos autres sessions aussi** : celles ouvertes dans un terminal et, si vous le voulez, [celles d'un serveur](docs/fr/other-sessions.md), par SSH. En lecture seule.
- **[Tableau de bord](docs/fr/dashboard.md)** avec l'activité, les sessions et la mémoire. L'historique reste sur votre Mac.
- Options de **[veille et batterie](docs/fr/sleep-and-battery.md)** pour garder le Mac éveillé, ou arrêter les serveurs sur batterie.
- **[Service surveillé](docs/fr/monitored-service.md)** : voyez si un de vos services web répond et s'il est à jour. Facultatif.
- **Aide intégrée** : ce que signifie chaque partie du panneau, et chaque option configurée pas à pas.
- **Français et anglais**, clair et sombre, VoiceOver et clavier.

## Mémoire et processeur

Mesures au repos pendant une minute, sur un Mac Intel avec macOS 15.8 et Claude Code 2.1.357 :

| | Mémoire | Processeur |
| --- | --- | --- |
| Claude Nod, panneau fermé | 24 Mo | 0,00 % |
| Claude Nod, après avoir ouvert et fermé toutes les fenêtres | 37 Mo | 0,02 % |
| Un serveur `claude remote-control` | 25 Mo | 0,08 % |
| Une session inactive, sans ses serveurs MCP | 62 Mo | 0,18 % |

Un dossier qui attend un message n'a besoin que de son serveur. La session démarre avec votre premier message.

**Chaque session lance aussi sa propre copie de vos serveurs MCP locaux**, qui peuvent peser bien plus que Claude : cinq d'entre eux prenaient 607 Mo dans une de nos mesures. [Vous pouvez désactiver ceux dont un dossier n'a pas besoin](docs/fr/troubleshooting.md#une-session-utilise-beaucoup-de-mémoire). La mémoire est celle qu'affiche le Moniteur d'activité. Vous pouvez refaire la mesure avec `scripts/measure.sh <identifiant du processus>`.

## Sécurité

- Claude demande avant d'agir : la validation manuelle est le mode par défaut, et `bypassPermissions` n'est pas proposé.
- Claude Nod n'approuve jamais un dossier à votre place et ne modifie jamais les fichiers de Claude Code.
- Il n'a pas de télémétrie et ne stocke ni mot de passe ni clé. Il n'utilise le réseau que pour le service surveillé et les sessions d'un serveur, si vous les activez.

Lisez [Confidentialité et sécurité](docs/fr/privacy-and-security.md) et [SECURITY.md](SECURITY.md) (en anglais).

## Limites

- Capot fermé, le Mac dort et ne peut pas répondre, quels que soient les réglages.
- Les sessions ne reviennent que si le même dossier redémarre dans les 4 heures environ. Cette limite vient de Claude Code.
- Les serveurs tournent sans l'app, mais rien ne les relance après un plantage tant que vous ne l'avez pas rouverte.
- Claude Nod ne peut pas savoir si les notifications sont activées pour votre téléphone : Claude Code garde ce choix dans votre compte.
- On ne discute pas avec Claude dans l'app. Utilisez votre téléphone, un navigateur ou un terminal.

## Documentation

- [Installation](docs/fr/installation.md)
- [Premiers pas](docs/fr/getting-started.md)
- [Dossiers et permissions](docs/fr/folders-and-permissions.md)
- [La commande nod](docs/fr/nod-command.md)
- [Veille et batterie](docs/fr/sleep-and-battery.md)
- [Tableau de bord](docs/fr/dashboard.md)
- [Service surveillé](docs/fr/monitored-service.md)
- [Autres sessions](docs/fr/other-sessions.md)
- [Dépannage](docs/fr/troubleshooting.md)
- [Architecture](docs/fr/architecture.md)
- [Confidentialité et sécurité](docs/fr/privacy-and-security.md)
- [Développement](docs/fr/development.md)

Pour aider, lisez [CONTRIBUTING.md](CONTRIBUTING.md) (en anglais). Les changements sont dans le [changelog](CHANGELOG.md) (en anglais).

## Licence

[MIT](LICENSE)
