process TSOPPY_METRICPLOTS {
    tag "${meta1.id}"
    label 'process_low'

    container "registry.hub.docker.com/inpred/tsoppy:1.0.0"

    input:
    tuple val(meta1), path(output_root_dir)
    tuple val(meta2), path(nomenclature)
    tuple val(meta3), path(tso500_file_paths)

    output:
    tuple val(meta1), path("master_metrics_table.tsv")    , emit: master_metrics_table_tsv
    tuple val(meta1), path("joint_sequencing_QC_file.tsv"), emit: joint_sequencing_qc_file_tsv
    tuple val(meta1), path("*.pdf")                       , emit: metric_plots_pdf, optional: true
        tuple val("${task.process}"), val('tsoppy'), eval("tsoppy version | sed 's/tsoppy version //'"), topic: versions, emit: versions_tsoppy

    when:
    task.ext.when == null || task.ext.when

    script:
    def args          = task.ext.args ?: ''
    def input_glob    = task.ext.glob ? "${output_root_dir}/${task.ext.glob}" : "${output_root_dir}"

    """
    tsoppy metric-plots \\
        --input-glob '${input_glob}' \\
        --inpred-nomenclature ${nomenclature} \\
        --config-yaml ${tso500_file_paths} \\
        ${args}
    """

    stub:
    """
    touch master_metrics_table.tsv
    touch joint_sequencing_QC_file.tsv
    touch dragen_metric_plots.pdf
    """
}
