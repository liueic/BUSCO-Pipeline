nextflow.enable.dsl = 2

include { PREPARE_ASSEMBLY_INPUT } from './modules/local/prepare_assembly_input'
include { BUSCO_RUN } from './modules/local/busco_run'
include { COLLECT_BUSCO_SUMMARIES } from './modules/local/collect_busco_summaries'

def sanitizeSampleId(assembly) {
    def name = assembly.name
    name = name.replaceFirst(/(?i)\.zip$/, '')
    if (name.endsWith('.gz')) {
        name = name[0..-4]
    }
    name = name.replaceFirst(/(?i)\.(fa|fasta|fna|fas)$/, '')
    name = name.replaceAll(/[^A-Za-z0-9._-]+/, '_')
    return name
}

workflow {
    main:
    if (!params.input_pattern) {
        exit 1, "Missing required parameter: --input_pattern"
    }

    if (!params.lineage && !params.auto_lineage) {
        exit 1, "Provide --lineage or enable --auto_lineage true"
    }

    log.info """
    ============================================================
    BUSCO Assembly QC Pipeline
    ============================================================
    Input pattern       : ${params.input_pattern}
    Output directory    : ${params.outdir}
    Work directory      : ${params.workdir}
    BUSCO mode          : ${params.busco_mode}
    Lineage             : ${params.lineage ?: 'auto-lineage'}
    Offline             : ${params.offline}
    Download cache      : ${params.busco_download_path}
    BUSCO threads/job   : ${params.busco_threads}
    Max parallel jobs   : ${params.max_parallel_busco}
    Max CPUs allowed    : ${params.max_cpus}
    Max memory allowed  : ${params.max_memory}
    Max time allowed    : ${params.max_time}
    Publish mode        : ${params.publish_mode}
    ============================================================
    """

    ch_assemblies = Channel
        .fromPath(params.input_pattern, checkIfExists: true)
        .map { assembly -> tuple(sanitizeSampleId(assembly), assembly) }

    prepared_inputs = PREPARE_ASSEMBLY_INPUT(ch_assemblies)
    busco_results = BUSCO_RUN(prepared_inputs.assembly)
    summary_table = COLLECT_BUSCO_SUMMARIES(busco_results.summary_txt.collect())

    emit:
    prepared_fastas = prepared_inputs.assembly
    run_dirs = busco_results.run_dir
    summary_tsv = summary_table.summary_tsv
}
