# Tableau de bord

<img src="../images/dashboard-fr.png" width="760" alt="Le tableau de bord : temps d'activité, sessions et pic de mémoire, puis un graphique pour chacun">

Cliquez sur **Tableau de bord** dans le panneau. Il montre les 7, 30 ou 90 derniers jours :

- **Temps d'activité** : heures avec au moins un serveur actif. Deux serveurs en même temps comptent une fois.
- **Sessions** : nombre de sessions démarrées, par jour et par projet. Une session qui revient après un redémarrage compte une fois.
- **Mémoire** : total des serveurs et de leurs sessions, mesuré toutes les 5 minutes.

## Bon à savoir

- Claude Code ouvre une session dès qu'un serveur démarre. Elle compte, même si vous n'y écrivez jamais.
- Rien n'est enregistré quand Claude Nod est fermé, même si des serveurs tournent encore.
- La mémoire est celle que le Moniteur d'activité appelle « Mémoire ». D'autres outils affichent un chiffre plus élevé, car ils comptent aussi la mémoire partagée entre processus.

## Vos données

L'historique reste sur ce Mac, dans `~/Library/Application Support/ClaudeNod/history.jsonl`. Il contient des dates, des noms de dossiers, des identifiants de session et des mesures de mémoire. Il ne contient ni message, ni nom de fichier, ni chemin complet.

Les événements de plus de 90 jours sont supprimés. Pour tout effacer, cliquez sur la corbeille du tableau de bord ou sur **Effacer l'historique…** dans **Réglages** > **Sécurité et confidentialité**.
