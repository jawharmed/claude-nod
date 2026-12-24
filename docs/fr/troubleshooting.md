# Dépannage

Quand quelque chose ne va pas, le panneau dit quoi et propose une action. Cette page donne plus de détails.

## Messages du panneau

| Message | Que faire |
| --- | --- |
| Claude Code n'est pas installé, ou Claude Nod ne le trouve pas | [Installez-le](https://code.claude.com/docs/fr/setup), ou indiquez son emplacement dans **Réglages** > **Général** |
| Claude Code est trop ancien | Lancez `claude update` dans un terminal |
| Claude Code n'est pas connecté | Cliquez sur **Se connecter…** et suivez les étapes dans le terminal |
| Claude Code utilise `ANTHROPIC_API_KEY` | Remote Control demande un compte claude.ai. Retirez la clé des réglages de Claude Code, puis connectez-vous |
| Claude Code n'a pas encore votre accord pour ce dossier | Cliquez sur **Approuver dans le terminal…** et répondez à la question |
| Remote Control tourne déjà dans ce dossier | Arrêtez le `claude remote-control` ouvert dans un terminal, puis cliquez sur **Réessayer** |
| L'app Claude pour Mac propose déjà ce dossier | Voir [L'app Claude pour Mac prend le dossier](#lapp-claude-pour-mac-prend-le-dossier) |
| Votre organisation n'autorise pas Remote Control | Avec les offres Team et Enterprise, un responsable l'active |
| Le serveur s'est arrêté plusieurs fois de suite | Cliquez sur **Afficher le log** et lisez les dernières lignes |
| En attente du réseau | Rien : le serveur redémarre quand Claude redevient joignable |

## L'app Claude pour Mac prend le dossier

L'app Claude pour Mac peut elle aussi proposer vos dossiers à votre téléphone, et une seule app à la fois peut servir un dossier. Si elle est ouverte, elle prend le dossier dès que Claude Nod cesse de le servir pendant environ une minute.

Pour laisser vos dossiers à Claude Nod, ouvrez les réglages de l'app Claude pour Mac, puis **Code** (ou **Claude Code**). Réglez **Use Remote Control from your phone and other devices** sur **Only continue existing sessions**, puis cliquez sur **Réessayer** dans Claude Nod. Ce réglage s'applique à tous les dossiers de l'app Claude. Son nom peut être traduit.

## Le Mac ne répond pas au téléphone

1. Le Mac est-il en veille, ou son capot fermé ? Voir [Veille et batterie](sleep-and-battery.md).
2. Le panneau affiche-t-il **Reconnexion…** ? Attendez un moment, ou cliquez sur la flèche ronde pour redémarrer.
3. Votre téléphone utilise-t-il le même compte que `claude auth status` sur le Mac ?

## Une session ne revient pas

Les sessions reviennent quand le même dossier redémarre dans les 4 heures environ. Au-delà, démarrez-en une nouvelle : l'ancienne conversation reste lisible dans l'app Claude.

## Une session utilise beaucoup de mémoire

Le chiffre du panneau compte tout ce que la session a lancé. L'essentiel vient souvent des serveurs MCP locaux, comme un navigateur ou un connecteur de base de données : chaque session lance sa propre copie, même si vous ne vous en servez pas.

Pour en désactiver dans un seul dossier, lancez `claude` dans ce dossier, tapez `/mcp`, choisissez un serveur, puis **Disable**. Redémarrez le dossier dans Claude Nod pour appliquer le changement. Les serveurs restent disponibles dans vos autres projets.

## Pas de notification sur le téléphone

C'est Claude Code qui les envoie, pas Claude Nod. Lancez `/config` dans Claude Code et vérifiez **Push when actions required**, puis les réglages de notifications de votre téléphone.

## La commande nod est introuvable

Ajoutez cette ligne à `~/.zshrc`, puis ouvrez un nouveau terminal :

```sh
export PATH="$HOME/.local/bin:$PATH"
```

## Logs

Faites un clic droit sur un dossier et choisissez **Afficher le log**. Les logs sont dans `~/Library/Logs/ClaudeNod`. Ils contiennent des chemins de dossiers et des liens de session, mais pas vos conversations. Retirez les liens avant de partager un log.

## Regarder les serveurs vous-même

```sh
launchctl list | grep claude-nod
```

Si vous avez supprimé l'app alors que des serveurs tournaient, arrêtez chacun d'eux avec `launchctl bootout gui/$(id -u)/<nom>`, puis supprimez son fichier dans `~/Library/LaunchAgents`.
