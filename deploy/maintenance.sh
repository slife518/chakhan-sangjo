#!/usr/bin/env bash
# 매일 실행: 보유 기간(1년)이 지난 신청을 지우고 DB를 백업합니다. 백업은 7일간 보관합니다.
set -euo pipefail
umask 077
DIR=/var/backups/chakhan-sangjo
mkdir -p "$DIR"

mysql -e "DELETE FROM chakhan_sangjo.estimate_requests WHERE created_at < NOW() - INTERVAL 1 YEAR"

OUT="$DIR/$(date +%F).sql.gz"
mysqldump --single-transaction --databases chakhan_sangjo | gzip > "$OUT.tmp"
mv "$OUT.tmp" "$OUT"
find "$DIR" -name '*.sql.gz' -mtime +6 -delete
