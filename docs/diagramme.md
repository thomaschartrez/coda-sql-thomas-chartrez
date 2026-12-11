# Diagramme

<!-- Diagramme entité-relation en Mermaid (rendu par GitHub). -->

```mermaid
erDiagram
    CINEMA ||--|{ SALLE : "possède"
    SALLE  ||--o{ SEANCE : "accueille"
    FILM   ||--o{ SEANCE : "est projeté lors de"
    GENRE  ||--o{ FILM : "possede"

    CINEMA {
        int id PK
        string nom UK
        string adresse UK
    }
    SALLE {
        int id PK
        int cinema_id FK, UK "unique avec nom"
        string nom UK "unique avec cinema_id"
        int capacite "au moins 1"
    }
    GENRE {
        int id PK
        string nom UK
    }
    FILM {
        int id PK
        string titre UK
        int genre_id FK
        int duree "en minutes"
        int annee_sortie
    }
    SEANCE {
        int id PK
        int salle_id FK, UK "unique avec heure_debut"
        int film_id FK
        datetime heure_debut UK "unique avec salle_id"
        decimal prix "positif ou nul, vide si à confirmer"
        int places_vendues "de 0 à la capacité de la salle"
    }

```

## Cardinalités
<!-- Lisez chaque relation dans les deux sens, en français. -->

- Un cinéma possède une ou plusieurs salles. Une salle appartient à un et un seul cinéma.
- Une salle accueille zéro, une ou plusieurs séances. Une séance a lieu dans une et une seule salle.
- Un film est projeté lors de zéro, une ou plusieurs séances. Une séance projette un et un seul film.
- Un genre possede zéro, un ou plusieurs films. Un film a un et un seul genre.