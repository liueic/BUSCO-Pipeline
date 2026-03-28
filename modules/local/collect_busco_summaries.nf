process COLLECT_BUSCO_SUMMARIES {
    tag 'busco-summary'

    publishDir(
        "${params.outdir}/summary",
        mode: params.publish_mode,
        overwrite: true
    )

    input:
    path(summary_txt_files)

    output:
    path('busco_summary.tsv'), emit: summary_tsv

    script:
    def summaries = summary_txt_files.collect { "'${it}'" }.join(' ')

    """
    set -euo pipefail

    python3 - ${summaries} <<'PY'
import csv
import pathlib
import re
import sys

metric_pattern = re.compile(
    r"C:(?P<complete>[0-9.]+)%\\[S:(?P<single>[0-9.]+)%,D:(?P<duplicated>[0-9.]+)%\\],"
    r"F:(?P<fragmented>[0-9.]+)%,M:(?P<missing>[0-9.]+)%,n:(?P<total>\\d+)"
)
mode_pattern = re.compile(r"# BUSCO was run in mode: (?P<mode>\\S+)")

rows = []
for summary_path in sys.argv[1:]:
    path = pathlib.Path(summary_path)
    sample_id = path.name.replace(".short_summary.txt", "")
    metrics = None
    mode = ""

    with path.open() as handle:
        for line in handle:
            stripped = line.strip()
            if not metrics:
                match = metric_pattern.search(stripped)
                if match:
                    metrics = match.groupdict()
                    continue
            if not mode:
                match = mode_pattern.search(stripped)
                if match:
                    mode = match.group("mode")

    if not metrics:
        raise SystemExit(f"Unable to parse BUSCO summary: {summary_path}")

    rows.append(
        {
            "sample_id": sample_id,
            "mode": mode,
            "complete_pct": metrics["complete"],
            "single_copy_pct": metrics["single"],
            "duplicated_pct": metrics["duplicated"],
            "fragmented_pct": metrics["fragmented"],
            "missing_pct": metrics["missing"],
            "total_buscos": metrics["total"],
            "summary_file": str(path),
        }
    )

fieldnames = [
    "sample_id",
    "mode",
    "complete_pct",
    "single_copy_pct",
    "duplicated_pct",
    "fragmented_pct",
    "missing_pct",
    "total_buscos",
    "summary_file",
]

rows.sort(key=lambda item: item["sample_id"])

with open("busco_summary.tsv", "w", newline="") as handle:
    writer = csv.DictWriter(handle, fieldnames=fieldnames, delimiter="\\t")
    writer.writeheader()
    writer.writerows(rows)
PY
    """

    stub:
    """
    cat <<'EOF' > busco_summary.tsv
sample_id	mode	complete_pct	single_copy_pct	duplicated_pct	fragmented_pct	missing_pct	total_buscos	summary_file
demo	genome	95.0	93.0	2.0	3.0	2.0	1000	demo/short_summary.specific.stublineage.demo.txt
EOF
    """
}
