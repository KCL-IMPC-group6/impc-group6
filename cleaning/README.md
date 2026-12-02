# Group 6 IMPC data cleaning workflow

The workflow in `data_cleaning.Rmd` cleans the supplied per-analysis CSV files against `IMPC_SOP_2026.csv`. Each source file contains field/value pairs for one analysis. Files are checked individually before accepted records are assembled into a single table.

## 1. Prepare the SOP and validation rules

The script first creates `SOP_clean.csv` from the supplied SOP. Based on the SOP examples and remarks, it sets `analysis_id` to exactly 12 characters, increases the maximum `strain_name` length from 25 to 26, and increases the maximum `lacz_*` value length from 19 to 20. It also extracts allowed values from the SOP remarks so that fields such as `strain_name`, `mouse_life_stage`, and `lacz_*` can be checked against those lists. The lists are derived from the SOP rather than retyped separately into each check.

The reusable `data_SOP()` function then checks field names, the number of fields, required fields, values, formats, and ranges. It recognises the source labels `parameter_stable_id` and `p_value` as the SOP fields `parameter_id` and `pvalue`. It flags a missing `gene_symbol`, fewer than 20 fields, or fewer than 11 fields beginning `lacz_`. It also checks analysis and MGI ID formats, parameter ID patterns, allele notation, gene-symbol patterns, allowed categorical values, string lengths, and whether a numeric p-value lies between 0 and 1. This function is run after each cleaning round and again on the final table.

## 2. Round 1: inspect the raw files

Every CSV in the Group 6 input directory is read as a two-column field/value file and passed to `data_SOP()`. Files that pass are copied to `clean_data/`; files with one or more findings are copied to `clean_error/`. The script records the filename, field, original value, and reason for each finding in `error_summary_1.csv`. This separates files that already meet the SOP from files requiring further review while retaining the individual source files.

## 3. Round 2: apply rule-based corrections

The script processes files in `clean_error/` and applies corrections where a consistent rule can be used. Examples include trimming spaces, removing accidental trailing characters from analysis or MGI IDs, standardising case and punctuation in gene and allele symbols, and matching LacZ statuses, strain names, and life stages to allowed SOP values. When an allele symbol supplies a missing gene-symbol prefix, the prefix can be used to fill the missing symbol.

Parameter IDs are normalised and checked against accepted patterns. The workflow preserves the hyphens in an `M-G-P_...` ID when it has the expected three numeric groups, so that it remains consistent with the official IMPReSS ID. A numeric p-value outside 0-1 is changed to `NA`; it is not changed to zero or silently truncated. After correction, each file is checked again. Files that pass move to `clean_data/`, and remaining findings are written to `error_summary_2.csv`.

## 4. Round 3: review special gene symbols

Some legitimate gene symbols do not fit the general case pattern, including checked identifiers and `Rik` names. The script normalises certain all-capital names, updates the corresponding allele prefix where appropriate, and allows only the reviewed gene-symbol exceptions. It reruns `data_SOP()` on each file. An approved gene symbol does not exempt errors in other fields: a file moves to `clean_data/` only when no other findings remain. Remaining findings are recorded in `error_summary_3.csv`.

## 5. Round 4: correct individually reviewed files

The remaining files are handled through explicit, file-specific corrections. These include restoring misspelled field names such as `laczLiver` and `parameterStableId`, reconstructing a missing `analysis_id` from its filename, identifying a missing field name from its value and context, and filling selected missing gene symbols from checked MGI accession IDs. One recorded strain name is matched to the closest allowed SOP value. Corrections are limited to the named records and the conditions coded for them; missing values without a supported correction remain `NA`.

The files are checked again with `data_SOP()`, with the same narrow gene-symbol exceptions used in Round 3. Files that pass move to `clean_data/`. Any remaining findings are written to `error_summary_4.csv`. A final manual review found no further files requiring correction, so the four rounds of file-level QC and cleaning were complete.

## 6. Combine records and resolve duplicate analysis IDs

For each accepted file, the workflow converts its field/value pairs into one wide row and writes all rows to `combined_clean_data.csv`. It removes identical duplicate rows. For records that still share an `analysis_id`, it compares the non-missing values field by field: complementary values are combined when there is no disagreement, while differing values are marked as a conflict.

Rows with unresolved conflicts are excluded from `final_clean_data.csv`. If any occur, the script writes the **combined conflicting rows** to `conflict_manual_check.csv` for review; it does not write the original duplicate rows to that file. The remaining unique and consistently merged rows form `final_clean_data.csv`.

For example, the raw file `an1341284196.csv` contains the out-of-range p-value `1.381722639`, which is first changed to `NA`. A second record with the same `analysis_id` has the valid p-value `0.381722639`, so the final merged record retains `0.381722639`.

## 7. Check the final table

The final stage compares the raw-file count with the numbers of accepted and unresolved files, checks that the combined row count matches the accepted-file count, and verifies that the final `analysis_id` values are non-empty, unique, and equal to the expected set after excluding conflicts. It converts each final row back to field/value form and runs `data_SOP()` again. Only the reviewed gene-symbol exceptions are ignored at this stage; errors in other fields remain reportable. The script prints the counts, check results, and any remaining SOP findings.
