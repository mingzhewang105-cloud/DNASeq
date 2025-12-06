#!/bin/bash
set -euo pipefail

# 激活环境
source /data/software/miniconda3/bin/activate GWAS

# ==================== 固定配置 ====================
REFERENCE="/data/mzwang/ref/ref.fa"
PICARD_JAR="/data/mzwang/software/picard.jar"
GATK_JAR="/data/software/gatk-4.6.2.0/gatk-package-4.6.2.0-local.jar"  # 直接用 JAR
OUTPUT_BASE="/data/mzwang/results"
THREADS=24
# ==============================================

input_file_1="$1"
input_file_2="$2"

[ -z "$input_file_1" ] || [ -z "$input_file_2" ] && {
    echo "Usage: $0 <read1.fq.gz> <read2.fq.gz>"
    exit 1
}

input_file_1=$(realpath "$input_file_1")
input_file_2=$(realpath "$input_file_2")

[ ! -f "$input_file_1" ] || [ ! -f "$input_file_2" ] && {
    echo "Error: 输入文件不存在！"
    exit 1
}

sample=$(basename "$input_file_1" | sed 's/_1\.fastq\.gz$//' | sed 's/_1\.fq\.gz$//')
output_dir="${OUTPUT_BASE}/${sample}_output"
mkdir -p "$output_dir"
cd "$output_dir"

echo "=== 开始处理样本: $sample ==="

# 1. fastp
echo "[1/9] fastp 质控..."
fastp -i "$input_file_1" -I "$input_file_2" \
    -q 20 -u 50 -l 50 -e 20 \
    -o "${sample}_clean_1.fastq.gz" -O "${sample}_clean_2.fastq.gz" \
    -h "${sample}_fastp.html" -j "${sample}_fastp.json" -w $THREADS

# 2. BWA
echo "[2/9] BWA MEM..."
bwa mem -t $THREADS -aM "$REFERENCE" \
    "${sample}_clean_1.fastq.gz" "${sample}_clean_2.fastq.gz" > "${sample}_aligned.sam"

# 3. SAM → BAM
echo "[3/9] SAM to BAM..."
samtools view -@ 8 -bS "${sample}_aligned.sam" > "${sample}_aligned.bam"

# 4. 排序
echo "[4/9] Sort BAM..."
samtools sort -@ 12 -m 8G -T "${sample}_tmp" -o "${sample}_sorted.bam" "${sample}_aligned.bam"

# 5. 索引
echo "[5/9] Index..."
samtools index "${sample}_sorted.bam"

# 6. 加读组
echo "[6/9] Add Read Groups..."
java -Xmx240g -jar "$PICARD_JAR" AddOrReplaceReadGroups \
    I="${sample}_sorted.bam" O="${sample}_sorted_rg.bam" \
    RGLB=lib1 RGPL=illumina RGPU="$sample" RGSM="$sample"

# 7. 去重
echo "[7/9] Mark Duplicates..."
java -Xmx240g -jar "$PICARD_JAR" MarkDuplicates \
    I="${sample}_sorted_rg.bam" O="${sample}_dups_marked.bam" \
    M="${sample}_dups_metrics.txt" MAX_FILE_HANDLES_FOR_READ_ENDS_MAP=1000 \
    REMOVE_DUPLICATES=false

# 8. 索引
echo "[8/9] Build Index..."
java -Xmx8g -jar "$PICARD_JAR" BuildBamIndex \
    I="${sample}_dups_marked.bam" O="${sample}_dups_marked.bai"

# 9. GATK GVCF —— 关键：直接用 JAR，永不依赖 wrapper
echo "[9/9] GATK HaplotypeCaller (GVCF)..."
java -Xmx240g -jar "$GATK_JAR" HaplotypeCaller \
    -R "$REFERENCE" \
    -I "${sample}_dups_marked.bam" \
    -ERC GVCF \
    -mbq 20 \
    --output-mode EMIT_ALL_CONFIDENT_SITES \
    -O "${sample}.raw.snps.indels.g.vcf"

# 清理
echo "清理中间文件..."
rm -f "${sample}_clean_"*.fastq.gz "${sample}_aligned.sam" \
      "${sample}_aligned.bam" "${sample}_sorted.bam"* \
      "${sample}_sorted_rg.bam" "${sample}_dups_metrics.txt"

echo "=== 完成！GVCF: ${sample}.raw.snps.indels.g.vcf ==="
