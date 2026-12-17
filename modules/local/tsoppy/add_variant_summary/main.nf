process TSOPPY_ADDVARIANTSUMMARY {
    tag "${meta1.id}"
    label 'process_low'

    container "registry.hub.docker.com/inpred/tsoppy:1.0.0"

    input:
    tuple val(meta1), path(output_dir)
    tuple val(meta2), path(nomenclature)
    tuple val(meta3), path(tso500_file_paths)

    output:
    tuple val(meta1), path("*.variant_summary.tsv"), emit: variant_summary_tsv
    tuple val("${task.process}"), val('tsoppy'), eval("tsoppy version | sed 's/tsoppy version //'"), topic: versions, emit: versions_tsoppy

    when:
    task.ext.when == null || task.ext.when

    script:
    def args          = task.ext.args ?: ''
    def prefix        = task.ext.prefix ?: "${meta1.id}"

    """
    tsoppy add-variant-summary \\
        --results-directory ${output_dir} \\
        --inpred-nomenclature ${nomenclature} \\
        --config-yaml ${tso500_file_paths} \\
        --output-file ${prefix}.variant_summary.tsv \\
        ${args}
    """

    stub:
    def prefix        = task.ext.prefix ?: "${meta1.id}"

    """
    touch ${prefix}.variant_summary.tsv
    """
}
