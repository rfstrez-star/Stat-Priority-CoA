# <img src="images/icone.png" width="40" alt=""> CoA Stat Priority by Strez

Addon World of Warcraft pour **Ascension – Conquest of Azeroth** (client 3.3.5a, Interface 30300).

Il détecte votre classe et votre spécialisation, explique **quelles stats privilégier**, et indique pour chaque objet s'il est **meilleur que celui que vous portez**.

![Panneau des stats et priorités en jeu](images/apercu.jpg)

## Fonctionnalités

- **Priorités de stats** pour les 21 classes et 70 spécialisations de CoA, détectées automatiquement.
- **Panneau** : vos stats, l'ordre des priorités, l'utilité de chaque stat, les plafonds à atteindre et un conseil « À faire maintenant ».
- **Gain en %** dans l'infobulle de chaque objet équipable, avec le détail des stats gagnées et perdues.
- **Fenêtre de butin** : le gain est écrit sur chaque pièce d'équipement, sans la survoler. Compatible avec la fenêtre d'origine et avec DragonUI.
- **Alerte** quand un objet de vos sacs est meilleur que celui que vous portez, hors combat et une seule fois par connexion.
- Les objets que votre classe ne peut pas porter sont signalés « non portable ».
- Bouton autour de la minimap : **clic gauche** panneau, **clic droit** résumé, **Maj + clic** objets meilleurs dans les sacs, **glisser** pour le déplacer.
- Noms d'objets en français si [CoA Translate](https://github.com/rfstrez-star/CoA-Traduction-FR-By-Strez) est installé.

### Le gain dans l'infobulle

Chaque objet est comparé à celui que vous portez. Un anneau est comparé à vos deux anneaux.

![Gain en % et stats gagnées ou perdues dans l'infobulle d'un anneau](images/infobulle.jpg)

### L'alerte d'objet meilleur

![Alerte : un objet des sacs est meilleur que celui porté](images/alerte.jpg)

### Le petit résumé

![Résumé des priorités de la spécialisation](images/resume.jpg)

## Installation

1. Téléchargez **[CoAStatPriority.zip](https://github.com/rfstrez-star/Stat-Priority-CoA/raw/main/CoAStatPriority.zip)** (fichier `CoAStatPriority.zip` à la racine du dépôt).
2. Décompressez-le dans le dossier `Interface\AddOns\` du jeu.
3. Vérifiez que vous obtenez `Interface\AddOns\CoAStatPriority\CoAStatPriority.toc`.
4. Relancez le jeu (un `/reload` ne suffit pas pour un nouvel addon) et cochez **CoA Stat Priority by Strez** dans la liste des addons.
5. Tapez `/coastats panneau` ou cliquez sur le bouton de la minimap.

> **Important :** le dossier doit s'appeler exactement `CoAStatPriority`. N'utilisez pas le bouton **Code → Download ZIP** de GitHub : il donne un dossier en trop et l'addon n'apparaît pas.

## Commandes

| Commande | Effet |
| --- | --- |
| `/coastats` | Afficher ou masquer le petit résumé |
| `/coastats panneau` | Afficher ou masquer le panneau complet |
| `/coastats sacs` | Objets de vos sacs meilleurs que ceux que vous portez |
| `/coastats alerte` | Activer ou couper l'alerte d'objet meilleur |
| `/coastats bulle` | Activer ou couper le gain dans les infobulles et le butin |
| `/coastats minicarte` | Afficher ou masquer le bouton de la minimap |

## Bon à savoir

- Le gain en % **compare la valeur de deux pièces** pour votre spé. Ce n'est pas un gain de dégâts sur le personnage.
- Le poids de chaque stat est **estimé d'après son rang** dans les priorités, pas simulé.
- Les effets spéciaux, les bonus d'ensemble et la puissance JcE ne comptent pas dans le calcul. L'alerte ne propose donc un bijou ou une relique que si l'emplacement est vide.
- Les plafonds affichés visent les boss de raid.
- L'ordre des priorités vient de la communauté : [ascensionsidekick.com](https://ascensionsidekick.com), relevé de juillet 2026.

## English

**CoA Stat Priority by Strez** detects your class and spec on Ascension – Conquest of Azeroth (client 3.3.5a), explains which stats to favour, and shows how much better or worse each item is than the one you wear. The interface is in French only.

- **Install:** download **[CoAStatPriority.zip](https://github.com/rfstrez-star/Stat-Priority-CoA/raw/main/CoAStatPriority.zip)** and extract it into `Interface\AddOns`. You must end up with `Interface\AddOns\CoAStatPriority\CoAStatPriority.toc`, then restart the game.
- **Panel:** `/coastats panneau`, or left-click the minimap button.
- **% gain** in item tooltips and in the loot window, plus an alert when an item in your bags is better. It compares the value of two items for your spec, not your total damage.
- Stat weights are estimated from the community priority order ([ascensionsidekick.com](https://ascensionsidekick.com), July 2026), not simulated.

---

## Contact & autres addons / Contact & other addons

- **Contact :** [addons.coa.strez@gmail.com](mailto:addons.coa.strez@gmail.com)
- **Nos addons CoA / Our CoA addons:**
  - [Stones of Retreat CoA](https://github.com/rfstrez-star/Stones-of-Retreat-CoA) : pierres de retraite / Stones of Retreat
  - [CoA Translate by Strez](https://github.com/rfstrez-star/CoA-Traduction-FR-By-Strez) : traduction du jeu (FR, DE, ES, RU, IT, PT) / game translation
  - [Bazaar Token / Jetons du Bazar](https://github.com/rfstrez-star/Jetons-du-Bazar-CoA) : suivi des jetons du Bazar / Bazaar token tracker
  - [Tous les dépôts / All repositories](https://github.com/rfstrez-star?tab=repositories)
