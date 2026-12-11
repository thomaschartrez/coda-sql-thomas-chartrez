# Diagramme

<!-- Diagramme entité-relation en Mermaid (rendu par GitHub). -->

```erDiagram
    CINEMA ||--|{ SALLE : "possède"
    SALLE  ||--o{ SEANCE : "accueille"
    FILM   ||--o{ SEANCE : "est projeté lors de"

    CINEMA {
        int id PK
        string nom
        string adresse
    }
    SALLE {
        int id PK
        int cinema_id FK
        int nombre_places "au moins 1"
    }
    FILM {
        int id PK
        string titre
        string genre
        int duree "en minutes"
    }
    SEANCE {
        int id PK
        int salle_id FK
        int film_id FK
        int place réserver "maximum place de la salle"
        datetime heure_debut "date et heure"
        decimal prix "positif ou nul"
    }
```

## Cardinalités
<!-- Lisez chaque relation dans les deux sens, en français. -->

