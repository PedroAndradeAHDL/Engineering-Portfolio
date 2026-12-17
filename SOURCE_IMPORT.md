# Extracted source import verification

The supplied source supplement was imported into `portfolio-redesign`. The recursive Git tree was checked against `SOURCE_MANIFEST.json`: all 942 listed paths exist, with matching byte sizes. This is a path-and-size check, not an independent SHA-256 verification of every remote file. The original archives are retained where relevant.

The imported source preserves the original project-relative layout, separates the RISC-V main, golden model and UVM variants, and includes GPU validation results and FPGA programming files. No new hardware tests, builds or simulations were performed during the redesign.

Review third-party redistribution rights and collaborator permissions before merging. Original historical content is not erased by this branch.

[Source manifest](SOURCE_MANIFEST.json) · [Portfolio](README.md)
