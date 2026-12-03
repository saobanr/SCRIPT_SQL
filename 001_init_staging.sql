CREATE TABLE coingecko_raw (
    id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source VARCHAR2(100) NOT NULL,
    endpoint VARCHAR2(500) NOT NULL,
    external_id VARCHAR2(200) NOT NULL,
    ingested_at TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    run_id VARCHAR2(100) NOT NULL,
    payload JSON NOT NULL,
    payload_hash VARCHAR2(64) NOT NULL,
    CONSTRAINT uq_coingecko_raw UNIQUE (source, external_id, payload_hash)
);

COMMENT ON TABLE coingecko_raw IS 'Données brutes issues de l''API CoinGecko';
COMMENT ON COLUMN coingecko_raw.id IS 'Identifiant technique de la ligne';
COMMENT ON COLUMN coingecko_raw.source IS 'Nom de l''API source';
COMMENT ON COLUMN coingecko_raw.endpoint IS 'URL appelée sans secret';
COMMENT ON COLUMN coingecko_raw.external_id IS 'Identifiant de l''objet dans l''API';
COMMENT ON COLUMN coingecko_raw.ingested_at IS 'Horodatage d''insertion en base';
COMMENT ON COLUMN coingecko_raw.run_id IS 'Identifiant unique de l''exécution du script';
COMMENT ON COLUMN coingecko_raw.payload IS 'Objet JSON brut tel que renvoyé par l''API';
COMMENT ON COLUMN coingecko_raw.payload_hash IS 'Empreinte SHA-256 du payload pour déduplication';