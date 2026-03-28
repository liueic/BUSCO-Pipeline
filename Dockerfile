FROM condaforge/mambaforge:24.11.3-2 AS base

LABEL maintainer="liueic"
LABEL description="BUSCO assembly quality control pipeline"
LABEL version="0.1.0"

# Install busco and all dependencies via conda in a single layer
RUN mamba install -y -n base -c conda-forge -c bioconda \
        busco=6.0.0 \
        python=3.12 \
    && mamba clean -afy

# Augustus config must be writable for BUSCO
ENV AUGUSTUS_CONFIG_PATH=/opt/conda/config

WORKDIR /data
