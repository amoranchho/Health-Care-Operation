-- =====================================================================
-- Healthcare Operations & Financial Intelligence | analysis queries
-- Dialect: PostgreSQL 14+ (tested on PostgreSQL 16). MySQL 8 differences are
-- listed in the notes at the end of this file.
-- Data: encounters, patients, procedures, payers, organizations tables as
-- loaded by sql_load.sql (a practice database; never run on production data).
-- These queries answer the reference questions in hospital_analytics_questions.sql
-- and are my own implementation, with the definitions stated before each query.
-- =====================================================================

-- ---- 0. Row counts (expected 27,891 / 974 / 47,701 / 10 / 1) ----
SELECT 'encounters' AS tbl, COUNT(*) AS n FROM encounters
UNION ALL SELECT 'patients', COUNT(*) FROM patients
UNION ALL SELECT 'procedures', COUNT(*) FROM procedures
UNION ALL SELECT 'payers', COUNT(*) FROM payers
UNION ALL SELECT 'organizations', COUNT(*) FROM organizations;

-- ---- 1a. Encounters per year (2022 is a partial year: data ends 5 Feb 2022) ----
SELECT EXTRACT(YEAR FROM start) AS yr, COUNT(*) AS encounters
FROM encounters GROUP BY 1 ORDER BY 1;

-- ---- 1b. Share of encounters by class within each year ----
SELECT EXTRACT(YEAR FROM start) AS yr, encounterclass,
       COUNT(*) AS encounters,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY EXTRACT(YEAR FROM start)), 1) AS pct_of_year
FROM encounters GROUP BY 1, 2 ORDER BY 1, 2;

-- Overall class mix
SELECT encounterclass, COUNT(*) AS encounters,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_encounters
FROM encounters GROUP BY 1 ORDER BY 2 DESC;

-- ---- 1c. Encounters longer than 24 hours ----
-- Definition A (strict, used for the KPI): duration > 24 hours.
-- Definition B (sensitivity): duration >= 24 hours. 1,077 inpatient stays last
-- exactly 24 hours, so the two definitions differ a lot.
SELECT COUNT(*) AS total_encounters,
       COUNT(*) FILTER (WHERE stop - start >  INTERVAL '24 hours') AS over_24h_strict,
       ROUND(100.0 * COUNT(*) FILTER (WHERE stop - start >  INTERVAL '24 hours') / COUNT(*), 2) AS pct_over_24h_strict,
       COUNT(*) FILTER (WHERE stop - start =  INTERVAL '24 hours') AS exactly_24h,
       COUNT(*) FILTER (WHERE stop - start >= INTERVAL '24 hours') AS at_least_24h,
       ROUND(100.0 * COUNT(*) FILTER (WHERE stop - start >= INTERVAL '24 hours') / COUNT(*), 2) AS pct_at_least_24h,
       COUNT(*) FILTER (WHERE stop < start) AS invalid_stop_before_start
FROM encounters;

-- ---- 2a (cost by class). Total claim cost by encounter class ----
SELECT encounterclass,
       COUNT(*) AS encounters,
       ROUND(AVG(total_claim_cost), 2) AS avg_claim,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY total_claim_cost))::numeric, 2) AS median_claim,
       ROUND(SUM(total_claim_cost), 2) AS total_claim,
       ROUND(100.0 * SUM(total_claim_cost) / SUM(SUM(total_claim_cost)) OVER (), 1) AS pct_of_total_claim
FROM encounters GROUP BY 1 ORDER BY total_claim DESC;

-- ---- 2b. Payer coverage and zero-coverage encounters ----
SELECT COUNT(*) AS encounters,
       ROUND(SUM(total_claim_cost), 2) AS total_claim_cost,
       ROUND(SUM(payer_coverage), 2)   AS total_payer_coverage,
       ROUND(100.0 * SUM(payer_coverage) / SUM(total_claim_cost), 2) AS coverage_pct_of_claims,
       COUNT(*) FILTER (WHERE payer_coverage = 0) AS zero_coverage_encounters,
       ROUND(100.0 * COUNT(*) FILTER (WHERE payer_coverage = 0) / COUNT(*), 2) AS pct_zero_coverage,
       COUNT(*) FILTER (WHERE payer_coverage = 0 AND total_claim_cost = 0) AS zero_coverage_and_zero_claim,
       COUNT(*) FILTER (WHERE payer_coverage = 0 AND total_claim_cost > 0 AND p.name = 'NO_INSURANCE') AS zero_coverage_uninsured,
       COUNT(*) FILTER (WHERE payer_coverage = 0 AND total_claim_cost > 0 AND p.name <> 'NO_INSURANCE') AS zero_coverage_insured
FROM encounters e JOIN payers p ON p.id = e.payer;

-- Coverage by payer
SELECT p.name AS payer, COUNT(*) AS encounters,
       ROUND(SUM(e.total_claim_cost), 0) AS total_claim,
       ROUND(SUM(e.payer_coverage), 0)   AS payer_coverage,
       ROUND(100.0 * SUM(e.payer_coverage) / NULLIF(SUM(e.total_claim_cost), 0), 1) AS coverage_pct,
       COUNT(*) FILTER (WHERE e.payer_coverage = 0) AS zero_coverage_encounters
FROM encounters e JOIN payers p ON p.id = e.payer GROUP BY 1 ORDER BY 2 DESC;

-- ---- 2c. Most frequent procedures (top 10) with average base cost ----
-- Grouped by procedure DESCRIPTION, which is how the Power BI dashboard groups them.
-- (A code-based variant follows, because 4 codes carry more than one description.)
SELECT description, COUNT(*) AS times_performed, ROUND(AVG(base_cost), 0) AS avg_base_cost
FROM procedures GROUP BY description ORDER BY times_performed DESC, description LIMIT 10;

-- Code-based variant: one row per procedure code (for example 171207006 appears as
-- "Depression screening" and "Depression screening (procedure)").
SELECT code, MIN(description) AS description, COUNT(*) AS times_performed,
       ROUND(AVG(base_cost), 0) AS avg_base_cost
FROM procedures GROUP BY code ORDER BY times_performed DESC LIMIT 10;

-- ---- 2d. Highest average base cost ----
-- (i) Raw ranking: dominated by procedures performed only a handful of times.
SELECT description, COUNT(*) AS times_performed, ROUND(AVG(base_cost), 0) AS avg_base_cost
FROM procedures GROUP BY description ORDER BY avg_base_cost DESC LIMIT 10;

-- (ii) Reliable ranking: only procedures performed at least 30 times.
SELECT description, COUNT(*) AS times_performed, ROUND(AVG(base_cost), 0) AS avg_base_cost
FROM procedures GROUP BY description HAVING COUNT(*) >= 30 ORDER BY avg_base_cost DESC LIMIT 10;

-- ---- 2e. Average total claim cost by payer ----
SELECT p.name AS payer, COUNT(*) AS encounters,
       ROUND(AVG(e.total_claim_cost), 2) AS avg_claim,
       ROUND((PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY e.total_claim_cost))::numeric, 2) AS median_claim
FROM encounters e JOIN payers p ON p.id = e.payer GROUP BY 1 ORDER BY avg_claim DESC;

-- ---- 3a. Unique patients with an encounter each quarter ----
SELECT DATE_TRUNC('quarter', start)::date AS quarter_start, COUNT(DISTINCT patient) AS unique_patients
FROM encounters GROUP BY 1 ORDER BY 1;

-- ---- 3b. Readmission within 30 days ----
-- Definition: an encounter that starts 0 to 30 days after the SAME patient's previous
-- encounter ended. Variant "after inpatient": the previous encounter was inpatient.
-- Any-class readmission is NOT a clinical readmission rate: it includes routine
-- ambulatory, wellness and dialysis visits.
WITH seq AS (
    SELECT id, patient, encounterclass, start, stop,
           LAG(stop) OVER (PARTITION BY patient ORDER BY start, stop) AS prev_stop,
           LAG(encounterclass) OVER (PARTITION BY patient ORDER BY start, stop) AS prev_class
    FROM encounters
), g AS (
    SELECT *, EXTRACT(EPOCH FROM (start - prev_stop)) / 86400.0 AS gap_days FROM seq
)
SELECT COUNT(*) FILTER (WHERE gap_days BETWEEN 0 AND 30) AS encounters_within_30d_any,
       COUNT(DISTINCT patient) FILTER (WHERE gap_days BETWEEN 0 AND 30) AS patients_any,
       COUNT(*) FILTER (WHERE gap_days BETWEEN 0 AND 30 AND prev_class = 'inpatient') AS encounters_after_inpatient,
       COUNT(DISTINCT patient) FILTER (WHERE gap_days BETWEEN 0 AND 30 AND prev_class = 'inpatient') AS patients_after_inpatient,
       COUNT(*) FILTER (WHERE gap_days < 0) AS overlapping_encounters
FROM g;

-- ---- 3c. Patients with the most 30-day follow-on encounters (IDs only, no names) ----
WITH seq AS (
    SELECT patient, start, LAG(stop) OVER (PARTITION BY patient ORDER BY start, stop) AS prev_stop
    FROM encounters
)
SELECT patient, COUNT(*) AS followon_encounters
FROM seq WHERE start - prev_stop BETWEEN INTERVAL '0' AND INTERVAL '30 days'
GROUP BY patient ORDER BY followon_encounters DESC LIMIT 10;

-- =====================================================================
-- VALIDATION AND DATA-QUALITY CHECKS (expected results in the comments)
-- =====================================================================
-- V1 duplicate keys (expect 0)
SELECT (SELECT COUNT(*) - COUNT(DISTINCT id) FROM encounters) AS dup_encounters,
       (SELECT COUNT(*) - COUNT(DISTINCT id) FROM patients)   AS dup_patients;
-- V2 orphans (expect 0 each)
SELECT (SELECT COUNT(*) FROM encounters e LEFT JOIN patients p ON p.id = e.patient WHERE p.id IS NULL) AS enc_no_patient,
       (SELECT COUNT(*) FROM encounters e LEFT JOIN payers p ON p.id = e.payer WHERE p.id IS NULL)     AS enc_no_payer,
       (SELECT COUNT(*) FROM procedures pr LEFT JOIN encounters e ON e.id = pr.encounter WHERE e.id IS NULL) AS proc_no_encounter;
-- V3 claims smaller than the encounter's base cost (expect 89, all with total claim = 0)
SELECT COUNT(*) AS claim_below_base, COUNT(*) FILTER (WHERE total_claim_cost = 0) AS of_which_zero
FROM encounters WHERE total_claim_cost < base_encounter_cost;
-- V4 procedure line items exceed the encounter claim (expect 5,086 encounters)
WITH p AS (SELECT encounter, SUM(base_cost) AS proc_cost FROM procedures GROUP BY encounter)
SELECT COUNT(*) AS encounters_where_procedures_exceed_claim,
       ROUND((SELECT SUM(base_cost) FROM procedures), 0) AS total_procedure_cost,
       ROUND((SELECT SUM(total_claim_cost) FROM encounters), 0) AS total_claim_cost
FROM encounters e JOIN p ON p.encounter = e.id WHERE p.proc_cost > e.total_claim_cost + 0.01;
-- V5 coverage greater than claim (expect 0)
SELECT COUNT(*) AS coverage_above_claim FROM encounters WHERE payer_coverage > total_claim_cost;

-- =====================================================================
-- MySQL 8 NOTES
--   EXTRACT(YEAR FROM start)            works unchanged (or use YEAR(start))
--   COUNT(*) FILTER (WHERE ...)         -> SUM(CASE WHEN ... THEN 1 ELSE 0 END)
--   stop - start > INTERVAL '24 hours'  -> TIMESTAMPDIFF(MINUTE, start, stop) > 1440
--   PERCENTILE_CONT                     -> not available; compute the median with ROW_NUMBER()
--   DATE_TRUNC('quarter', start)        -> MAKEDATE(YEAR(start),1) + INTERVAL (QUARTER(start)-1) QUARTER
--   EXTRACT(EPOCH FROM ...)             -> TIMESTAMPDIFF(SECOND, prev_stop, start)
--   Load the CSVs with LOAD DATA or use the supplied create_hospital_db.sql (MySQL only;
--   it DROPS and recreates hospital_db, so use a practice instance).
-- =====================================================================
