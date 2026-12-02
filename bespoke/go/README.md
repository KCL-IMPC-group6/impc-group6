# GO annotation extension

Run all commands from the `impc-group6` repository root. Requires R packages `httr` and `data.table`; database import requires MySQL 8.0 and the existing integrated `bespoke_gene` table.

## Quick start: restore the complete database

The complete backup `database/backups/impc_group6_with_go_backup.sql.gz` contains the original integrated database and both GO tables with their data. It includes 26 base tables, 3 views and 23 foreign keys. Reactome is not included.

1. Decompress the `.sql.gz` file to `.sql` using an archive utility. Keep it outside Git or under the ignored `data/raw/` directory.
2. Create a new, empty MySQL 8.0 database using `utf8mb4` and `utf8mb4_0900_ai_ci`; select it as the restore target. The backup contains DROP TABLE statements.
3. Restore the decompressed SQL using DBeaver's native MySQL Restore function. The dump has no CREATE DATABASE or USE statement; the target database name is chosen locally. Explicit account DEFINER clauses have been removed.
4. Select the restored database and run `database/integrated/impc_group6_restore_checks.sql`. Expect 26 base tables, 3 views and 23 foreign keys; the original table row-count checks and the nine appended GO checks should all report PASS, and all orphan counts should be zero.

No separate GO CSV import is needed for this restore route. The original backup `database/backups/impc_group6_final_backup.sql.gz` is retained as the pre-GO snapshot. The new backup's SHA-256 and validation record are in `database/backups/impc_group6_with_go_backup.manifest.json`.

On 2026-12-01, the user restored this portable backup into a new empty database and observed all 69 validation checks passing. The gzip stream was subsequently read to completion for integrity and hashing.

## Rebuild GO from source

```sh 
Rscript bespoke/go/01_download_go.R
Rscript bespoke/go/02_clean_go.R
```

- Input: `data/processed/bespoke/bespoke_gene.csv` (59,101 genes across Mouse, Human and Drill).

The supplied homology data were retrieved using BioMart from the September 2025 Ensembl archive (https://sep2025.archive.ensembl.org/index.html). For the optional GO annotation extension, we used the June 2026 Ensembl archive to obtain more recent annotations for the existing Ensembl gene IDs. The homology and GO data therefore come from different Ensembl snapshots.

- Source: Ensembl release 116, June 2026 archive, `https://jun2026.archive.ensembl.org/biomart/martservice`.
- Cache: `data/raw/bespoke_go/batches/`; queries and input IDs: `data/raw/bespoke_go/queries/`.
- The existing `/data/raw/` ignore rule excludes the download cache from Git. A fresh clone downloads it using script 01; valid cached batches are reused.
- Outputs: `data/processed/bespoke_go/`.

## Import regenerated CSVs into an existing integrated database

1. Select the intended integrated database in DBeaver. Run `bespoke/go/03_create_go_tables.sql` once to create the two new tables. The existing `bespoke_gene` table must be present with compatible column collation.
2. Import `data/processed/bespoke_go/bespoke_go_term.csv` into `bespoke_go_term`.
3. Decompress `data/processed/bespoke_go/bespoke_gene_go_link.csv.gz` into the same directory, then import `data/processed/bespoke_go/bespoke_gene_go_link.csv` into `bespoke_gene_go_link`. Script 02 also writes this uncompressed local import file. The gzip copy is the distributable file; the large uncompressed copy is ignored by Git.
4. Use UTF-8, comma delimiters, double-quote quoting, first-row headers and matching column names. Preserve empty strings, especially the 13 missing evidence codes; disable conversion of empty strings to NULL for the annotation import. Run each import once.
5. Run `database/integrated/impc_group6_restore_checks.sql` in the selected database; all nine appended GO checks should report PASS.

The database selection is local configuration: no personal database name or absolute filesystem path is embedded in the delivered SQL.

## Recorded results, 2026-12-01

- 297 batches; 3,620,535 downloaded rows.
- 346,207 rows have no GO ID and are excluded from the annotation table; the original gene table is preserved.
- 19,455 GO terms; 3,274,328 transcript-level annotation records; 56,304 genes with GO.
- Retain 3,014 GO IDs with missing descriptive metadata and 13 annotations with missing evidence codes.
- Preserve distinct transcript IDs and evidence codes. This snapshot has 1,200,832 unique gene-GO-evidence combinations; transcript-level rows retain additional detail.
- Two Mouse input IDs were not returned. Coverage and missing-gene outputs record this explicitly.
- `go_coverage.csv`, `go_cleaning_summary.csv`, `genes_without_go.csv` and `go_missing_metadata.csv` contain the audit outputs.
- The user ran all nine database checks in DBeaver and observed PASS. The relative-path R scripts were subsequently rerun from the repository root in fresh R processes and reproduced the recorded cleaning results.

This module adds two tables and two foreign keys. GO checks are appended to the existing `database/integrated/impc_group6_restore_checks.sql`; it is the single validation entry point. Earlier object-count comments describe the original 24-table/21-foreign-key snapshot; the appended section documents 26 tables and 23 foreign keys for GO. The original checks are preserved; the appended GO section runs when both GO tables exist, reports SKIP when neither exists, and reports FAIL when only one exists.

When the group adds Reactome, reconcile the full validation counts and diagrams, then export and restore-test a new complete backup. Preserve the independent source versions for GO and Reactome.
