# Architecture

## Vue d'ensemble

```mermaid
flowchart LR
    phone["App Claude<br/>sur le téléphone"] <--> api["API Anthropic"]
    api <--> server
    subgraph mac["Votre Mac"]
        app["Claude Nod<br/>(barre des menus)"] -- "écrit et démarre<br/>un LaunchAgent" --> launchd
        launchd --> server["claude remote-control<br/>(un par dossier)"]
        server --> sessions["Sessions Claude Code"]
        server -- sortie --> log["Fichier de log"]
        log -- "événements fichier" --> app
        nod["commande nod"] -- "socket privé" --> app
    end
```

Claude Nod ne parle pas à Claude. Il démarre le serveur de Claude Code et le surveille.

## Pourquoi launchd

Chaque serveur est un LaunchAgent : son parent est launchd, pas l'app. Si l'app plante ou se ferme, les sessions continuent. À sa réouverture, l'app retrouve les serveurs et les reprend.

`RunAtLoad` et `KeepAlive` sont désactivés exprès. C'est l'app qui décide de relancer, car elle doit vérifier qu'aucun autre serveur n'utilise le dossier, attendre plus longtemps après chaque plantage, et s'arrêter quand l'utilisateur doit agir.

## Modules

| Module | Rôle |
| --- | --- |
| `NodCore` | Toutes les décisions, sans interface : serveurs, lecture des sorties, politique de relance, limites de `nod`, historique, comparaison de versions |
| `ClaudeNod` | L'app : barre des menus, panneau, fenêtres, et ce que fournit macOS (réseau, veille, batterie, notifications) |
| `nod` | Une petite commande qui envoie une demande à l'app et affiche la réponse |

`ServerManager` est au centre. Il reçoit launchd, la table des processus, Claude Code et l'horloge à travers des protocoles, ce qui permet aux tests de les remplacer.

## Vie d'un serveur

1. Vérifications : le dossier existe, `claude` est assez récent et connecté, aucun autre serveur n'utilise ce dossier.
2. L'app écrit le LaunchAgent, le charge et le démarre.
3. Elle lit le log à mesure qu'il grandit. « Connected » signifie actif. Les erreurs connues deviennent un message avec une action.
4. Après un arrêt imprévu, elle attend 5 s, 15 s, 1 min, puis 3 min. Au cinquième échec de suite, elle abandonne et envoie une notification. Dix minutes de fonctionnement remettent le compteur à zéro.
5. Si Claude est injoignable, ce n'est pas un échec : le serveur attend le réseau.

## Rester léger

Rien n'interroge le système en boucle quand le panneau est fermé. L'app réagit à des événements : un log qui grandit, un processus qui démarre ou s'arrête, le réseau, le réveil, la source d'alimentation. Une seule minuterie se déclenche toutes les 5 minutes, uniquement si un serveur est actif, pour noter la mémoire et limiter les logs. Les fenêtres et le panneau sont créés à l'ouverture et libérés à la fermeture.

## Sessions

Chaque session est un processus enfant du serveur, avec son identifiant dans ses arguments. Cela donne une liste, une durée et une mémoire fiables. Les noms et l'activité viennent de `claude agents --json`, l'interface que Claude Code documente pour les scripts.

## Le socket de nod

`nod` et l'app communiquent par un socket Unix que seul votre utilisateur peut ouvrir. L'app vérifie aussi l'utilisateur de chaque connexion. Une demande contient une action, un dossier et le répertoire d'où elle vient, rien d'autre : il n'existe aucun moyen de demander un mode de permission.
