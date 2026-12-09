# Usage Gauge for Claude

Une petite jauge ronde, ouverte en bas, qui montre où tu en es dans la limite
de 5 heures de ton forfait Claude. Elle se remet à zéro toute seule à l'heure
prévue, et le clic affiche aussi la limite de la semaine.

*A small round gauge for your Claude plan's 5-hour limit, in Claude Code and
in the macOS menu bar. The interface is in French.*

> Projet personnel, non officiel : il n'est ni affilié à Anthropic, ni
> approuvé par Anthropic. « Claude » est une marque d'Anthropic.

Le projet a deux parties :

| Partie | Où | Rôle |
| --- | --- | --- |
| **Le mod** (`mod/`) | Claude Code | Affiche la jauge au-dessus de la zone de saisie et enregistre les relevés |
| **L'application** (`app/`) | Barre des menus du Mac | Lit l'utilisation et l'affiche partout, même quand l'application Claude est fermée |

Les deux parties peuvent s'utiliser séparément. Ensemble, l'application affiche
le relevé le plus récent des deux.

## Il faut

- un Mac avec macOS 13 ou plus récent (testé seulement sur macOS 27, puce Apple) ;
- une version de Claude Code qui prend en charge les mods (testé avec la 2.1.330 ;
  cette fonction est récente et peut changer) ;
- un abonnement Claude pour lequel Claude Code indique des limites (testé avec Pro) ;
- pour l'application, les outils de développement d'Apple : `xcode-select --install` ;
- pour la lecture directe, l'application de bureau Claude installée, après avoir
  ouvert au moins une session dans l'onglet Code : la jauge utilise le Claude Code
  fourni avec elle.

## 1. Installer le mod

Dans une session Claude Code ouverte dans un terminal :

```
/plugin install jauge-utilisation --marketplace oAlphq/usage-gauge-for-claude
```

Réponds `y` pour ajouter la marketplace, puis choisis la portée (« user » pour
l'avoir dans toutes tes sessions).

Depuis un shell :

```bash
claude plugin install jauge-utilisation --marketplace oAlphq/usage-gauge-for-claude
```

Dans l'application de bureau, où `/plugin` ne fonctionne pas : clique sur **+**
à côté de la zone de saisie, puis **Plugins**, **Add marketplace** avec
`oAlphq/usage-gauge-for-claude`, puis **Add plugin**.

## 2. Installer l'application

```bash
git clone https://github.com/oAlphq/usage-gauge-for-claude.git
```

```bash
./usage-gauge-for-claude/install.sh
```

Le script compile l'application sur ton Mac, l'installe dans `/Applications`
et la lance à chaque ouverture de session. Pour qu'elle lise les chiffres
elle-même, connecte une fois Claude Code, dans ton navigateur et avec le compte
qui a ton forfait :

```bash
./usage-gauge-for-claude/connect.sh
```

Clique ensuite sur la jauge, puis sur **Actualiser maintenant**. Sans cette
connexion, l'application affiche seulement les relevés du mod.

L'application est signée localement, mais elle n'est pas notariée par Apple.
C'est pour cela que le projet propose de la compiler plutôt que de la
télécharger toute prête.

## À savoir

- **L'application** lance la commande `/usage` de Claude Code au démarrage, puis
  environ toutes les minutes. Cela n'appelle pas le modèle. Elle compte aussi
  l'utilisation du chat et fonctionne avec l'application Claude fermée (testé
  sur un seul Mac). Elle lance seulement un Claude Code signé par Anthropic,
  sans tes réglages ni tes mods.
- **Le mod**, dans une session Claude Code active de l'application de bureau,
  demande les limites du compte à l'application environ toutes les minutes.
  Ailleurs, par exemple dans un terminal, ses chiffres viennent des réponses
  reçues dans Claude Code.
- Le texte de `/usage` et l'outil interne utilisé par le mod (`get_usage`)
  peuvent changer. La jauge garde alors le dernier relevé valide, et le mod
  continue avec les réponses de Claude Code.
- Le menu indique l'âge du relevé et les problèmes de lecture directe. S'il
  affiche « connexion à Claude Code à vérifier », lance `./connect.sh status`
  depuis le dossier du projet, puis `./connect.sh` si Claude Code n'est pas
  connecté. S'il est connecté, le texte de `/usage` a peut-être changé.
- Couleurs : les mêmes que l'app Claude. Bleu, puis orange à partir de 75 % et rouge à partir de 90 %.

## Vie privée

Le mod et l'application ne lisent pas tes identifiants et n'envoient rien
eux-mêmes sur Internet. Claude Code et l'application Claude récupèrent les
chiffres auprès d'Anthropic, chacun avec sa propre connexion. Celle créée par
`connect.sh` est enregistrée et gérée par Claude Code.

Les derniers relevés restent sur ton Mac, dans
`~/Library/Application Support/JaugeUtilisation/` : `reading.json` pour le mod et
`direct.json` pour l'application. Le mod garde aussi le sien dans le stockage de
Claude Code. Un relevé contient seulement le type de chaque limite, son
pourcentage, son heure de remise à zéro, l'heure du relevé et, pour le mod, s'il
vient de l'application Claude.

## Désinstaller

Pour l'application, depuis le dossier du projet :

```bash
./uninstall.sh
```

Pour supprimer aussi la connexion de Claude Code, seulement si tu ne t'en sers
pas ailleurs (par exemple dans un terminal) :

```bash
./connect.sh logout
```

Pour le mod :

```bash
claude plugin uninstall jauge-utilisation
```

## Licence

[MIT](LICENSE)
