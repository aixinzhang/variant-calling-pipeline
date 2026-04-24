# Variant Calling Pipeline

A Nextflow DSL2 pipeline for germline variant calling from paired-end Illumina sequencing data.
Goes from raw FASTQ files to a quality-controlled VCF in a single command.

## Overview

This pipeline implements a standard germline variant calling workflow:
**Tools used**:
- [FastQC](https://www.bioinformatics.babraham.ac.uk/projects/fastqc/) — quality control of raw reads
- [fastp](https://github.com/OpenGene/fastp) — adapter trimming and quality filtering
- [BWA-MEM](https://github.com/lh3/bwa) — short-read alignment to the reference genome
- [samtools](http://www.htslib.org/) — BAM sorting and indexing
- [bcftools](https://samtools.github.io/bcftools/) — variant calling (mpileup + call)

## Pipeline Diagram
## Requirements

- [Nextflow](https://www.nextflow.io/) ≥ 23.04
- One of:
  - **Local execution**: tools installed (FastQC, fastp, BWA, samtools, bcftools)
  - **Conda profile**: conda installed
  - **Docker profile**: Docker installed
  - **AWS profile**: AWS Batch + S3 set up

## Quick Start

### 1. Install Nextflow

```bash
conda install -c bioconda nextflow openjdk
```

### 2. Prepare input

Place your paired-end FASTQ files and reference genome in the `data/` folder:
Generate BWA index files if needed:

```bash
bwa index data/chr21.fa
samtools faidx data/chr21.fa
```

### 3. Run the pipeline

```bash
# Local execution (uses tools in your PATH)
nextflow run main.nf -profile standard

# Specify custom inputs
nextflow run main.nf \
    --reads "data/sample_R{1,2}.fastq.gz" \
    --reference data/chr21.fa \
    --outdir my_results
```

## Output Structure
## Available Profiles

| Profile | Description |
|---------|-------------|
| `standard` | Use tools from your current PATH |
| `conda` | Auto-install per-process conda environments |
| `docker` | Run each process in a Docker container |
| `aws_batch` | Submit jobs to AWS Batch (cloud execution) |

## Configuration

Pipeline parameters are defined in `nextflow.config`. Override at runtime with `--paramName value`:

| Parameter | Default | Description |
|-----------|---------|-------------|
| `--reads` | `data/test_R{1,2}.fastq.gz` | Input FASTQ pair pattern |
| `--reference` | `data/chr21.fa` | Reference genome FASTA |
| `--outdir` | `results` | Output directory |

## Test Data

This pipeline was tested with simulated paired-end reads from human chromosome 21. Test data setup:

- 266,736 read pairs (533,472 reads total)
- 100 bp paired-end Illumina-style reads
- Reference: GRCh38 chromosome 21 (~47 Mb)

Pipeline produced 652 variants on the test dataset (covering ~3.3% of chr21 at modest depth).

## Architecture Notes

This pipeline follows Nextflow DSL2 best practices:

- Each tool is encapsulated as a separate `process`
- Processes are connected via channels in the `workflow` block
- Resource allocation and execution environment are controlled via `nextflow.config`
- Execution profiles allow seamless transition from laptop → HPC → cloud

## Roadmap

- [ ] Add GATK HaplotypeCaller as alternative variant caller
- [ ] Add variant annotation (VEP / SnpEff)
- [ ] Add MultiQC summary across all samples
- [ ] Optimize for multi-sample cohort processing
- [ ] Add nf-core compliance

## Author

**Aixin Zhang**
Scientific Data Analyst at Allen Institute for Brain Science
Built as a learning exercise transitioning from academic spatial transcriptomics to industry NGS pipelines.

## License

MIT

