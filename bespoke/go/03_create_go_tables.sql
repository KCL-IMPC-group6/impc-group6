-- GO term table; select the target integrated database before execution.

CREATE TABLE `bespoke_go_term` (
  `go_id` varchar(10) NOT NULL,
  `go_name` varchar(255) DEFAULT NULL,
  `go_definition` text,
  `go_domain` varchar(32) DEFAULT NULL,
  PRIMARY KEY (`go_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


-- GO annotations; requires the existing bespoke_gene table.

CREATE TABLE `bespoke_gene_go_link` (
  `go_annotation_id` bigint unsigned NOT NULL,
  `gene_id` varchar(32) NOT NULL,
  `transcript_id` varchar(32) NOT NULL,
  `go_id` varchar(10) NOT NULL,
  `evidence_code` varchar(10) NOT NULL DEFAULT '',
  `source_release` varchar(32) NOT NULL,
  PRIMARY KEY (`go_annotation_id`),
  UNIQUE KEY `uq_gene_go_annotation` (`gene_id`,`transcript_id`,`go_id`,`evidence_code`,`source_release`),
  KEY `fk_bespoke_go_term` (`go_id`),
  CONSTRAINT `fk_bespoke_go_gene` FOREIGN KEY (`gene_id`) REFERENCES `bespoke_gene` (`gene_id`),
  CONSTRAINT `fk_bespoke_go_term` FOREIGN KEY (`go_id`) REFERENCES `bespoke_go_term` (`go_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;