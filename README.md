# TP 1 — Staging & Ingestion (CoinGecko)

**Nom :** Saoban Adechina RADJI  
**API choisie :** CoinGecko Markets  
- **URL :** `https://api.coingecko.com/api/v3/coins/markets?vs_currency=eur`
- **Emplacement de la liste d'objets :** Directement à la racine de la réponse JSON (`[...]`).
- **Champ identifiant unique (`external_id`) :** `"id"` (ex. `"bitcoin"`, `"ethereum"`).

---

## Commandes d'exécution

- **Appliquer le squelette SQL :** Ouvrir `sql/001_init_staging.sql` dans SQL Developer sur la connexion `oracle-free-staging` et exécuter avec `F5`.
- **Lancer le script d'ingestion :**
  ```bash
  python3 ingest_coingecko.py
  ```

---

## Vérification des frontières du schéma (Partie 2.3)

| Connexion | Requête exécutée | Résultat obtenu | Explication |
| :--- | :--- | :--- | :--- |
| `oracle-free-staging` | `SELECT count(*) FROM coingecko_raw;` | `0` | La table appartient au schéma `staging`. |
| `oracle-free-admin` | `SELECT count(*) FROM staging.coingecko_raw;` | `0` | L'administrateur possède les privilèges de lecture sur tous les schémas. |
| `oracle-free-integration` | `SELECT count(*) FROM staging.coingecko_raw;` | `ORA-00942: table ou vue inexistante` | L'utilisateur `integration` n'a aucun droit sur le schéma `staging`. |

---

## Preuve d'idempotence et extraction JSON (Partie 3.1)

### Sortie des 3 lancements successifs
```text
[rsaoban@fedora SCRIPT_INGESTION]$ python3 ingest_coingecko.py
run 581e2ce7-9841-4749-95bc-b5c9efcf2912 : 100 insérées, 0 doublons
[rsaoban@fedora SCRIPT_INGESTION]$ python3 ingest_coingecko.py
run b92651ea-fe37-4598-92e5-d751c562e642 : 0 insérées, 100 doublons
[rsaoban@fedora SCRIPT_INGESTION]$ python3 ingest_coingecko.py
run e22c1245-053b-4a58-ad8d-66a747bbd4a3 : 0 insérées, 100 doublons
```

### Vérification par `run_id` en base (`staging`)
```sql
SELECT run_id, count(*) AS lignes, min(ingested_at) AS debut
FROM coingecko_raw
GROUP BY run_id
ORDER BY debut;
```

| RUN_ID | LIGNES | DEBUT |
| :--- | :--- | :--- |
| `581e2ce7-9841-4749-95bc-b5c9efcf2912` | `100` | `03-DEC-26 03.40.49.180499000 PM GMT` |

*(Seul le premier `run_id` apparaît en base, car les deux lancements suivants n'ont inséré aucune nouvelle ligne.)*

### Extraction d'un champ depuis le JSON brut
```sql
SELECT external_id,
       json_value(payload, '$.current_price') AS valeur,
       ingested_at
FROM coingecko_raw
WHERE run_id = '581e2ce7-9841-4749-95bc-b5c9efcf2912'
FETCH FIRST 10 ROWS ONLY;
```

| EXTERNAL_ID | VALEUR | INGESTED_AT |
| :--- | :--- | :--- |
| `tether-gold` | `3457.76` | `03-DEC-26 03.40.49.187359000 PM GMT` |
| `canton-network` | `0.066948` | `03-DEC-26 03.40.49.187541000 PM GMT` |
| `ripple-usd` | `0.924513` | `03-DEC-26 03.40.49.187701000 PM GMT` |
| `uniswap` | `4.29` | `03-DEC-26 03.40.49.187850000 PM GMT` |
| `avalanche-2` | `5.79` | `03-DEC-26 03.40.49.187993000 PM GMT` |
| `sui` | `0.596584` | `03-DEC-26 03.40.49.188114000 PM GMT` |
| `bitcoin` | `49922` | `03-DEC-26 03.40.49.180499000 PM GMT` |
| `ethereum` | `1477.48` | `03-DEC-26 03.40.49.182434000 PM GMT` |
| `tether` | `0.923315` | `03-DEC-26 03.40.49.182785000 PM GMT` |
| `binancecoin` | `483.08` | `03-DEC-26 03.40.49.183859000 PM GMT` |

---

## Simulation de panne (Partie 3.2)

- **Le script a-t-il planté ?** Oui, la fonction `fetch()` a immédiatement levé une exception `requests.exceptions` avant même que `store()` ne soit appelée.
- **Qu'y a-t-il dans la base pour ce `run_id` ?** Rien (`0` ligne). Comme la panne s'est produite lors de l'appel HTTP, aucune connexion Oracle n'a été ouverte et aucune transaction n'a été validée. De plus, comme le `commit()` n'a lieu qu'à la toute fin de `store()`, une panne en cours d'insertion annulerait l'ensemble du lot sans laisser de données partielles.
- **Action à mener demain matin face à cette erreur :** Vérifier les logs pour identifier la cause (URL mal formée, coupure réseau, indisponibilité de l'API CoinGecko ou changement d'endpoint), corriger la configuration/l'URL si nécessaire, puis simplement relancer le script : grâce à l'idempotence (`payload_hash`), la reprise se fera proprement sans créer de doublons.