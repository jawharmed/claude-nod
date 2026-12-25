# Dossiers et permissions

## Un serveur par dossier

Claude Code fait tourner un serveur Remote Control par dossier. Un serveur seul est léger, mais chaque session utilisée coûte de la mémoire : voir les mesures dans le [README](../../README.fr.md#mémoire-et-processeur). Claude Nod vous prévient au-delà de 4 dossiers.

Si tous vos projets sont dans un même dossier, démarrez ce dossier : Claude peut travailler dans ses sous-dossiers. Démarrez un projet à part quand vous voulez ses propres sessions, permissions ou worktrees git.

Deux serveurs ne peuvent pas partager un dossier. Si un `claude remote-control` y tourne déjà dans un terminal, Claude Nod vous le dit au lieu d'en lancer un second.

## Des sessions à la demande

Claude Code ouvre une session dès qu'un serveur démarre, avant que vous en ayez besoin. Claude Nod termine cette session si elle est inactive, et le premier message envoyé depuis votre téléphone la relance. La première réponse prend quelques secondes de plus.

Pour garder une session toujours prête, désactivez **Démarrer les sessions à la demande** dans **Réglages** > **Général**. Une session que vous avez utilisée reste ouverte jusqu'à ce que vous la terminiez avec ✕ ou que vous arrêtiez le dossier.

## Réglages de chaque dossier

Ouvrez **Réglages** > **Dossiers**. Les changements s'appliquent au prochain démarrage du dossier.

| Réglage | Effet |
| --- | --- |
| Claude demande avant d'agir | Le mode de permission des nouvelles sessions |
| Nouvelles sessions | Dans le même dossier, chacune dans son worktree git, ou aucune (une seule session) |
| Nombre maximal de sessions | De 1 à 32 en même temps |
| Préfixe du nom des sessions | Début des noms sur votre téléphone. Par défaut : le nom du dossier |

## Modes de permission

| Dans Claude Nod | Dans Claude Code | Comportement |
| --- | --- | --- |
| À chaque fois (recommandé) | `default` | Vous approuvez les commandes et les modifications de fichiers |
| Sauf pour modifier des fichiers | `acceptEdits` | Claude modifie les fichiers sans demander |
| Plan seulement | `plan` | Claude propose un plan et ne change rien sans votre accord |
| Contrôle automatique | `auto` | Claude Code contrôle lui-même les actions et bloque celles à risque |
| Jamais, refuser à la place | `dontAsk` | Claude ne fait que ce que vos règles autorisent déjà |

Claude Nod envoie toujours le mode que vous avez choisi, car Claude Code peut en utiliser un autre par défaut. `bypassPermissions` n'est pas proposé, et Claude Nod l'ignore si quelqu'un l'écrit dans son fichier de réglages.

## Faire confiance à un dossier

Claude Code demande si vous faites confiance à un dossier avant d'y travailler. Vous seul pouvez répondre, dans un terminal que Claude Nod ouvre pour vous. Claude Nod n'écrit jamais dans les fichiers de Claude Code.

Claude Code ne peut pas travailler directement dans votre dossier de départ. Choisissez un dossier à l'intérieur.
