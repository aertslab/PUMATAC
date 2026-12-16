PUMATAC
==============

Pipeline for Universal Mapping of ATAC-seq

The rapid workflow corrects cell barcodes, trims paired reads, aligns them
and produces indexed BAM and fragment files. It also reports barcode
overlaps. Cell filtering and count matrices are separate downstream steps.

Local Docker run
----------------

Use Java 11, `Nextflow 21.04.3 <https://github.com/nextflow-io/nextflow/releases/tag/v21.04.3>`_,
and Docker on Linux. Install Graphviz for the optional workflow diagram.
The Docker profile mounts your home directory. Run only trusted images.

1. Start in a working directory. Set ``repo`` to the absolute path of your
   checkout. Import the Docker fragment image as described below.
2. Prepare the reference and the whitelist for your technology.
   The example uses GRCh38, classic BWA and 10x sample SRR23906908.
   Run the SRA commands below to prepare its three FASTQs.
3. Run these commands in the same working directory. The reference
   download and index build are only necessary once.

.. code-block:: bash

    repo=/absolute/path/to/PUMATAC
    resources=https://resources.aertslab.org/papers/PUMATAC/PUMATAC_dependencies
    ref=PUMATAC_dependencies/genomes/hg38_bwa
    wl=PUMATAC_dependencies/whitelists
    mkdir -p "$ref" "$wl"
    curl -fL "$resources/genomes/hg38_bwamem2/genome.fa" -o "$ref/genome.fa"
    curl -fL "$resources/whitelists/737K-cratac-v1.REVCOMP.txt.gz" -o "$wl/737K-cratac-v1.REVCOMP.txt.gz"
    docker run --rm -u "$(id -u):$(id -g)" -v "$PWD/$ref:/ref" --entrypoint bwa \
        vibsinglecellnf/bwamaptools:bwa-mem2-2.2.1-zlibng-2.0.6 index /ref/genome.fa

    printf 'sample_name\ttechnology\tfastq_PE1_path\tfastq_barcode_path\tfastq_PE2_path\n' > metadata.tsv
    printf 'VIB_10xv2_1\tatac_revcomp\t%s\t%s\t%s\n' \
        "$PWD/SRR23906908_1.fastq.gz" "$PWD/SRR23906908_2.fastq.gz" "$PWD/SRR23906908_3.fastq.gz" >> metadata.tsv

    nextflow config "$repo/main_atac.nf" -profile atac_preprocess_rapid,docker,atac_low_memory > rapid.config
    nextflow -C rapid.config run "$repo/main_atac.nf" -entry atac_preprocess_rapid

For Bio-Rad ddSEQ, the barcode is in the first mate. Before you run Nextflow, use this row
with the same header and supply your two FASTQ paths. Skip the 10x whitelist.

.. code-block:: bash

    printf 'BIO_ddseq_3\tbiorad\t%s\t\t%s\n' "$PWD/BIO_ddseq_3_R1.fastq.gz" "$PWD/BIO_ddseq_3_R2.fastq.gz" >> metadata.tsv

For HyDrop ATAC v1 (2x384, 10-base linker), use R1 and R3 as the mates.
Set the technology to ``hydrop_v1`` for raw R2. If you already removed
the linker, use ``hydrop_2x384`` and supply the extracted barcode FASTQ.

For example, to use raw HyDrop v1 reads with the header above, run the following commands.

.. code-block:: bash

    curl -fL "$resources/whitelists/hydrop_384x384.REVCOMP.txt.gz" -o "$wl/hydrop_384x384.REVCOMP.txt.gz"
    printf 'EPF_hydrop_1\thydrop_v1\t%s\t%s\t%s\n' "$PWD/R1.fastq.gz" "$PWD/R2.fastq.gz" "$PWD/R3.fastq.gz" >> metadata.tsv

Regenerate ``rapid.config`` after changing branches or profiles.
To resume a run, append ``-resume`` to the run command.
A short subset checks the workflow. It can yield too few barcode
overlaps for a useful threshold.

Docker fragment image
---------------------

The 2024 fragment tool is missing from Docker Hub. Run
``bash "$repo/scripts/import-fragment-image.sh"`` once with Docker, curl, GNU tar,
sha256sum and unsquashfs installed. The script checks the archived image
and imports it locally. To reuse a download, pass the image path as the
first argument. The Docker profile selects the imported image.

SRA input for 10x ATAC
----------------------

For runs such as SRR23906908, the middle read is the cell barcode.
Some FASTQ exports omit technical reads and rename R3 as the second file.
Use SRA Toolkit to check the layout and extract all three reads together.
For a local SRA Lite archive, the following commands select the first
million spots. Remove ``-X 1000000`` for the full run.

.. code-block:: bash

    vdb-dump ./SRR23906908.sralite -R 1 -C READ_LEN,READ_TYPE
    fastq-dump --split-files --gzip -X 1000000 ./SRR23906908.sralite

For this sample the lengths are 50, 16 and 50 bases. Set technology to
``atac_revcomp`` and use files 1, 2 and 3 for ``fastq_PE1_path``,
``fastq_barcode_path`` and ``fastq_PE2_path`` respectively.
SRA Lite preserves sequences but simplifies quality scores.

Local memory profile
--------------------

Add ``atac_low_memory`` to the rapid profile to schedule up to 32 GB of
local tasks. This profile uses classic BWA-MEM, a 12 GB mapping request,
3 million bases per batch and 384 MB per sort thread. Build a separate
index with ``bwa index PUMATAC_dependencies/genomes/hg38_bwa/genome.fa``.
The default profile still uses BWA-MEM2. The aligners can give different results.

Rapid workflow outputs
----------------------

Use ``out/data/fragments/<sample>.fragments.raw.tsv.gz`` and its tabix
index. The rapid workflow no longer publishes a second identical copy
as ``<sample>.fragments.tsv.gz``. Barcode merging remains a separate step.
Mapping statistics now describe the final BAM for each sample.


See ``out/data/bam`` for alignments and ``out/data/reports/barcard``
for overlap scores. The HTML report, plot and filtered pairs are in
``out/notebooks``. A header-only table means no pairs passed the threshold.

Further reading
---------------

- `PUMATAC tutorial <https://github.com/aertslab/PUMATAC_tutorial>`_
- `PUMATAC on Zenodo <https://doi.org/10.5281/zenodo.7764884>`_
- `De Rop et al., Nature Biotechnology (2023) <https://doi.org/10.1038/s41587-023-01881-x>`_
