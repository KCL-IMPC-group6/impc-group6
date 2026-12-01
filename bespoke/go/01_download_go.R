library(httr)

# Run from the repository root
input <- "data/processed/bespoke/bespoke_gene.csv"
out <- "data/raw/bespoke_go"
raw_dir <- file.path(out, "batches")
query_dir <- file.path(out, "queries")

if (!file.exists(input)) stop("Run this script from the impc-group6 repository root.")
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(query_dir, recursive = TRUE, showWarnings = FALSE)

# Fixed Ensembl archive
endpoint <- "https://jun2026.archive.ensembl.org/biomart/martservice"

genes <- read.csv(input, colClasses = "character",
                  check.names = FALSE, na.strings = character())

datasets <- c(
  "1" = "mmusculus_gene_ensembl",
  "2" = "hsapiens_gene_ensembl",
  "3" = "mleucophaeus_gene_ensembl"
)
species <- c("1" = "mouse", "2" = "human", "3" = "drill")

# Retain transcript IDs and evidence for traceability
attributes <- c(
  "ensembl_gene_id", "ensembl_transcript_id",
  "external_gene_name", "go_id", "name_1006",
  "definition_1006", "namespace_1003", "go_linkage_type"
)

writeLines(
  c(
    paste("Endpoint:", endpoint),
    paste("Started:", Sys.time()),
    paste("Input:", input),
    paste("Input MD5:", unname(tools::md5sum(input))),
    paste("Attributes:", paste(attributes, collapse = ","))
  ),
  file.path(out, "download_source.txt")
)

# Validate each response before saving it
valid_response <- function(txt, ids) {
  if (grepl("Query ERROR|BioMart::Exception", txt)) return(FALSE)
  
  d <- tryCatch(
    read.delim(
      text = txt, check.names = FALSE,
      colClasses = "character", quote = "",
      comment.char = "", na.strings = character()
    ),
    error = function(e) NULL
  )
  
  if (is.null(d) || ncol(d) != length(attributes)) return(FALSE)
  if (!"Gene stable ID" %in% names(d)) return(FALSE)
  if (!nrow(d)) return(FALSE)
  all(d[["Gene stable ID"]] %in% ids)
}

# Download in batches; completed batches are reused
for (sid in names(datasets)) {
  ids <- sort(unique(genes$gene_id[genes$species_id == sid]))
  writeLines(ids, file.path(query_dir, paste0(species[sid], "_gene_ids.txt")))
  batches <- split(ids, ceiling(seq_along(ids) / 200))
  
  for (i in seq_along(batches)) {
    batch <- batches[[i]]
    stem <- sprintf("%s_%04d", species[sid], i)
    dest <- file.path(raw_dir, paste0(stem, ".tsv"))
    
    xml <- paste0(
      '<?xml version="1.0" encoding="UTF-8"?>',
      '<Query virtualSchemaName="default" formatter="TSV" ',
      'header="1" uniqueRows="1" datasetConfigVersion="0.6">',
      '<Dataset name="', datasets[sid], '" interface="default">',
      '<Filter name="ensembl_gene_id" value="',
      paste(batch, collapse = ","), '"/>',
      paste0('<Attribute name="', attributes, '"/>', collapse = ""),
      '</Dataset></Query>'
    )
    writeLines(xml, file.path(query_dir, paste0(stem, ".xml")))
    
    if (file.exists(dest)) {
      cached <- rawToChar(readBin(dest, "raw", n = file.info(dest)$size))
      if (valid_response(cached, batch)) {
        message(stem, " cached")
        next
      }
    }
    
    success <- FALSE
    for (attempt in 1:3) {
      txt <- tryCatch({
        response <- GET(
          endpoint, query = list(query = xml),
          timeout(180), user_agent("IMPC-Group6-GO-download")
        )
        stop_for_status(response)
        content(response, as = "text", encoding = "UTF-8")
      }, error = function(e) {
        message("Attempt ", attempt, ": ", conditionMessage(e))
        NULL
      })
      
      if (!is.null(txt) && valid_response(txt, batch)) {
        partial <- paste0(dest, ".part")
        writeBin(charToRaw(txt), partial)
        if (file.exists(dest)) unlink(dest)
        if (!file.rename(partial, dest)) stop("Cannot save: ", dest)
        success <- TRUE
        break
      }
      Sys.sleep(3 * attempt)
    }
    
    if (!success) stop("Download stopped at ", stem, "; rerun to resume.")
    message(stem, " saved — batch ", i, "/", length(batches))
    Sys.sleep(0.3)
  }
}

message("DOWNLOAD COMPLETE")
message("Raw files: ", raw_dir)
message("Queries and input IDs: ", query_dir)
