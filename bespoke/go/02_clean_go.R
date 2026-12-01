library(data.table)

# Run from the repository root
base <- "data/raw/bespoke_go"
gene_file <- "data/processed/bespoke/bespoke_gene.csv"
output <- "data/processed/bespoke_go"

if (!file.exists(gene_file)) stop("Run this script from the impc-group6 repository root.")
dir.create(output, recursive = TRUE, showWarnings = FALSE)

genes <- fread(gene_file, colClasses = "character", na.strings = NULL)
stopifnot(!anyDuplicated(genes$gene_id))

files <- sort(list.files(
  file.path(base, "batches"),
  pattern = "^(mouse|human|drill)_[0-9]{4}\\.tsv$",
  full.names = TRUE
))
stopifnot(length(files) == 297L)

expected_columns <- c(
  "Gene stable ID", "Transcript stable ID", "Gene name",
  "GO term accession", "GO term name", "GO term definition",
  "GO domain", "GO term evidence code"
)

term_parts <- vector("list", length(files))
link_parts <- vector("list", length(files))
seen_parts <- vector("list", length(files))
raw_rows <- 0
empty_go_rows <- 0

# Read and reduce each batch separately
for (i in seq_along(files)) {
  d <- fread(
    files[i], sep = "\t", quote = "",
    colClasses = "character", na.strings = NULL,
    encoding = "UTF-8", showProgress = FALSE
  )
  stopifnot(identical(names(d), expected_columns))
  
  setnames(d, c(
    "gene_id", "transcript_id", "downloaded_gene_name",
    "go_id", "go_name", "go_definition", "go_domain", "evidence_code"
  ))
  
  raw_rows <- raw_rows + nrow(d)
  seen_parts[[i]] <- unique(d$gene_id)
  empty_go_rows <- empty_go_rows + sum(d$go_id == "")
  d <- d[go_id != ""]
  
  stopifnot(
    all(grepl("^GO:[0-9]{7}$", d$go_id)),
    all(d$go_domain %chin% c(
      "", "biological_process",
      "molecular_function", "cellular_component"
    ))
  )
  
  term_parts[[i]] <- unique(
    d[, .(go_id, go_name, go_definition, go_domain)]
  )
  link_parts[[i]] <- unique(
    d[, .(gene_id, transcript_id, go_id, evidence_code)]
  )
  
  if (i %% 20L == 0L || i == length(files)) {
    message("Processed ", i, "/", length(files), " batches")
  }
}

# One definition per GO term
terms <- unique(rbindlist(term_parts))

# Check for conflicting non-empty descriptions
conflicts <- terms[, .(
  names_found = uniqueN(go_name[go_name != ""]),
  definitions_found = uniqueN(go_definition[go_definition != ""]),
  domains_found = uniqueN(go_domain[go_domain != ""])
), by = go_id][
  names_found > 1L | definitions_found > 1L | domains_found > 1L
]

if (nrow(conflicts)) {
  print(conflicts)
  stop("Conflicting non-empty GO metadata.")
}

# Use available descriptions for the same GO ID; preserve missing values
pick_description <- function(x) {
  available <- unique(x[x != ""])
  if (length(available)) available[1L] else ""
}

terms <- terms[, lapply(.SD, pick_description),
               by = go_id,
               .SDcols = c("go_name", "go_definition", "go_domain")
]

# Preserve distinct transcripts and evidence codes
links_before <- rbindlist(link_parts)
links <- unique(links_before)
seen <- unique(unlist(seen_parts, use.names = FALSE))

stopifnot(
  all(seen %chin% genes$gene_id),
  all(links$gene_id %chin% genes$gene_id),
  all(links$go_id %chin% terms$go_id)
)

setorder(terms, go_id)
setorder(links, gene_id, transcript_id, go_id, evidence_code)
links[, go_annotation_id := .I]
links[, source_release := "Ensembl_Jun2026"]
setcolorder(links, c(
  "go_annotation_id", "gene_id", "transcript_id",
  "go_id", "evidence_code", "source_release"
))

# Gene coverage, including genes without returned GO annotations
annotated <- unique(links$gene_id)
coverage <- genes[, .(
  input_genes = .N,
  returned_genes = sum(gene_id %chin% seen),
  genes_with_go = sum(gene_id %chin% annotated),
  returned_without_go = sum(
    (gene_id %chin% seen) & !(gene_id %chin% annotated)
  ),
  not_returned = sum(!(gene_id %chin% seen))
), by = species_id]

coverage[, species := c("Mouse", "Human", "Drill")[
  match(species_id, c("1", "2", "3"))
]]
setorder(coverage, species_id)

missing_genes <- genes[
  !(gene_id %chin% annotated),
  .(gene_id, gene_name, species_id)
]

summary <- data.table(
  metric = c(
    "raw_rows", "empty_go_rows", "unique_go_terms",
    "unique_annotation_records", "duplicates_removed",
    "annotations_missing_evidence", "annotations_missing_transcript"
  ),
  value = c(
    raw_rows, empty_go_rows, nrow(terms), nrow(links),
    nrow(links_before) - nrow(links),
    sum(links$evidence_code == ""),
    sum(links$transcript_id == "")
  )
)

fwrite(terms, file.path(output, "bespoke_go_term.csv"))
fwrite(links, file.path(output, "bespoke_gene_go_link.csv"))
# Compressed copy for GitHub distribution
fwrite(links, file.path(output, "bespoke_gene_go_link.csv.gz"), compress = "gzip")
fwrite(coverage, file.path(output, "go_coverage.csv"))
fwrite(missing_genes, file.path(output, "genes_without_go.csv"))
fwrite(summary, file.path(output, "go_cleaning_summary.csv"))

print(coverage)
print(summary)
message("CLEANING COMPLETE: ", output)


fwrite(
  terms[go_name == "" | go_definition == "" | go_domain == ""],
  file.path(output, "go_missing_metadata.csv")
)
