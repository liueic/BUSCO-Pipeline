process BUSCO_RUN {
    tag "${sample_id}"
    label 'busco'

    publishDir(
        { "${params.outdir}/busco/${sample_id}" },
        mode: params.publish_mode,
        overwrite: true
    )

    input:
    tuple val(sample_id), path(assembly)

    output:
    tuple val(sample_id), path("${sample_id}"), emit: run_dir
    path("${sample_id}.short_summary.txt"), emit: summary_txt
    path("${sample_id}.busco.stdout.log"), emit: stdout_log
    path("${sample_id}.busco.stderr.log"), emit: stderr_log
    path("${sample_id}.command.sh"), emit: command_sh
    path("${sample_id}.versions.txt"), emit: versions

    script:
    def extraArgs = (params.busco_extra_args instanceof Boolean)
        ? ''
        : params.busco_extra_args?.toString()?.trim()

    def buscoArgs = [
        '--in "${input_fasta}"',
        "--out '${sample_id}'",
        '--out_path .',
        "--mode '${params.busco_mode}'",
        params.lineage ? "--lineage_dataset '${params.lineage}'" : null,
        params.auto_lineage ? '--auto-lineage' : null,
        params.offline ? '--offline' : null,
        params.busco_download_path ? "--download_path '${params.busco_download_path}'" : null,
        extraArgs ? "${extraArgs}" : null,
        "--cpu ${task.cpus}"
    ].findAll { it }.join(" \\\n        ")

    """
    set -euo pipefail

    input_fasta='${assembly}'
    if [[ '${assembly.name}' == *.gz ]]; then
        input_fasta='${sample_id}.input.fasta'
        gzip -cd '${assembly}' > "\${input_fasta}"
    fi

    busco --version > '${sample_id}.versions.txt'
    cp .command.sh '${sample_id}.command.sh'

    busco \\
        ${buscoArgs} \\
        > >(tee '${sample_id}.busco.stdout.log') \\
        2> >(tee '${sample_id}.busco.stderr.log' >&2)

    summary_file="\$(find '${sample_id}' -maxdepth 1 -type f -name 'short_summary*.txt' | sort | grep 'short_summary.specific' | head -n 1 || true)"
    if [[ -z "\${summary_file}" ]]; then
        summary_file="\$(find '${sample_id}' -maxdepth 1 -type f -name 'short_summary*.txt' | sort | head -n 1 || true)"
    fi

    if [[ -z "\${summary_file}" ]]; then
        echo 'No BUSCO summary file found' >&2
        exit 1
    fi

    cp "\${summary_file}" '${sample_id}.short_summary.txt'
    """

    stub:
    """
    set -euo pipefail

    mkdir -p '${sample_id}/logs'

    cat <<'EOF' > '${sample_id}/logs/busco.log'
[INFO] Stub BUSCO log for ${sample_id}
EOF

    cat <<'EOF' > '${sample_id}/short_summary.specific.stublineage.${sample_id}.txt'
# Summarized benchmarking in BUSCO notation for file ${sample_id}
# BUSCO was run in mode: ${params.busco_mode}
C:95.0%[S:93.0%,D:2.0%],F:3.0%,M:2.0%,n:1000
EOF

    cp '${sample_id}/short_summary.specific.stublineage.${sample_id}.txt' '${sample_id}.short_summary.txt'
    : > '${sample_id}.busco.stdout.log'
    : > '${sample_id}.busco.stderr.log'
    printf 'busco\\tstub\\n' > '${sample_id}.versions.txt'
    cp .command.sh '${sample_id}.command.sh'
    """
}
