-- Check functions, loaded by verif.sh after schema.sql and seed.sql.
SET client_min_messages = warning;
DROP SCHEMA IF EXISTS verif CASCADE;
CREATE SCHEMA verif;

CREATE TABLE verif.question (
    n          integer PRIMARY KEY,
    libelle    text NOT NULL,
    colonnes   text NOT NULL,     -- expected column names, in order
    normalise  text NOT NULL      -- select list used to compare results
);
INSERT INTO verif.question VALUES
    (1, 'séances de la semaine et prix moyen par cinéma', 'cinema,nb_seances,prix_moyen',
        'cinema::text, nb_seances::integer, round(prix_moyen::numeric, 2)'),
    (2, 'séance la moins remplie (ex æquo)', 'cinema,salle,film,debut,taux_remplissage',
        'cinema::text, salle::text, film::text, debut::timestamp, round(taux_remplissage::numeric, 2)'),
    (3, 'films projetés dans au moins 3 cinémas', 'film,nb_cinemas',
        'film::text, nb_cinemas::integer'),
    (4, 'films sans séance de la semaine à moins de 7 €', 'film',
        'film::text'),
    (5, 'top 3 des films par places vendues (ex æquo)', 'film,places_vendues',
        'film::text, places_vendues::integer');

-- Columns of a relation, in order
CREATE FUNCTION verif.colonnes(rel regclass) RETURNS text
LANGUAGE sql AS $$
    SELECT string_agg(attname, ',' ORDER BY attnum)
    FROM pg_attribute WHERE attrelid = rel AND attnum > 0 AND NOT attisdropped
$$;

CREATE FUNCTION verif.contrat() RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    attendu text[] := ARRAY[
        'v_cinema:cinema',
        'v_film:duree_min,film,genre',
        'v_seance:capacite,cinema,debut,film,places_vendues,prix,salle'];
    e text; vue text; cols text; manque text := '';
BEGIN
    FOREACH e IN ARRAY attendu LOOP
        vue := split_part(e, ':', 1);
        IF to_regclass('public.' || vue) IS NULL THEN
            manque := manque || ' ' || vue || ' absente;';
            CONTINUE;
        END IF;
        SELECT string_agg(attname, ',' ORDER BY attname) INTO cols
        FROM pg_attribute WHERE attrelid = ('public.' || vue)::regclass AND attnum > 0 AND NOT attisdropped;
        IF cols <> split_part(e, ':', 2) THEN
            manque := manque || format(' %s : colonnes (%s), attendues (%s);', vue, cols, split_part(e, ':', 2));
        END IF;
    END LOOP;
    RETURN CASE WHEN manque = '' THEN 'OK' ELSE 'ÉCHEC' || manque END;
END $$;

CREATE FUNCTION verif.contraintes() RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    nb_tables int; sans_pk text; nb_fk int; nb_check int; nb_unique int;
BEGIN
    SELECT count(*), string_agg(c.relname, ', ') FILTER (
               WHERE NOT EXISTS (SELECT 1 FROM pg_constraint k WHERE k.conrelid = c.oid AND k.contype = 'p'))
      INTO nb_tables, sans_pk
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relkind = 'r';
    SELECT count(*) FILTER (WHERE contype = 'f'), count(*) FILTER (WHERE contype = 'c'),
           count(*) FILTER (WHERE contype = 'u')
      INTO nb_fk, nb_check, nb_unique
    FROM pg_constraint k JOIN pg_namespace n ON n.oid = k.connamespace
    WHERE n.nspname = 'public';
    RETURN CASE WHEN nb_tables > 0 AND sans_pk IS NULL AND nb_fk >= 3 AND nb_check >= 3 AND nb_unique >= 2
                THEN 'OK' ELSE 'ÉCHEC' END
        || format(' (%s tables, %s FK, %s CHECK, %s UNIQUE%s)', nb_tables, nb_fk, nb_check, nb_unique,
                  coalesce(', sans PK : ' || sans_pk, ''));
END $$;

-- Runs a statement in a subtransaction, always undone.
CREATE FUNCTION verif.essayer(instruction text) RETURNS boolean
LANGUAGE plpgsql AS $$
BEGIN
    BEGIN
        EXECUTE instruction;
        RAISE EXCEPTION USING ERRCODE = 'P0001', MESSAGE = '__accepte__';
    EXCEPTION WHEN OTHERS THEN
        RETURN SQLERRM = '__accepte__';
    END;
END $$;
CREATE FUNCTION verif.rejete(instruction text) RETURNS text
LANGUAGE sql AS $$ SELECT CASE WHEN verif.essayer(instruction) THEN 'accepté' ELSE 'refusé' END $$;
CREATE FUNCTION verif.accepte(instruction text) RETURNS text
LANGUAGE sql AS $$ SELECT CASE WHEN verif.essayer(instruction) THEN 'accepté' ELSE 'refusé' END $$;

-- Compares the student's result (verif.etu_qN) with the reference (verif.ref_qN)
CREATE FUNCTION verif.comparer(num integer) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    qu verif.question; cols text; ecart bigint; n_etu bigint; n_ref bigint;
BEGIN
    SELECT * INTO qu FROM verif.question WHERE n = num;
    cols := verif.colonnes(format('verif.etu_q%s', num)::regclass);
    IF cols <> qu.colonnes THEN
        RETURN format('colonnes (%s), attendues (%s)', cols, qu.colonnes);
    END IF;
    EXECUTE format('SELECT count(*) FROM verif.etu_q%s', num) INTO n_etu;
    EXECUTE format('SELECT count(*) FROM verif.ref_q%s', num) INTO n_ref;
    EXECUTE format(
        'SELECT count(*) FROM ((SELECT %1$s FROM verif.etu_q%2$s EXCEPT ALL SELECT %1$s FROM verif.ref_q%2$s)
                               UNION ALL
                               (SELECT %1$s FROM verif.ref_q%2$s EXCEPT ALL SELECT %1$s FROM verif.etu_q%2$s)) d',
        qu.normalise, num) INTO ecart;
    IF ecart = 0 THEN
        RETURN 'OK';
    END IF;
    RETURN format('résultat différent de la référence calculée sur vos vues (%s ligne(s) obtenue(s), %s attendue(s))',
                  n_etu, n_ref);
EXCEPTION WHEN OTHERS THEN
    RETURN 'comparaison impossible : ' || SQLERRM;
END $$;

-- Business cases present in the data: "x/10 : list of missing cases"
CREATE FUNCTION verif.couverture() RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    d0 constant timestamp := TIMESTAMP '2027-01-11 00:00';
    d1 constant timestamp := TIMESTAMP '2027-01-18 00:00';
    cas text[] := '{}'; absents text[] := '{}';
    r record;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
        ('cinéma sans séance dans la semaine',
            EXISTS (SELECT 1 FROM v_cinema c WHERE NOT EXISTS (
                SELECT 1 FROM v_seance s WHERE s.cinema = c.cinema AND s.debut >= d0 AND s.debut < d1))),
        ('film sans séance dans la semaine',
            EXISTS (SELECT 1 FROM v_film f WHERE NOT EXISTS (
                SELECT 1 FROM v_seance s WHERE s.film = f.film AND s.debut >= d0 AND s.debut < d1))),
        ('séance à prix inconnu',
            EXISTS (SELECT 1 FROM v_seance WHERE prix IS NULL)),
        ('séance le dimanche 17 après 20 h',
            EXISTS (SELECT 1 FROM v_seance WHERE debut >= d1 - interval '4 hours' AND debut < d1)),
        ('séance avant la semaine',
            EXISTS (SELECT 1 FROM v_seance WHERE debut < d0)),
        ('séance après la semaine',
            EXISTS (SELECT 1 FROM v_seance WHERE debut >= d1)),
        ('séance complète dans la semaine',
            EXISTS (SELECT 1 FROM v_seance WHERE places_vendues = capacite AND debut >= d0 AND debut < d1)),
        ('au moins 4 cinémas, 10 films, 3 genres',
            (SELECT count(*) FROM v_cinema) >= 4
            AND (SELECT count(*) FROM v_film) >= 10
            AND (SELECT count(DISTINCT genre) FROM v_film) >= 3)
        ) AS t (libelle, present)
    LOOP
        IF r.present THEN cas := cas || r.libelle; ELSE absents := absents || r.libelle; END IF;
    END LOOP;
    -- These two cases need the reference answers (Q2, Q3), which are only
    -- in the teacher's copy of the checker: dynamic SQL, checked if present.
    IF to_regclass('verif.ref_q3') IS NULL OR to_regclass('verif.ref_q2') IS NULL THEN
        RETURN cardinality(cas) || '/8'
            || CASE WHEN cardinality(absents) > 0 THEN ' ; absents : ' || array_to_string(absents, ', ') ELSE '' END
            || ' ; vérifiés à la correction : film dans au moins 3 cinémas, ex æquo sur la séance la moins remplie';
    END IF;
    FOR r IN
        SELECT 'film projeté dans au moins 3 cinémas' AS libelle,
               EXISTS (SELECT 1 FROM verif.ref_q3) AS present
        UNION ALL
        SELECT 'ex æquo sur la séance la moins remplie', (SELECT count(*) FROM verif.ref_q2) >= 2
    LOOP
        IF r.present THEN cas := cas || r.libelle; ELSE absents := absents || r.libelle; END IF;
    END LOOP;
    RETURN cardinality(cas) || '/10'
        || CASE WHEN cardinality(absents) > 0 THEN ' ; absents : ' || array_to_string(absents, ', ') ELSE '' END;
END $$;

-- Student copy of the checker (no reference answers): shape of the result only
CREATE FUNCTION verif.forme(num integer) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
    qu verif.question; cols text; nb bigint;
BEGIN
    SELECT * INTO qu FROM verif.question WHERE n = num;
    cols := verif.colonnes(format('verif.etu_q%s', num)::regclass);
    IF cols <> qu.colonnes THEN
        RETURN format('colonnes (%s), attendues (%s)', cols, qu.colonnes);
    END IF;
    EXECUTE format('SELECT count(*) FROM verif.etu_q%s', num) INTO nb;
    RETURN format('OK : s''exécute, colonnes justes, %s ligne(s)', nb);
END $$;
RESET client_min_messages;
