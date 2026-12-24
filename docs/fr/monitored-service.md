# Service surveillé

Claude Nod peut afficher une ligne de plus dans son panneau : si un de vos services web répond, et s'il est à jour. C'est facultatif et désactivé par défaut. Un serveur à la maison ou un outil auto-hébergé sont des usages typiques.

## Le configurer

Ouvrez **Réglages** > **Service surveillé**, activez-le, puis remplissez :

| Champ | Exemple |
| --- | --- |
| Nom | `Serveur maison` |
| Adresse | `https://service.example/health` |
| Champ de la version | `version`, ou `build.version` s'il est imbriqué |
| Dépôt GitHub | `owner/name` |

L'adresse doit renvoyer du JSON pour que la version soit lue :

```json
{ "status": "ok", "build": { "version": "1.0.7" } }
```

Sans version ou sans dépôt, la ligne dit seulement si le service répond.

## Comment les versions sont comparées

Claude Nod cherche la dernière version stable sur GitHub, par **date de publication**. Il comprend ainsi un projet qui change de numérotation, par exemple de `v2026.9.24` à `v1.0.8` : la seconde est plus récente même si son numéro est plus petit.

Si votre version n'a jamais été publiée sur GitHub, Claude Nod compare les numéros. S'ils ne suivent pas le même schéma, il ne devine pas et affiche seulement **Joignable**.

## Usage du réseau

Claude Nod vérifie toutes les 3, 6, 12 ou 24 heures, et quand vous cliquez sur la flèche ronde. Il contacte l'adresse que vous avez saisie et `api.github.com`, sans compte ni cookie. Ce sont ses seules requêtes réseau.

Si le service est sur votre réseau local, macOS demande une autorisation la première fois.
