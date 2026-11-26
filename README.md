# Healthcare Operations & Financial Intelligence Dashboard

An analysis of hospital encounters, claim costs, payer coverage and procedure use (2 January 2011 to 5 February 2022), built for the AnalystLab Africa healthcare intelligence project (Track A: Data Analytics). Tools: **Power BI, Power Query, DAX, SQL (PostgreSQL) and Python (pandas)**.

![Dashboard overview](<img width="965" height="546" alt="Screenshot 2026-11-26 171204" src="https://github.com/user-attachments/assets/b77af22d-9823-4cb8-a468-8e171c25b634" />)

<!-- Replace with a screenshot of your Overview page. Make sure no patient names or ids are visible. -->

## Business question

How do encounter volumes, claim costs, payer coverage and procedure use vary across years, encounter classes, payers and procedures, and where are the largest gaps in coverage and cost?

## Data

Six files: encounters (27,891 rows), patients (974), procedures (47,701), payers (10), organizations (1) and a data dictionary. **The raw data is not included in this repository.** Patient names, addresses and coordinates were removed during preparation and appear nowhere in this project.

## Headline findings

| Measure | Value |
|---|---:|
| Encounters | 27,891 |
| Unique patients | 974 |
| Total claim cost | $101.5 million |
| Share of cost covered by payers | 30.6% |
| Encounters with zero payer coverage | 13,586 (48.7%) |
| Encounters strictly longer than 24 hours | 75 (0.27%) |

- Cost is concentrated: 13.7% of encounters produce 78.3% of claim cost; the average claim is 13 times the median.
- Uninsured patients are 31.6% of encounters and 48.5% of claim cost.
- Five commercial payers show almost no recorded coverage, which looks like a recording gap.
- Encounter volume is steady except for two one-off spikes (February 2014 and March to April 2021).
- 1,077 of 1,135 inpatient stays are exactly 24 hours, so duration needs checking before it is used.

## What is in this repository

```
|-- README.md
|-- sql/
|   `-- hospital_analysis_queries.sql
|-- docs/
|   |-- 01_Project_Scope_and_Success_Criteria.docx
|   |-- 02_Data_Quality_Assessment.docx
|   |-- 03_KPI_Definition_Sheet.docx
|   |-- 04_Analysis_and_Dashboard_Build_Guide.docx
|   |-- 05_Validation_Evidence.docx
|   `-- 06_Executive_Summary.docx
|-- powerbi/
|   `-- Healthcare_Operations_Dashboard.pbix
`-- images/
```

## Method

1. **Understand the problem:** problem statement, users, decisions and limits.
2. **Inspect the data:** structure, missing values, duplicates, types, dates, relationships and dictionary differences. Nothing was removed or imputed without understanding its meaning.
3. **Model:** star schema with a Calendar table; payers and patients filter encounters, encounters filter procedures.
4. **Analyse:** eight questions answered in SQL and checked independently in Python.
5. **Dashboard:** five pages (overview, encounter trend, encounter classes, cost and payer coverage, procedure utilisation) with synced slicers and documented KPIs.
6. **Validate:** independent calculations, filter tests, discrepancy log and a list of metrics that could mislead.

## Recommendations (summary)

1. Strengthen insurance-eligibility checks and financial counselling for uninsured encounters.
2. Audit the five payers with near-zero recorded coverage before using payer reports.
3. Confirm the causes of the 2014 and 2021 volume spikes and plan capacity from the stable baseline.
4. Review high-value claims regularly and report medians next to averages.
5. Confirm how stop times are recorded before reporting length of stay.

## Limitations

One hospital; data appears synthetic; costs are claim amounts, not payments; procedure cost does not reconcile with claim cost; 2022 is a partial year; no clinical conclusions are drawn.

## How to reproduce

1. Load the CSV files into a **practice** PostgreSQL database (do not run any setup script against an existing database).
2. Run `sql/hospital_analysis_queries.sql` and compare with the expected values in `docs/05_Validation_Evidence.docx`.
3. In Power BI, load the CSVs, apply the Power Query steps in `docs/02_Data_Quality_Assessment.docx`, create the measures in `docs/03_KPI_Definition_Sheet.docx`, and build the pages from `docs/04_Analysis_and_Dashboard_Build_Guide.docx`.

## Author

**Daniel** | Aspiring Data Analyst, Accra, Ghana | [GitHub portfolio](https://github.com/amoranchho/Data-analytics-portfolio)
