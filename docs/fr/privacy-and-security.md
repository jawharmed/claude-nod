# Confidentialité et sécurité

## Ce que permet Remote Control

Une session sur votre téléphone agit sur votre Mac, avec les droits de votre utilisateur. **Toute personne qui peut utiliser votre compte Claude peut faire de même.** Trois habitudes aident :

1. Activez [Require trusted devices](https://code.claude.com/docs/fr/remote-control#appareils-de-confiance) dans votre compte Claude.
2. Gardez le mode de permission **À chaque fois**, celui par défaut, pour approuver chaque action.
3. Arrêtez les dossiers que vous n'utilisez pas.

## Ce que Claude Nod refuse de faire

- Approuver un dossier à votre place, ou modifier les fichiers de Claude Code.
- Proposer `bypassPermissions`.
- Lancer une commande construite sous forme de texte : chaque processus reçoit une liste d'arguments, donc un nom de dossier étrange ne peut pas devenir une commande.
- Arrêter un processus qu'il n'a pas démarré.

## Ce qu'il stocke

| Où | Quoi |
| --- | --- |
| `~/Library/Application Support/ClaudeNod` | Vos réglages et l'historique du [tableau de bord](dashboard.md) |
| `~/Library/Logs/ClaudeNod` | Les logs des serveurs, 1 Mo chacun avec 3 copies plus anciennes |
| `~/Library/LaunchAgents` | Un fichier par dossier activé, retiré quand vous l'arrêtez |
| `~/Library/Preferences/io.github.jawharmed.ClaudeNod.plist` | La taille et la position des fenêtres |

Seul votre utilisateur peut lire ces fichiers. Claude Nod ne stocke ni mot de passe, ni jeton, ni clé d'API. Si votre shell définit l'adresse d'un proxy, elle va dans le LaunchAgent, car le serveur en a besoin : évitez d'y mettre un mot de passe.

## Ce qui passe par le réseau

Claude Nod n'a ni télémétrie, ni compte, ni recherche de mises à jour. Il n'utilise le réseau que pour deux options, désactivées par défaut : le [service surveillé](monitored-service.md) et les [sessions d'un serveur](other-sessions.md), par SSH. Les QR codes sont dessinés sur votre Mac.

Claude Code, lui, communique avec Anthropic. Voir sa [page sur l'usage des données](https://code.claude.com/docs/fr/data-usage).

## Signaler une vulnérabilité

Voir [SECURITY.md](../../SECURITY.md) (en anglais). Ce fichier explique aussi pourquoi l'app n'utilise pas l'App Sandbox.
