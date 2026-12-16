nextflow.enable.dsl=2

//////////////////////////////////////////////////////
// process imports:
include { SCTK__BARCODE_CORRECTION; } from './processes/barcode_correction.nf'
include { SCTK__BARCODE_10X_SCATAC_FASTQ; } from './processes/barcode_10x_scatac_fastqs.nf'
include { SCTK__EXTRACT_AND_CORRECT_BIORAD_BARCODE; } from './processes/extract_and_correct_biorad_barcode.nf'

include {
    SIMPLE_PUBLISH as PUBLISH_BC_STATS;
    SIMPLE_PUBLISH as PUBLISH_BR_BC_STATS;
} from '../../src/utils/processes/utils.nf'

//////////////////////////////////////////////////////
//  Define the workflow


/* Barcode correction */
workflow barcode_correction {
    take:
        data

    main:

        whitelists = params.tools.singlecelltoolkit.barcode_correction.whitelist
        if (!whitelists.values().any { it }) {
            if(!params.containsKey('quiet')) {
                println("No whitelist files were found in 'params.tools.singlecelltoolkit.barcode_correction.whitelist'. Skipping barcode correction for standard-type samples.")
            }
            // run barcode demultiplexing on each read+barcode:
            fastq_dex = SCTK__BARCODE_10X_SCATAC_FASTQ(data)
        } else {
            data_wl = data.map { sampleId, technology, pe1, barcode, pe2 ->
                def whitelist = whitelists[technology]
                if (!whitelist)
                    error "No barcode whitelist configured for sample $sampleId (technology '$technology')"
                def path = file(whitelist)
                if (!path.exists())
                    error "Missing barcode whitelist for sample $sampleId (technology '$technology'): $path"
                tuple(sampleId, technology, pe1, barcode, pe2, path)
            }

            // run barcode correction against a whitelist:
            fastq_bc_corrected = SCTK__BARCODE_CORRECTION(data_wl)
            PUBLISH_BC_STATS(fastq_bc_corrected.map { it -> tuple(it[0], it[5]) }, '.corrected.bc_stats.log', 'reports/barcode')

            // run barcode demultiplexing on each read+barcode:
            fastq_dex = SCTK__BARCODE_10X_SCATAC_FASTQ(
                fastq_bc_corrected.map { it -> tuple(*it[0..4]) }
            )
        }

    emit:
        fastq_dex
}


workflow biorad_bc {

    take:
        data_biorad

    main:

        /* run BioRad barcode correction and debarcoding separately: */
        // using singlecelltoolkit:
        fastq_dex_br = SCTK__EXTRACT_AND_CORRECT_BIORAD_BARCODE(data_biorad.map{ it -> tuple(it[0], it[1], it[2], it[4]) })
        PUBLISH_BR_BC_STATS(fastq_dex_br.map { it -> tuple(it[0], it[3]) }, '.corrected.bc_stats.log', 'reports/barcode')

    emit:
        fastq_dex_br.map { it -> tuple(*it[0..2]) }

}

