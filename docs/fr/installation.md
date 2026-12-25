# Installation

## Ce qu'il vous faut

- macOS 14 Sonoma ou plus récent, sur un Mac Intel ou Apple silicon.
- [Claude Code](https://code.claude.com/docs/fr/setup) 2.1.284 ou plus récent, connecté avec un compte claude.ai. Remote Control ne marche pas avec une clé d'API.
- L'app Claude sur votre téléphone, connectée au même compte.

## Installer l'app

1. Téléchargez `Claude-Nod.dmg` depuis la [dernière version](https://github.com/jawharmed/claude-nod/releases/latest).
2. Ouvrez-le et glissez **Claude Nod** dans **Applications**.
3. Ouvrez **Claude Nod**. macOS le bloque la première fois : voir ci-dessous.

## Autoriser la première ouverture

Claude Nod n'est pas notarié par Apple, car cela demande un compte développeur payant. macOS vous demande de confirmer une fois :

1. Ouvrez Claude Nod. macOS indique qu'il ne peut pas vérifier l'app. Cliquez sur **Terminé**, pas sur **Placer dans la corbeille**.
2. Ouvrez **Réglages Système** > **Confidentialité et sécurité** et descendez jusqu'à **Sécurité**.
3. À côté du message sur Claude Nod, cliquez sur **Ouvrir quand même**, puis confirmez. Le bouton reste là environ une heure après votre essai.

Apple décrit ces étapes dans [Ouvrir une app Mac provenant d'un développeur non identifié](https://support.apple.com/fr-fr/guide/mac-help/mh40616/mac). Rien ici ne demande de désactiver Gatekeeper, et il ne faut pas le faire.

## Vérifier votre téléchargement

Chaque version a un fichier `SHA256SUMS.txt`. Dans le dossier qui contient les deux fichiers, lancez :

```sh
shasum -a 256 --check --ignore-missing SHA256SUMS.txt
```

## Mettre à jour

Quittez Claude Nod en choisissant **Laisser actif**, remplacez l'app dans **Applications**, puis rouvrez-la. Vos sessions continuent, et la nouvelle version les reprend. macOS demande à nouveau de confirmer la première ouverture.

## Désinstaller

1. Dans le panneau, cliquez sur **Arrêter**.
2. Si vous avez installé la commande `nod`, ouvrez **Réglages** > **Commande nod** et cliquez sur **Retirer la commande**.
3. Si vous avez activé **Lancer à l'ouverture de session**, désactivez-le.
4. Quittez Claude Nod et placez-le dans la corbeille.
5. Pour effacer aussi ses données, supprimez `~/Library/Application Support/ClaudeNod`, `~/Library/Logs/ClaudeNod` et `~/Library/Preferences/io.github.jawharmed.ClaudeNod.plist`.
