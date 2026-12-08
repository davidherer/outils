# Les outils du poste

Deux outils pour travailler sur un Mac comme au studio :

- **terminaux** : vos terminaux dans le navigateur, sur http://127.0.0.1:3050. Des onglets
  nommés et colorés, rangés par projet, qui survivent à la fermeture du navigateur. Une
  conversation Claude Code arrêtée se reprend d'un clic.
- **miroir** : tout ce qui est dans `~/projects` est recopié en continu dans votre Proton
  Drive, sous « Mes fichiers/projects ». La copie va dans un seul sens : le Mac fait foi.

## Installer

Dans l'app Terminal, coller cette ligne puis Entrée :

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/davidherer/outils/main/installer.sh)"
```

Le script range aussi `~/projects` comme au studio (dossiers, notes pour Claude, dépôts
auxquels vous avez accès). Il installe ce qui manque et vous demande trois choses en chemin :

1. le mot de passe de votre session du Mac, pour Homebrew, s'il n'est pas déjà là ;
2. de vous connecter à GitHub, avec un code à recopier dans la page qui s'ouvre ;
3. de vous connecter à Proton, dans la page qui s'ouvre. Si le Mac demande l'accès au
   trousseau, répondre « Toujours autoriser ».

À la fin, terminaux s'ouvre dans le navigateur. Les deux outils démarrent ensuite seuls
avec le Mac.

Avant de lancer le script, accepter les invitations GitHub aux dépôts
`manille-studio/terminaux`, `manille-studio/miroir` et `manille-studio/arborescence` :
sans elles, il s'arrête et le dit.

## Mettre à jour

```sh
~/outils/installer.sh
```

## Le bouton vers un site (facultatif)

Quand un terminal fait tourner un serveur de dev, son onglet affiche un bouton « ↗ 3000 ».
Avec l'extension, ce bouton range le site dans un groupe d'onglets au nom du projet. Pour
l'installer dans Brave ou Chrome : ouvrir `brave://extensions` (ou `chrome://extensions`),
activer « Mode développeur », puis « Charger l'extension non empaquetée » et choisir le
dossier `~/outils/terminaux/extension`.

## Si quelque chose ne va pas

- terminaux ne répond pas : `cd ~/outils/terminaux && pnpm service restart`.
- miroir : `~/outils/miroir/release/miroir status`, et son journal dans
  `~/Library/Logs/miroir/miroir.log`.
