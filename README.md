# petit-animal

Un petit animal (axolotl, chat, dragon ou fantôme) qui vit dans la Dynamic Island.
On le nourrit et on joue avec lui
depuis l'île, l'écran verrouillé ou l'appli.

- iOS 17 ou plus récent
- `Shared/` : l'état de l'animal, ses boutons et son dessin
- `remote.json` : les réglages à distance
- `Widget/` : la Dynamic Island et l'écran verrouillé
- `App/` : l'appli

## Installer

1. Onglet **Actions**, dernière compilation réussie, télécharger **PetitAnimal**.
2. Dézipper pour obtenir `PetitAnimal.ipa`, qui n'est pas signé.
3. L'installer avec un outil de sideload (Sideloadly, AltStore) et un identifiant Apple.

Avec un compte Apple gratuit, l'appli est à réinstaller tous les 7 jours.
iOS retire l'animal de l'île au bout de 8 heures : rouvrir l'appli le relance.

## Changer Axo à distance

L'appli lit `remote.json` sur la branche `axolotl` à chaque ouverture. Un champ à `null` garde la valeur normale.

- `species` : `axolotl`, `chat`, `pingouin`, `dragon`, `fantome`, `panda`
- `accessory` : `aucun`, `echarpe`, `noeud`, `fleur`, `chapeau`, `lunettes`, `casque`, `couronne`, `aureole`
- `revision` : à augmenter pour que `species` et `accessory` remplacent le choix fait dans l'appli
- `skin`, `accent`, `waterTop`, `waterBottom` : couleurs `#RRGGBB`
- `dailyFood` : portions offertes chaque jour, `mealSize` : part du ventre remplie par une portion
- `coinsPerPortion` : pièces par portion gagnée
- `dailyCoins` : pièces gagnables par jour
- `missionCoins`, `recordCoins` : bonus de la mission du jour et d'un record
- `chestPrice` : prix d'une caisse en pièces, 0 pour les retirer
- `soon` : nom du skin annoncé, vide pour cacher la case
- `deathHours` : heures le ventre vide avant la mort (24 au minimum)
- `prices` : prix de la boutique, par exemple `{"chat": 100, "or": 500}`
- `phrases` : 28 caractères au plus

GitHub peut mettre quelques minutes à servir la nouvelle version du fichier.
