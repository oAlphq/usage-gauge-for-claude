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
| **L'application** (`app/`) | Barre des menus du Mac | Affiche le dernier relevé, visible partout |

L'application a besoin du mod : sans lui, elle affiche « – ».

## Il faut

- un Mac avec macOS 13 ou plus récent (testé seulement sur macOS 27, puce Apple) ;
- une version de Claude Code qui prend en charge les mods (testé avec la 2.1.330 ;
  cette fonction est récente et peut changer) ;
- un abonnement Claude pour lequel Claude Code indique des limites (testé avec Pro) ;
- pour l'application, les outils de développement d'Apple : `xcode-select --install`.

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
et la lance à chaque ouverture de session. Le pourcentage apparaît dès que le
mod, actif dans une session Claude Code, a fait un premier relevé.

L'application est signée localement, mais elle n'est pas notariée par Apple.
C'est pour cela que le projet propose de la compiler plutôt que de la
télécharger toute prête.

## À savoir

- **Dans l'application de bureau Claude**, le mod demande les limites du compte
  à l'application environ toutes les minutes, sans envoyer de message à Claude.
  L'utilisation du chat est donc comptée aussi (testé sur un seul Mac). Il faut
  qu'au moins une session Claude Code avec le mod reste active dans
  l'application : sinon, les chiffres ne se mettent plus à jour.
- **Si cette lecture n'est pas disponible**, par exemple si Claude Code est
  utilisé seul dans un terminal, les chiffres viennent des réponses reçues dans
  Claude Code. Ce que tu utilises ailleurs n'apparaît alors qu'après la
  prochaine réponse.
- Cette lecture utilise un outil interne de l'application Claude (`get_usage`).
  Il peut changer ou disparaître : la jauge continuerait alors avec les réponses
  de Claude Code.
- Le menu indique l'âge du relevé. S'il continue d'augmenter, ouvre une session
  Claude Code ; si cela ne suffit pas, envoies-y un message.
- Couleurs : orange, puis jaune à partir de 80 % et rouge à partir de 95 %.

## Vie privée

Le mod et l'application n'ont pas accès à tes identifiants et n'envoient rien
eux-mêmes sur Internet. Quand c'est possible, le mod demande les chiffres à
l'application Claude, qui les lit avec sa propre connexion. Le mod garde son
dernier relevé dans le stockage de Claude Code et
l'écrit dans un fichier local, que l'application lit :
`~/Library/Application Support/JaugeUtilisation/reading.json`. Un relevé contient
seulement le type de chaque limite, son pourcentage, son heure de remise à zéro,
l'heure du relevé et, quand il vient de l'application Claude, cette source.

## Désinstaller

Pour l'application, depuis le dossier du projet :

```bash
./uninstall.sh
```

Pour le mod :

```bash
claude plugin uninstall jauge-utilisation
```

## Licence

[MIT](LICENSE)
