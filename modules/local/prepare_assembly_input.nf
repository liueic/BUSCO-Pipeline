process PREPARE_ASSEMBLY_INPUT {
    tag "${sample_id}"
    label 'prepare'

    input:
    tuple val(sample_id), path(source_file)

    output:
    tuple val(sample_id), path("${sample_id}.assembly.fa"), emit: assembly
    path("${sample_id}.input_manifest.txt"), emit: manifest

    script:
    """
    set -euo pipefail

    python3 - '${source_file}' '${sample_id}.assembly.fa' '${sample_id}.input_manifest.txt' <<'PY'
import gzip
import pathlib
import re
import shutil
import sys
import zipfile

source = pathlib.Path(sys.argv[1])
dest = pathlib.Path(sys.argv[2])
manifest = pathlib.Path(sys.argv[3])

fasta_pattern = re.compile(r'\\.(fa|fna|fasta|fas)(\\.gz)?\$', re.IGNORECASE)
exclude_pattern = re.compile(r'(cds|rna|transcript|protein|pep|cdna)', re.IGNORECASE)
preferred_pattern = re.compile(r'_genomic\\.(fa|fna|fasta|fas)(\\.gz)?\$', re.IGNORECASE)


def copy_stream(reader, writer):
    shutil.copyfileobj(reader, writer, length=1024 * 1024)


def write_manifest(**items):
    with manifest.open("w") as handle:
        for key, value in items.items():
            handle.write(f"{key}\\t{value}\\n")


suffixes = [part.lower() for part in source.suffixes]

if suffixes and suffixes[-1] == ".zip":
    with zipfile.ZipFile(source) as zf:
        candidates = []
        for info in zf.infolist():
            if info.is_dir():
                continue
            if not fasta_pattern.search(info.filename):
                continue
            base = pathlib.PurePosixPath(info.filename).name
            score = 3
            if preferred_pattern.search(base):
                score = 0
            elif "genomic" in base.lower() and not exclude_pattern.search(base):
                score = 1
            elif not exclude_pattern.search(base):
                score = 2
            candidates.append((score, -info.file_size, info.filename))

        if not candidates:
            raise SystemExit(f"No FASTA-like genome file found in ZIP archive: {source}")

        candidates.sort()
        selected = candidates[0][2]

        with zf.open(selected) as reader:
            if selected.lower().endswith(".gz"):
                with gzip.GzipFile(fileobj=reader, mode="rb") as zipped_reader, dest.open("wb") as writer:
                    copy_stream(zipped_reader, writer)
            else:
                with dest.open("wb") as writer:
                    copy_stream(reader, writer)

        write_manifest(
            source_path=str(source),
            source_type="zip",
            extracted_member=selected,
        )
elif suffixes and suffixes[-1] == ".gz":
    with gzip.open(source, "rb") as reader, dest.open("wb") as writer:
        copy_stream(reader, writer)
    write_manifest(
        source_path=str(source),
        source_type="gzip",
        extracted_member=str(source.name),
    )
else:
    if not fasta_pattern.search(source.name):
        raise SystemExit(f"Unsupported input type: {source}")
    shutil.copyfile(source, dest)
    write_manifest(
        source_path=str(source),
        source_type="plain",
        extracted_member=str(source.name),
    )
PY
    """

    stub:
    """
    set -euo pipefail

    cp '${source_file}' '${sample_id}.assembly.fa'
    cat <<EOF > '${sample_id}.input_manifest.txt'
source_path	${source_file}
source_type	stub
extracted_member	${source_file}
EOF
    """
}
