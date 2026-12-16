nextflow.enable.dsl=2


toolParams = params.tools.bwamaptools

process BWAMAPTOOLS__MAPPING_SUMMARY {

    container toolParams.container
    label 'compute_resources__default','compute_resources__24hqueue'

    input:
        path(summary_script)
        tuple val(sampleId),
              path(bam),
              path(bai)

    output:
        tuple val(sampleId),
              path("${sampleId}.mapping_stats.tsv")

    script:
        def sampleParams = params.parseConfig(sampleId, params.global, toolParams)
        processParams = sampleParams.local
        """
        bash "${summary_script}" \
            ${sampleId} \
            ${bam} \
        """
}

