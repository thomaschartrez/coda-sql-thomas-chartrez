# Projet SQL — Cinémas de Dijon

Module SQL, CODA, 1re année. Projet individuel.

## Le besoin

Un site regroupe les programmes des cinémas de Dijon. Il doit répondre à
des questions comme « quelle séance a fait salle comble cette semaine ? »
ou « quels films peut-on voir à moins de 7 € ? ».

Vous concevez la base : le modèle, les contraintes, les données, puis les
requêtes. Le modèle est libre. Seules trois vues sont imposées (le
« contrat » plus bas) : c'est par elles que vos résultats sont vérifiés.

## Règles métier

- Un cinéma a un nom unique et une adresse. Un cinéma peut n'avoir aucune
  séance programmée.
- Un cinéma a une ou plusieurs salles. Une salle a un nom unique dans son
  cinéma (« Salle 1 » peut exister dans deux cinémas) et une capacité en
  places.
- Un film a un titre (qui l'identifie), un genre (Comédie, Drame,
  Animation...), une durée en minutes et une année de sortie. Le genre
  n'est pas le film.
- Une **séance** : un film, projeté dans une salle, à une date et une heure
  de début. Une salle ne commence pas deux séances au même moment.
- Une séance a un prix plein, connu ou **à confirmer** (inconnu). Une
  séance à prix inconnu reste programmée.
- Une séance a un nombre de places vendues, entre 0 et la capacité de la
  salle.
- On garde les séances passées et on enregistre les séances futures.
<!--
- Règle ajoutée par le site après la rédaction du sujet : chaque film porte
  un code CCD (référence Cinémas Côte-d'Or), 6 caractères, obligatoire et
  unique, dans la colonne `code_ccd` de la table des films. Il figure dans
  le modèle, le diagramme et la description.
-->

## Définitions utilisées par les questions

- **Semaine de référence** : du lundi 11 au dimanche 17 janvier 2027.
- **Séance de la semaine** : `debut >= '2027-01-11'` et
  `debut < '2027-01-18'`. Attention : `debut` contient une heure.
- **Taux de remplissage** : `places_vendues * 100 / capacite`, en %, avec
  des décimales (pas de division entière).
- **Prix inconnu** : exclu des calculs de prix ; la séance compte comme
  programmée.

## Les questions (fichier `queries.sql`)

| | Question | Colonnes, dans cet ordre |
|---|---|---|
| Q1 | Pour **chaque cinéma**, le nombre de séances de la semaine et leur prix moyen (prix connus), arrondi à 2 décimales. Un cinéma sans séance dans la semaine apparaît avec 0 et une valeur vide (NULL). | `cinema, nb_seances, prix_moyen` |
| Q2 | La séance de la semaine la **moins** remplie, **avec tous les ex æquo**. Taux arrondi à 2 décimales. | `cinema, salle, film, debut, taux_remplissage` |
| Q3 | Les films projetés dans la semaine dans **au moins 3 cinémas différents**, triés par nombre de cinémas décroissant puis par titre. | `film, nb_cinemas` |
| Q4 | Les films qui n'ont **aucune** séance dans la semaine à un prix inférieur à 7 €, **y compris les films sans séance dans la semaine**. | `film` |
| Q5 | Les 3 films qui ont vendu le plus de places dans la semaine, **ex æquo de la 3e place compris**. | `film, places_vendues` |

## Le contrat : trois vues obligatoires (dans `schema.sql`)

| Vue | Colonnes | Une ligne = |
|---|---|---|
| `v_cinema` | `cinema` | un cinéma |
| `v_film` | `film`, `genre`, `duree_min` | un film |
| `v_seance` | `cinema`, `salle`, `film`, `debut`, `capacite`, `places_vendues`, `prix` | une séance (passées et futures comprises) |

`debut` est une date avec heure (`timestamp`), `prix` est vide (NULL) quand
il est inconnu, `capacite` est celle de la salle de la séance.

Vos requêtes Q1 à Q5 peuvent utiliser vos tables ou ces vues.

## Ce que vos données doivent contenir

Pas besoin de volume : il faut des cas qui piègent les requêtes fausses.
Au moins 4 cinémas, 10 films, 3 genres, et :

- un cinéma sans séance dans la semaine, un film sans séance dans la semaine ;
- une séance à prix inconnu ;
- une séance le dimanche 17 janvier après 20 h ;
- une séance avant la semaine, une séance après ;
- une séance complète dans la semaine ;
- un film projeté dans au moins 3 cinémas dans la semaine ;
- deux séances ex æquo au taux de remplissage le plus bas.

## Livrables (ce dépôt, sur la branche `main`)

| Fichier | Contenu |
|---|---|
| `docs/description.md` | Description fonctionnelle, règles, **hypothèses** et limites |
| `docs/diagramme.md` | Diagramme entité-relation (Mermaid) et cardinalités |
| `schema.sql` | Tables, contraintes, les trois vues |
| `seed.sql` | Données |
| `queries.sql` | Q1 à Q5, une requête par marqueur `-- Qn` |
| `tests.sql` | Au moins 6 contre-exemples `-- @refuse` et des exemples `-- @accepte` |
| `docs/ia.md` | Une proposition d'IA que vous avez vérifiée, corrigée ou rejetée |
| `README.md` | Ce fichier ; ajoutez en bas vos nom, prénom et groupe |

## Vérifier avant de rendre

```bash
bash .verif/verifier.sh
```

Le script démarre un PostgreSQL 18 jetable dans Docker, exécute
`schema.sql` puis `seed.sql` (arrêt à la première erreur), vos
contraintes et vos contre-exemples, les cas métier présents dans vos
données, puis Q1 à Q5 : chaque requête doit s'exécuter et rendre les
colonnes demandées. La même vérification tourne à chaque `git push`
(onglet Actions de GitHub). Si un fichier n'est pas commité, elle le dit.

Ce script vous donne un score provisoire sur 4. La justesse de Q1 à Q5 et
deux des cas métier sont vérifiés à la correction : les résultats attendus
sont alors recalculés sur **vos** vues et **vos** données, et comparés à ce
que rendent vos requêtes. Une requête qui s'exécute n'est donc pas
forcément juste : testez-la sur vos cas limites.

Pour tester vos fichiers à la main dans l'environnement du cours :

```sql
-- depuis psql, dans une base vide (CREATE DATABASE projet; \c projet)
\i schema.sql
\i seed.sql
\i queries.sql
```

## Rendre le projet

1. Créez votre dépôt depuis ce modèle : bouton **Use this template** ›
   *Create a new repository*. Il peut être privé.
2. Dans votre dépôt : *Settings* › *Collaborators* › *Add people* :
   invitez **lgauthier1**.
3. Travaillez sur la branche `main` et poussez régulièrement.

Ce qui est corrigé : l'état de `main` à la date limite (annoncée en cours).
Les commits poussés après ne sont pas pris en compte.

## Barème (20 points)

**Automatique, 10 points** (le script vous en donne 4 ; les 6 autres sont calculés à la correction) :

| Points | Vérification |
|---|---|
| 1 | `schema.sql` s'exécute sans erreur |
| 1 | `seed.sql` s'exécute sans erreur |
| 1 | Contraintes : clé primaire sur chaque table, au moins 3 FK, 3 CHECK, 2 UNIQUE |
| 1 | `tests.sql` : au moins 6 contre-exemples refusés, exemples valides acceptés |
| 1 | Au moins 8 des 10 cas métier présents dans les données |
| 5 | Q1 à Q5 justes (1 point chacune) |

**Enseignant, 10 points** :

| Points | Critère |
|---|---|
| 3 | Description : règles claires, hypothèses explicites et justifiées |
| 2 | Diagramme cohérent avec le schéma, cardinalités justes et justifiées |
| 2 | Choix du schéma expliqués (types, contraintes, ce qui n'est pas contraint et pourquoi) |
| 2 | `docs/ia.md` : vérification réelle, erreur ou limite identifiée et corrigée |
| 1 | Lisibilité : noms, commentaires utiles, dépôt propre |

Un score automatique de 10 ne garantit pas une bonne note : un modèle
incohérent avec des vues « arrangées » se voit à la lecture.

## Nom, prénom, groupe

<!-- à compléter -->
