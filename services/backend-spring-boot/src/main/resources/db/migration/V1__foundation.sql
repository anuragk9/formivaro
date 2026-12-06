CREATE SCHEMA foundation;
CREATE TABLE foundation.release_info (
    id smallint PRIMARY KEY CHECK (id = 1),
    version text NOT NULL
);
INSERT INTO foundation.release_info (id, version) VALUES (1, '0.1.0');
