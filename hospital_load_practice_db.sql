-- Healthcare Operations dashboard | validation database (PostgreSQL practice instance only)
DROP TABLE IF EXISTS procedures, encounters, patients, payers, organizations CASCADE;
CREATE TABLE organizations (id uuid PRIMARY KEY, name text, address text, city text, state text, zip text, lat numeric, lon numeric);
CREATE TABLE payers (id uuid PRIMARY KEY, name text, address text, city text, state_headquartered text, zip text, phone text);
CREATE TABLE patients (id uuid PRIMARY KEY, birthdate date, deathdate date, prefix text, first text, last text, suffix text, maiden text, marital text, race text, ethnicity text, gender text, birthplace text, address text, city text, state text, county text, zip text, lat numeric, lon numeric);
CREATE TABLE encounters (id uuid PRIMARY KEY, start timestamptz NOT NULL, stop timestamptz NOT NULL, patient uuid NOT NULL REFERENCES patients(id), organization uuid NOT NULL REFERENCES organizations(id), payer uuid NOT NULL REFERENCES payers(id), encounterclass text, code text, description text, base_encounter_cost numeric(12,2), total_claim_cost numeric(14,2), payer_coverage numeric(14,2), reasoncode text, reasondescription text);
CREATE TABLE procedures (start timestamptz NOT NULL, stop timestamptz, patient uuid NOT NULL REFERENCES patients(id), encounter uuid NOT NULL REFERENCES encounters(id), code text, description text, base_cost numeric(12,2), reasoncode text, reasondescription text);
\copy organizations FROM 'organizations.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy payers FROM 'payers.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy patients FROM 'patients.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy encounters FROM 'encounters.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy procedures FROM 'procedures.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
SELECT 'encounters', count(*) FROM encounters UNION ALL SELECT 'patients',count(*) FROM patients UNION ALL SELECT 'procedures',count(*) FROM procedures UNION ALL SELECT 'payers',count(*) FROM payers UNION ALL SELECT 'organizations',count(*) FROM organizations;
