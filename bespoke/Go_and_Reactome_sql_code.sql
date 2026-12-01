-- SECTION 52: Add GO and Reactome annotations to bespoke genes
-- GO terms and Reactome pathways are stored once
-- link tables retain multiple annotations or evidence codes for the same gene.
-- These annotations are optional: genes without matches remain in bespoke_gene.
-- The GO link CSV records Ensembl_Jun2026, while the original homology
-- data came from the September 2025 Ensembl archive.
USE impc_group6;

CREATE TABLE bespoke_go_term (
    go_id VARCHAR(10) PRIMARY KEY,
    go_name VARCHAR(255) NULL,
    go_definition TEXT NULL,
    go_domain VARCHAR(32) NULL
);

CREATE TABLE bespoke_reactome_pathway (
    pathway_id VARCHAR(20) PRIMARY KEY,
    pathway_name VARCHAR(255) NOT NULL,
    pathway_url VARCHAR(255) NOT NULL
);

CREATE TABLE bespoke_gene_go_link (
    go_annotation_id BIGINT PRIMARY KEY,
    gene_id VARCHAR(32) NOT NULL,
    transcript_id VARCHAR(32) NOT NULL,
    go_id VARCHAR(10) NOT NULL,
    evidence_code VARCHAR(16) NULL,
    source_release VARCHAR(32) NOT NULL,
    INDEX (gene_id),
    INDEX (go_id),
    FOREIGN KEY (gene_id) REFERENCES bespoke_gene(gene_id),
    FOREIGN KEY (go_id) REFERENCES bespoke_go_term(go_id)
);

CREATE TABLE bespoke_gene_reactome_link (
    gene_id VARCHAR(32) NOT NULL,
    pathway_id VARCHAR(20) NOT NULL,
    evidence_code VARCHAR(16) NOT NULL,
    PRIMARY KEY (gene_id, pathway_id, evidence_code),
    FOREIGN KEY (gene_id)
        REFERENCES bespoke_gene(gene_id),
    FOREIGN KEY (pathway_id)
        REFERENCES bespoke_reactome_pathway(pathway_id)
);

-- Import the CSV files into the existing tables in this order:
-- 1. data/processed/bespoke_go/bespoke_go_term.csv
-- 2. data/processed/bespoke_reactome/bespoke_reactome_pathway.csv
-- 3. data/processed/bespoke_go/bespoke_gene_go_link.csv
--    Decompress bespoke_gene_go_link.csv.gz before importing.
-- 4. data/processed/bespoke_reactome/bespoke_gene_reactome_link.csv
-- Map columns by name and import go_annotation_id from the GO link CSV.
-- Convert blank GO term metadata to SQL NULL during import.
-- Preserve blank GO evidence codes for the UPDATE below.
-- Continue only after all four imports are complete.

-- Check the imported records before proceeding to Section 53.
SELECT COUNT(*) AS total_go_terms FROM bespoke_go_term;
SELECT COUNT(*) AS total_reactome_pathways FROM bespoke_reactome_pathway;
SELECT COUNT(*) AS total_go_links FROM bespoke_gene_go_link;
SELECT COUNT(*) AS total_reactome_links FROM bespoke_gene_reactome_link;

-- Convert missing GO evidence codes from empty strings to SQL NULL.
UPDATE bespoke_gene_go_link
SET evidence_code = NULL
WHERE evidence_code = '';

-- Confirm that all 13 missing values are retained as NULL.
SELECT COUNT(*) AS missing_go_evidence
FROM bespoke_gene_go_link
WHERE evidence_code IS NULL;

-- Check the four GO and Reactome table row counts.
SELECT table_name, expected_rows, actual_rows,
       CASE WHEN expected_rows = actual_rows THEN 'PASS' ELSE 'FAIL' END AS status
FROM (
    SELECT 'bespoke_go_term' AS table_name, 19455 AS expected_rows, COUNT(*) AS actual_rows FROM bespoke_go_term
    UNION ALL
    SELECT 'bespoke_gene_go_link', 3274328, COUNT(*) FROM bespoke_gene_go_link
    UNION ALL
    SELECT 'bespoke_reactome_pathway', 3776, COUNT(*) FROM bespoke_reactome_pathway
    UNION ALL
    SELECT 'bespoke_gene_reactome_link', 80913, COUNT(*) FROM bespoke_gene_reactome_link
) AS counts;

-- Check the four foreign-key relationships. Every orphan_rows value should be 0.
SELECT 'bespoke_gene_go_link:gene_id' AS relationship, COUNT(*) AS orphan_rows
FROM bespoke_gene_go_link AS c
LEFT JOIN bespoke_gene AS p ON c.gene_id = p.gene_id
WHERE c.gene_id IS NOT NULL AND p.gene_id IS NULL
UNION ALL
SELECT 'bespoke_gene_go_link:go_id', COUNT(*)
FROM bespoke_gene_go_link AS c
LEFT JOIN bespoke_go_term AS p ON c.go_id = p.go_id
WHERE c.go_id IS NOT NULL AND p.go_id IS NULL
UNION ALL
SELECT 'bespoke_gene_reactome_link:gene_id', COUNT(*)
FROM bespoke_gene_reactome_link AS c
LEFT JOIN bespoke_gene AS p ON c.gene_id = p.gene_id
WHERE c.gene_id IS NOT NULL AND p.gene_id IS NULL
UNION ALL
SELECT 'bespoke_gene_reactome_link:pathway_id', COUNT(*)
FROM bespoke_gene_reactome_link AS c
LEFT JOIN bespoke_reactome_pathway AS p ON c.pathway_id = p.pathway_id
WHERE c.pathway_id IS NOT NULL AND p.pathway_id IS NULL;

-- Check that the 13 missing GO evidence codes are stored as NULL.
SELECT COUNT(*) AS missing_go_evidence
FROM bespoke_gene_go_link
WHERE evidence_code IS NULL;