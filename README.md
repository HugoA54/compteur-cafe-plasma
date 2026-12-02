# ☕ Compteur de café

Un widget KDE Plasma 6 pour compter tes cafés de la journée. Un clic par café, et il te prévient quand tu abuses.

## Fonctionnalités

- **Un clic = un café** (clic molette pour annuler le dernier ajout), avec animations
- **Autres boissons** (Monster, Red Bull, Coca, thé ou n'importe quel nombre de mg) : la caféine est convertie toute seule en équivalent café (80 mg = 1 café)
- **Messages qui évoluent** selon le nombre de cafés bus
- **Notification** quand tu dépasses ta limite du jour (4 par défaut)
- **Menu clic droit** : retirer un café, statistiques, remise à zéro
- **Tableau de bord de statistiques** :
  - vue d'ensemble : total, moyennes, record, jours au-dessus de la limite
  - tendances sur 7 jours, la semaine et le mois
  - graphique des 30 derniers jours et calendrier sur 18 semaines
  - répartition par jour de la semaine et par nombre de cafés
  - séries de jours avec café et sans dépasser la limite
  - horaires : premier et dernier café, heure de pointe
  - estimation de la caféine consommée (≈ 80 mg par café, mg réels pour les autres boissons)

## Installation

```bash
git clone https://github.com/HugoA54/compteur-cafe-plasma.git ~/.local/share/plasma/plasmoids/fr.hugo.cafe
kquitapp6 plasmashell && kstart plasmashell
```

Ajoute ensuite le widget **Compteur de café** dans ta barre des tâches ou sur ton bureau (clic droit → *Ajouter des composants graphiques*).

## Structure

```
metadata.json            Métadonnées du widget
contents/config/main.xml Configuration (historique, horaires, limite)
contents/ui/main.qml     Interface
contents/ui/stats.js     Calcul des statistiques (JS pur, testable avec node)
```

## Licence

GPL-3.0 ou ultérieure, voir [LICENSE](LICENSE).
