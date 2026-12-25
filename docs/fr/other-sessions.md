# Autres sessions

Le panneau montre aussi les sessions Claude Code que Claude Nod n'a pas lancées. Vous pouvez les voir, pas les terminer : un clic ne peut pas interrompre votre travail dans un terminal.

## Sur ce Mac

**Autres sessions sur ce Mac** liste les sessions ouvertes dans un terminal ou une autre app, avec leur dossier, leur durée, leur mémoire et leur activité. Il n'y a rien à régler, et la liste disparaît quand elle est vide. Le total en haut du panneau ne les compte pas.

La liste vient de `claude agents --json`. Claude Nod ne lance cette commande que lorsque le panneau est ouvert.

## Sur un serveur

Claude Nod peut aussi lister les sessions d'un autre ordinateur, par SSH :

1. Vérifiez que ceci marche dans un terminal sans demander de mot de passe : `ssh my-server claude --version`. La commande `claude` peut être introuvable ici alors que Claude Nod la trouve, car il cherche aussi aux emplacements habituels.
2. Ouvrez **Réglages** > **Sessions d'un serveur** et activez **Afficher les sessions d'un serveur**.
3. Saisissez le serveur comme vous le tapez après `ssh`, puis cliquez sur **Vérifier maintenant**.

Claude Nod se connecte quand vous ouvrez le panneau, au plus toutes les 30 secondes, et quand vous cliquez sur la flèche ronde. Il utilise votre configuration SSH et votre clé, sans les enregistrer.

### Si votre clé a une phrase secrète

Claude Nod ne peut pas la taper. Chargez la clé une fois, et laissez macOS garder la phrase secrète dans votre trousseau :

```sh
ssh-add --apple-use-keychain ~/.ssh/id_ed25519
```

Après un redémarrage du Mac, rechargez-la avec `ssh-add --apple-load-keychain`.

### Messages

| Message | Que faire |
| --- | --- |
| Le serveur a refusé la connexion | Chargez votre clé comme ci-dessus, puis cliquez sur la flèche ronde. Claude Nod ne réessaie pas tout seul, car certains serveurs bloquent une adresse après plusieurs échecs |
| Ce serveur n'est pas encore approuvé | Connectez-vous une fois avec `ssh` dans le Terminal et vérifiez son empreinte. Si vous l'aviez déjà approuvé, son identité a changé : cherchez pourquoi avant d'accepter |
| Le serveur est injoignable | Vérifiez son adresse, votre réseau ou votre VPN |
| La commande claude est introuvable sur le serveur | Installez-y Claude Code, pour l'utilisateur avec lequel vous vous connectez |
| Claude Code n'a pas pu lister ses sessions | Lancez `claude update` sur le serveur |
