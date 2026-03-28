# BUSCO Nextflow Pipeline

一个基于 Nextflow DSL2 的 BUSCO 基因组组装质量评估流程，使用 Pixi 管理运行环境。

## 设计目标

- 使用 `pixi` 统一管理 `nextflow`、`busco` 和 Java 依赖
- 对多个组装文件按样本并行运行 BUSCO
- 支持直接输入 `.fa/.fasta/.fna/.fas`、`.gz` 和 NCBI dataset `.zip`
- 保留 BUSCO 原始结果目录和 `logs/busco.log`
- 额外保存每个样本的标准输出、标准错误和执行脚本
- 通过 Nextflow 参数控制线程、内存、时间和并发数量
- 自动生成 `timeline`、`trace`、`report` 和 `dag` 报告

## 目录结构

- `main.nf`: 主工作流
- `modules/local/busco_run.nf`: 单样本 BUSCO 执行模块
- `modules/local/prepare_assembly_input.nf`: 输入标准化，负责解压 `.zip/.gz`
- `modules/local/collect_busco_summaries.nf`: 汇总各样本 BUSCO summary 为 TSV
- `nextflow.config`: 默认参数、资源限制和 profile
- `pixi.toml`: Pixi 环境定义
- `params.example.yml`: 示例参数文件

## 初始化环境

```bash
pixi install
```

环境安装完成后，可以直接通过 Pixi 运行 Nextflow：

```bash
pixi run nextflow -version
pixi run busco --version
```

## 软件与数据版本记录

以下版本信息为本项目在 `2026-03-28` 的实际运行记录：

- `pixi`: `0.65.0`
- `BUSCO`: `6.0.0`
- `Nextflow`: `25.10.4 build 11173`
- `OpenJDK`: `17.0.17-internal`
- `BUSCO lineage`: `lepidoptera_odb12`
- `BUSCO lineage domain`: `eukaryota`
- `BUSCO lineage creation_date`: `2025-07-01`
- `BUSCO lineage number_of_BUSCOs`: `5760`
- `BUSCO lineage number_of_species`: `79`
- `BUSCO lineage OrthoDB_version`: `12.0`
- `BUSCO lineage dataset_version`: `01`

当前本地 lineage 缓存路径：

```text
/home/liueic/busco-pipeline/busco_downloads/lineages/lepidoptera_odb12
```

说明：

- 同一 `lineage` 在同一个 `--busco_download_path` 下只需下载一次
- 后续运行其他鳞翅目基因组时，可以直接复用 `lepidoptera_odb12`
- 如果希望完全离线运行，可以在本地已有缓存的前提下加 `--offline true`

## 运行方式

本地运行：

```bash
pixi run nextflow run main.nf \
  -profile local \
  -params-file params.example.yml \
  --input_pattern 'data/input/*.zip' \
  --lineage insecta_odb12 \
  --outdir results \
  -resume
```

SLURM 运行：

```bash
pixi run nextflow run main.nf \
  -profile slurm \
  -params-file params.example.yml \
  --input_pattern 'data/input/*.zip' \
  --lineage insecta_odb12 \
  --outdir results \
  -resume
```

如果你已经提前下载了 lineage 数据库，可以启用离线模式：

```bash
pixi run nextflow run main.nf \
  -profile local \
  --input_pattern 'data/input/*.zip' \
  --lineage /path/to/lineages/insecta_odb12 \
  --offline true \
  --busco_download_path busco_downloads \
  -resume
```

如果你希望让 BUSCO 自动判断谱系：

```bash
pixi run nextflow run main.nf \
  -profile local \
  --input_pattern 'data/assemblies/*.fa.gz' \
  --auto_lineage true \
  --lineage ''
```

## 关键参数

- `--input_pattern`: 输入组装文件 glob，可直接写成 `data/input/*.zip`
- `--lineage`: BUSCO lineage 名称或本地 lineage 路径
- `--auto_lineage`: 自动选择 lineage
- `--offline`: 离线模式
- `--busco_download_path`: BUSCO 数据集缓存目录
- `--busco_threads`: 单个 BUSCO 任务使用的线程数
- `--busco_memory`: 单个 BUSCO 任务的内存需求，例如 `64.GB`
- `--busco_time`: 单个 BUSCO 任务的时间上限，例如 `48.h`
- `--max_parallel_busco`: 同时并发的 BUSCO 任务数
- `--max_cpus`: 单任务 CPU 的全局上限
- `--max_memory`: 单任务内存的全局上限
- `--max_time`: 单任务时间的全局上限
- `--publish_mode`: 输出发布方式，默认 `copy`
- `--busco_extra_args`: 传递给 BUSCO 的附加参数

## 输出说明

每个样本的结果会发布到 `results/busco/<sample_id>/`，其中包括：

- 完整 BUSCO 结果目录 `<sample_id>/`
- `<sample_id>.busco.stdout.log`
- `<sample_id>.busco.stderr.log`
- `<sample_id>.command.sh`
- `<sample_id>.versions.txt`

输入标准化阶段会自动把 `.zip/.gz` 解成可直接供 BUSCO 使用的 FASTA。对于 NCBI dataset ZIP，流程会优先选择包内的 `*_genomic.fna`。

BUSCO 原生日志保存在：

```text
results/busco/<sample_id>/<sample_id>/logs/busco.log
```

所有样本汇总表保存在：

```text
results/summary/busco_summary.tsv
```

Nextflow 性能报告保存在：

```text
results/reports/
```

## 实验记录

### 2026-03-28 鳞翅目样本试运行

输入压缩包：

```text
/home/liueic/busco-pipeline/data/input/GCA_947578815.1.zip
```

压缩包内实际被流程选中的基因组 FASTA：

```text
ncbi_dataset/data/GCA_947578815.1/GCA_947578815.1_ilEpiRame1.1_genomic.fna
```

试运行命令：

```bash
pixi run nextflow run main.nf \
  -profile local \
  --input_pattern 'data/input/GCA_947578815.1.zip' \
  --lineage lepidoptera_odb12 \
  --outdir results-run-20260328 \
  --max_parallel_busco 1 \
  --busco_threads 12 \
  --busco_memory '48.GB' \
  --busco_time '72.h' \
  -resume
```

试运行状态：

- 该任务已成功进入 BUSCO 实际分析阶段
- `bbtools` 已完成
- `miniprot_index` 已完成
- 任务在 `miniprot_align` 阶段被手动停止
- 因为是手动中止，本次没有生成最终的 BUSCO 完整性统计结果

对应输出目录：

```text
/home/liueic/busco-pipeline/results-run-20260328
```

对应 BUSCO 下载缓存目录：

```text
/home/liueic/busco-pipeline/busco_downloads
```

## 验证流程结构

不安装 BUSCO 数据库也可以先做一次结构验证：

```bash
pixi run nextflow run main.nf \
  -profile local \
  -stub-run \
  --input_pattern 'examples/genomes/*.fa' \
  --lineage insecta_odb12 \
  --outdir results-stub
```

## 说明

- 流程默认保留 `work/` 目录，方便排查问题和复用缓存
- `.zip` 输入会在任务目录内自动定位并提取 genome FASTA
- `.fa.gz` 输入会在任务目录内先解压再交给 BUSCO
- 如果在集群上运行，需要保证项目目录下的 `.pixi/` 环境对计算节点可见
