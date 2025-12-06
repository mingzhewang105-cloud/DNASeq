#!/bin/bash
source /data/software/miniconda3/bin/activate GWAS

echo "=== 启动所有样本分析（串行运行） ==="
for r1 in /data/mzwang/test/*_1.fastq.gz; do
    r2="${r1/_1.fastq.gz/_2.fastq.gz}"
    if [ -f "$r2" ]; then
        sample=$(basename "$r1" | sed 's/_1.*//')
        echo ">>> 处理样本: $sample"
        ./run_gwas_pipeline.sh "$r1" "$r2"
    fi
done

echo "所有样本处理完成！"
echo "=== GVCF 列表 ==="
ls -lh /data/mzwang/results/*/*.g.vcf 2>/dev/null || echo "未找到 GVCF 文件"
