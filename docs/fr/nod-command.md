# La commande nod

Depuis une session sur votre téléphone, vous pouvez demander à Claude d'ouvrir un autre projet de votre Mac. Claude lance `nod start`, et le projet apparaît dans l'app Claude.

## L'activer

La commande est désactivée par défaut.

1. Ouvrez **Réglages** > **Commande nod** et activez **Autoriser la commande nod**. Cela ajoute un lien dans `~/.local/bin/nod`.
2. Cliquez sur **Autoriser un dossier…** et choisissez le dossier qui contient vos projets.

Si votre terminal ne trouve pas `nod`, ajoutez `~/.local/bin` à votre `PATH`.

## L'utiliser

```sh
nod start my-app    # un nom dans un dossier autorisé, ou un chemin
nod stop my-app
nod status
```

Sur votre téléphone, il suffit d'écrire : « Lance `nod start my-app` et donne-moi le lien. »

Pour que Claude connaisse la commande partout, ajoutez ceci à votre propre `~/.claude/CLAUDE.md` :

```markdown
Pour ouvrir Remote Control dans un autre projet de ce Mac, lance `nod start <dossier>`.
`nod status` montre les dossiers déjà présents dans Claude Nod. `nod stop <dossier>` en arrête un.
```

## Limites

- `nod` n'ouvre que des dossiers situés **à l'intérieur** de ceux que vous autorisez, jamais un dossier autorisé lui-même. Les liens et les `..` sont résolus d'abord : ils ne permettent pas d'en sortir.
- `nod` ne peut pas approuver un dossier. Claude Code demande votre accord sur le Mac la première fois, sauf dans un sous-dossier d'un dossier approuvé, s'il n'est pas lui-même un dépôt git. Claude Code lui fait alors déjà confiance, y compris aux commandes de ses réglages `.claude`.
- `nod stop` n'interrompt jamais Claude pendant qu'il travaille.
- `nod` ne peut pas changer un mode de permission. Un nouveau projet utilise la validation manuelle, et un projet de votre liste garde ses réglages.
- Un dossier ouvert par `nod` s'arrête après une heure sans activité. Vous pouvez changer cette durée dans les réglages. Elle est approximative : Claude Nod vérifie toutes les 5 minutes.
- Un dossier absent de votre liste quitte le panneau une fois arrêté.

## Codes de sortie

| Code | Signification |
| --- | --- |
| 0 | C'est fait |
| 1 | Refus ou échec : le message dit pourquoi |
| 64 | Arguments incorrects |
| 69 | Claude Nod ne répond pas, ou la commande est désactivée |
