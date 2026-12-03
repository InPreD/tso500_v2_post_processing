/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
include { ADD_VARIANT_SUMMARY    } from '../modules/local/tsoppy/add_variant_summary/main'
include { METRIC_PLOTS           } from '../modules/local/tsoppy/metric_plots/main'
include { paramsSummaryMap       } from 'plugin/nf-schema'
include { softwareVersionsToYAML } from '../subworkflows/nf-core/utils_nfcore_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow TSO500_V2_POST_PROCESSING {

    take:
    ch_samplesheet           // channel: samplesheet read in from --input
    illumina_output_dir      // string: path to the directory of the Illumina output
    illumina_output_root_dir // string: path to the root directory of the Illumina output
    inpred_nomenclature      // string: path to the nomenclature.yaml file
    tso500_file_paths        // string: path to the tso500_file_paths.yaml file
    main:

    ch_versions = Channel.empty()

    //
    // MODULE: Run tsoppy/metric_plots
    //
    ch_illumina_output_root_dir = Channel.fromPath(illumina_output_root_dir).map{ it -> [ [ id: it.simpleName ], it ] }
    ch_inpred_nomenclature = Channel.fromPath(inpred_nomenclature).map{ it -> [ [ id: it.simpleName ], it ] }
    ch_tso500_file_paths = Channel.fromPath(tso500_file_paths).map{ it -> [ [ id: it.simpleName ], it ] }
    METRIC_PLOTS (
        ch_illumina_output_root_dir,
        ch_inpred_nomenclature,
        ch_tso500_file_paths
    )

    //
    // MODULE: Run tsoppy/add_variant_summary
    //
    ch_illumina_output_dir = Channel.fromPath(illumina_output_dir).map{ it -> [ [ id: it.simpleName ], it ] }
    ADD_VARIANT_SUMMARY (
        ch_illumina_output_dir,
        ch_inpred_nomenclature,
        ch_tso500_file_paths
    )

    //
    // Collate and save software versions
    //
    softwareVersionsToYAML(ch_versions)
        .collectFile(
            storeDir: "${params.outdir}/pipeline_info",
            name:  'tso500_v2_post_processing_software_'  + 'mqc_'  + 'versions.yml',
            sort: true,
            newLine: true
        ).set { ch_collated_versions }

    emit:
    versions       = ch_versions                 // channel: [ path(versions.yml) ]

}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
