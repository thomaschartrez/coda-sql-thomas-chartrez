# Description fonctionnelle

## Ce que la base doit permettre
- Enregistrer les cinémas et leurs salles.
- Enregistrer les films.
- Programmer des séances (film, salle, heure de début, prix).
- Consulter le programme d'un cinéma.

## Entités et règles métier
<!-- Une règle par ligne, écrite comme un gérant de cinéma la dirait. -->
- Un cinéma a un nom et une adresse.
- Une salle appartient à un seul cinéma.
- Une salle a au moins une place.
- Un film a un titre, un genre et une durée.
- Une séance a une heure de début.
- Une séance a un prix.
- Une séance a lieu dans une et une seule salle.
- Une séance projette un film.
- un genre a un nom
## Hypothèses
<!-- Ce que le sujet ne dit pas et que vous avez décidé. Une hypothèse = une
     phrase + pourquoi. Exemple : « Une séance ne projette qu'un film : les
     doubles programmes sont hors sujet. » -->
- Un cinéma a au moins une salle : sans salle, il ne peut proposer aucune séance.
- Le prix d'une séance est positif ou nul : un prix négatif n'a pas de sens, mais une séance peut être gratuite.
- Une séance ne projette qu'un seul film : les doubles programmes sont hors sujet.
- une seance est soit passées, en cours, ou a venir
- deux cinemas ne peuvent pas avoir la meme adresse
- une seance a un nombre de place reserver positif
- une salle n a qu une seance a la fois
- un genre est unique

## Limites connues
<!-- Ce que votre modèle ne gère pas (encore). -->
- Les restrictions d'âge des films ne sont pas gérées.
- Les réductions ne sont pas gérées.
- une seance a un nombre de places plus petit que la place de la salle

