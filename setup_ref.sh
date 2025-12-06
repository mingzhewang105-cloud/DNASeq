#!/bin/bash
set -euo pipefail
source /data/software/miniconda3/bin/activate GWAS

REF_DIR="/data/mzwang/ref"
mkdir -p "$REF_DIR"
cd "$REF_DIR"

echo "=== 准备参考基因组索引 ==="

cp /data/data2025/huxu/ref.fa "$REF_DIR/" 2>/dev/null || true
cp /data/data2025/huxu/ref.dict "$REF_DIR/" 2>/devnull || true
cp /data/data2025/huxu/ref.fa.fai "$REF_DIR/" 2>/dev/null || true

[ -f ref.fa.fai ] || samtools faidx ref.fa
[ -f ref.dict ] || java -jar /data/mzwang/software/picard.jar CreateSequenceDictionary R=ref.fa O=ref.dict
[ -f ref.fa.bwt ] || bwa index ref.fa

echo "所有索引完成！"
ls -lh ref.*
