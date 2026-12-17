/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    IMPORT MODULES / SUBWORKFLOWS / FUNCTIONS
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

include { FILTER_HETS_TSV              } from '../modules/local/filter_hets_tsv/main'
include { GATK4_ADDORREPLACEREADGROUPS } from '../modules/nf-core/gatk4/addorreplacereadgroups'
include { GATK4_COLLECTALLELICCOUNTS   } from '../modules/local/gatk4/collectalleliccounts/main'
include { GATK4_COLLECTREADCOUNTS      } from '../modules/nf-core/gatk4/collectreadcounts'
include { GATK4_DENOISEREADCOUNTS      } from '../modules/nf-core/gatk4/denoisereadcounts'
include { GATK4_MODELSEGMENTS          } from '../modules/nf-core/gatk4/modelsegments'
include { TSOPPY_ADDVARIANTSUMMARY     } from '../modules/local/tsoppy/add_variant_summary/main'
include { TSOPPY_METRICPLOTS           } from '../modules/local/tsoppy/metric_plots/main'
include { paramsSummaryMap             } from 'plugin/nf-schema'
include { softwareVersionsToYAML       } from '../subworkflows/nf-core/utils_nfcore_pipeline'

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    RUN MAIN WORKFLOW
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/

workflow TSO500_V2_POST_PROCESSING {

    take:
    ch_samplesheet               // channel: samplesheet read in from --input
    illumina_output_dir          // string: path to the directory of the Illumina output
    illumina_output_root_dir     // string: path to the root directory of the Illumina output
    inpred_nomenclature          // string: path to the nomenclature.yaml file
    reference                    // string: path to reference file
    reference_dict               // string: path to reference file dict
    reference_fai                // string: path to reference file fai
    tso500_file_paths            // string: path to the tso500_file_paths.yaml file
    tso500_interval_list         // string: path to the tso500 interval list bed file
    tso500_panel_of_normals_bed  // string: path to the tso500 panel of normals bed file
    tso500_panel_of_normals_hdf5 // string: path to the tso500 panel of normals hdf5 file
    outdir                       // string: path to output directory
    main:

    ch_versions = channel.empty()

    //
    // MODULE: Run tsoppy/metric_plots
    //
    ch_illumina_output_root_dir = channel.fromPath(illumina_output_root_dir)
        // add meta object with the illumina output root directory name
        .map{ it ->
            [ [ id: it.simpleName ], it ]
        }
    ch_inpred_nomenclature = channel.fromPath(inpred_nomenclature)
        // add meta object with the nomenclature file name
        .map{ it ->
            [ [ id: it.simpleName ], it ]
        }
    ch_tso500_file_paths = channel.fromPath(tso500_file_paths)
        // add meta object with the tso500 file paths file name
        .map{ it ->
            [ [ id: it.simpleName ], it ]
        }
    TSOPPY_METRICPLOTS (
        ch_illumina_output_root_dir,
        ch_inpred_nomenclature,
        ch_tso500_file_paths
    )

    //
    // MODULE: Run tsoppy/add_variant_summary
    //
    ch_illumina_output_dir = Channel.fromPath(illumina_output_dir)
        // add meta object with the illumina output directory name
        .map{ it ->
            [ [ id: it.simpleName ], it ]
        }
    TSOPPY_ADDVARIANTSUMMARY (
        ch_illumina_output_dir,
        ch_inpred_nomenclature,
        ch_tso500_file_paths
    )

    //
    // MODULE: Run gatk4/addorreplacereadgroups
    //
    GATK4_ADDORREPLACEREADGROUPS(ch_samplesheet, channel.value([ [], [] ]), channel.value([ [], [] ]))

    //
    // MODULE: Run gatk4/collectreadcounts
    //
    def ch_gatk4_collectreadcounts_input = GATK4_ADDORREPLACEREADGROUPS.out.bam
        // join gatk4 addorreplacereadgroups output bam and bai according to meta object
        .join(GATK4_ADDORREPLACEREADGROUPS.out.bai)
        // add gatk4 preprocessintervals output interval list
        .combine(
            // create channel from tso500 interval list bed file
            channel.fromPath(tso500_interval_list)
                // ensure it is a single item channel
                .first()
        )
    GATK4_COLLECTREADCOUNTS(ch_gatk4_collectreadcounts_input, channel.value([ [], [] ]), channel.value([ [], [] ]), channel.value([ [], [] ]))

    //
    // MODULE: Run gatk4/denoisereadcounts
    //
    ch_tso500_panel_of_normals_hdf5 = channel.fromPath(tso500_panel_of_normals_hdf5)
        // add meta object with the panel of normals hdf5 file name
        .map{ it ->
            [ [ id: it.simpleName ], it ]
        }
    GATK4_DENOISEREADCOUNTS(GATK4_COLLECTREADCOUNTS.out.hdf5, ch_tso500_panel_of_normals_hdf5)

    //
    // MODULE: Run gatk4/collectalleliccounts
    //
    def ch_gatk4_collectalleliccounts_input = GATK4_ADDORREPLACEREADGROUPS.out.bam
        // add extract filtered gatk calls output bed
        .combine(
            channel.fromPath(tso500_panel_of_normals_bed)
                // ensure it is a single item channel
                .first()
        )
    def ch_reference = channel.fromPath(reference)
        // ensure it is a single item channel
        .first()
        // add meta object with the reference file name
        .map{ fasta ->
            [ [ id: fasta.simpleName ], fasta ]
        }
    def ch_reference_dict = channel.fromPath(reference_dict)
        // ensure it is a single item channel
        .first()
        // add meta object with the reference dict file name
        .map{ dict ->
            [ [ id: dict.simpleName ], dict ]
        }
    def ch_reference_fai = channel.fromPath(reference_fai)
        // ensure it is a single item channel
        .first()
        // add meta object with the reference fai file name
        .map{ fai ->
            [ [ id: fai.simpleName ], fai ]
        }
    GATK4_COLLECTALLELICCOUNTS(ch_gatk4_collectalleliccounts_input, ch_reference, ch_reference_fai, ch_reference_dict)

    //
    // MODULE: Run gatk4/modelsegments
    //
    def ch_gatk4_modelsegments_input = GATK4_DENOISEREADCOUNTS.out.denoised
        // join gatk4 collectalleliccounts output tsv according to meta object
        .join(GATK4_COLLECTALLELICCOUNTS.out.tsv)
    GATK4_MODELSEGMENTS(ch_gatk4_modelsegments_input)

    //
    // MODULE: Run filter_hets_tsv
    //
    FILTER_HETS_TSV(GATK4_MODELSEGMENTS.out.tsv)

    //
    // Collate and save software versions
    //
    def topic_versions = channel.topic("versions")
        // remove consecutively repeated items
        .distinct()
        // divide items into two channels whether they are a Path or not
        .branch { entry ->
            versions_file: entry instanceof Path
            versions_tuple: true
        }

    def topic_versions_string = topic_versions.versions_tuple
        // map process to tool and version
        .map { process, tool, version ->
            [ process[process.lastIndexOf(':')+1..-1], "  ${tool}: ${version}" ]
        }
        // combine tool and version string according to process
        .groupTuple(by:0)
        // remove duplicates and sort tool and version strings, then format process: tool: version as YAML
        .map { process, tool_versions ->
            tool_versions.unique().sort()
            "${process}:\n${tool_versions.join('\n')}"
        }

    def ch_collated_versions = softwareVersionsToYAML(ch_versions.mix(topic_versions.versions_file))
        // concatenate topic version strings
        .mix(topic_versions_string)
        // write versions to a single file
        .collectFile(
            storeDir: "${outdir}/pipeline_info",
            name:  'tso500_v2_reference_preparation_software_'  + 'versions.yml',
            sort: true,
            newLine: true
        )

    emit:
    versions       = ch_versions                 // channel: [ path(versions.yml) ]

}

/*
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
    THE END
~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
*/
