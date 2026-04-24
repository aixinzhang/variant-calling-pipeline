#!/usr/bin/env nextflow

/*
 * Custom variant calling pipeline
 * FASTQ -> QC -> trimmed FASTQ -> BAM -> VCF
 * Author: Aixin Zhang
 */

nextflow.enable.dsl = 2

// Pipeline parameters with defaults
params.reads     = "$projectDir/data/test_R{1,2}.fastq.gz"
params.reference = "$projectDir/data/chr21.fa"
params.outdir    = "$projectDir/results"

// Print pipeline header
log.info """
=================================
 VARIANT CALLING PIPELINE
=================================
 reads     : ${params.reads}
 reference : ${params.reference}
 outdir    : ${params.outdir}
=================================
"""

/*
 * Process 1: FastQC on raw reads
 */
process FASTQC {
    tag "$sample_id"
    publishDir "${params.outdir}/fastqc", mode: 'copy'

    input:
    tuple val(sample_id), path(reads)

    output:
    path("*_fastqc.{html,zip}"), emit: reports

    script:
    """
    fastqc \\
        --threads ${task.cpus} \\
        ${reads[0]} \\
        ${reads[1]}
    """
}

/*
 * Process 2: Trim reads with fastp
 */
process FASTP {
    tag "$sample_id"
    publishDir "${params.outdir}/fastp", mode: 'copy'

    input:
    tuple val(sample_id), path(reads)

    output:
    tuple val(sample_id), path("${sample_id}_R{1,2}.trim.fastq.gz"), emit: trimmed
    path("${sample_id}_fastp.json"),                                 emit: json
    path("${sample_id}_fastp.html"),                                 emit: html

    script:
    """
    fastp \\
        -i ${reads[0]} \\
        -I ${reads[1]} \\
        -o ${sample_id}_R1.trim.fastq.gz \\
        -O ${sample_id}_R2.trim.fastq.gz \\
        --detect_adapter_for_pe \\
        --json ${sample_id}_fastp.json \\
        --html ${sample_id}_fastp.html \\
        --thread ${task.cpus}
    """
}

/*
 * Process 3: Align reads with BWA-MEM and sort with samtools
 */
process BWA_MEM {
    tag "$sample_id"
    publishDir "${params.outdir}/alignment", mode: 'copy'

    input:
    tuple val(sample_id), path(reads)
    path(reference)
    path(reference_indexes)

    output:
    tuple val(sample_id), path("${sample_id}.bam"), path("${sample_id}.bam.bai"), emit: bam

    script:
    """
    bwa mem \\
        -t ${task.cpus} \\
        -R "@RG\\tID:${sample_id}\\tSM:${sample_id}\\tPL:ILLUMINA\\tLB:${sample_id}_lib" \\
        ${reference} \\
        ${reads[0]} \\
        ${reads[1]} \\
    | samtools sort -@ ${task.cpus} -o ${sample_id}.bam -

    samtools index ${sample_id}.bam
    """
}

/*
 * Process 4: Call variants with bcftools
 */
process BCFTOOLS_CALL {
    tag "$sample_id"
    publishDir "${params.outdir}/variants", mode: 'copy'

    input:
    tuple val(sample_id), path(bam), path(bai)
    path(reference)
    path(reference_indexes)

    output:
    tuple val(sample_id), path("${sample_id}.vcf.gz"), emit: vcf

    script:
    """
    bcftools mpileup \\
        -f ${reference} \\
        -q 20 -Q 20 \\
        --threads ${task.cpus} \\
        ${bam} \\
    | bcftools call \\
        -mv \\
        --ploidy 2 \\
        -Oz \\
        -o ${sample_id}.vcf.gz \\
        --threads ${task.cpus}
    """
}

/*
 * Workflow: connect the processes
 */
workflow {

    // Channel of input read pairs
    read_pairs_ch = Channel
        .fromFilePairs(params.reads, checkIfExists: true)

    // Channel for reference and its indexes
    reference_ch         = Channel.fromPath(params.reference, checkIfExists: true)
    reference_indexes_ch = Channel.fromPath("${params.reference}.*", checkIfExists: true).collect()

    // Run pipeline steps
    FASTQC(read_pairs_ch)
    FASTP(read_pairs_ch)
    BWA_MEM(FASTP.out.trimmed, reference_ch.first(), reference_indexes_ch)
    BCFTOOLS_CALL(BWA_MEM.out.bam, reference_ch.first(), reference_indexes_ch)
}
