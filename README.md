# IMPC Group 6

Group coursework for KCL 7BBG1003 Data Cleaning and Data Management.

## Folders

- `cleaning/` — Data cleaning scripts
- `bespoke/` — Homology task
- `data/` — Data information and processed outputs
- `database/` — SQL scripts and database backups
- `shiny/` — R Shiny dashboard
- `docs/` — Notes and diagrams

## Processed data

- `data/processed/clean_group6_data/final_clean_data.csv` — Cleaned main IMPC data.
- `data/processed/parameter_group/` — Parameter groups and membership tables.
- `data/processed/bespoke/` — Cleaned homology data and CSV tables for database import.

## Using the project

The integrated database combines the main data, parameter groups,
procedure metadata, disease information and bespoke homology data.

- Follow the [database instructions](database/integrated/README.md)
  to restore the complete database or rebuild it from CSV files.
- See the [Bespoke instructions](bespoke/README.md)
  for homology cleaning rules, exports and the standalone database.
- The database backup is in `database/backups/`.
- ER diagrams are in `docs/data_relationships/`.

Shiny setup instructions will be added when the app is available
in this repository.

## Database overview

The database contains 28 tables: 24 principal tables and four staging
tables. Three views provide combined query results. Colours identify
the data sources; grey tables connect records from different sources.

### Data sources and transformations

![Data sources, staging tables and normalized database tables](docs/data_relationships/IMPC_data_lineage.svg)

[Editable draw.io source](docs/data_relationships/IMPC_data_lineage.drawio)

### Table relationships

The overview diagram shows the core tables and relationships. 
The full ER diagram includes the GO and Reactome tables and shows the current database structure. 
Start with `analyses` in the centre, then follow its links to the gene, allele, parameter and tissue results. 
Arrows point from a foreign-key table to its referenced table.

![Integrated database tables grouped by data source and linked by foreign keys](docs/data_relationships/IMPC_database_structure.svg)

[Editable draw.io source](docs/data_relationships/IMPC_database_structure.drawio)
| [Full ER diagram](docs/data_relationships/IMPC_ER_diagram_final.png)


## GO and Reactome annotations (1 December 2026)

The current database includes two GO tables and two Reactome tables, giving 28 tables, three views and 25 foreign keys. The complete backup contains both annotation datasets.

- Restore the database from [the complete backup](database/backups/impc_group6_final_backup.sql.gz), then run the [restore checks](database/integrated/impc_group6_restore_checks.sql).
- See the [GO instructions](bespoke/go/README.md) for GO downloads, cleaning and validation.
- GO annotations use Ensembl release 116 (June 2026). The Reactome source is documented in `bespoke/bespoke_reactome.Rmd`.
