#! /bin/sh

set -eu
set -o pipefail

source ./env.sh

echo "Creating backup of $POSTGRES_DATABASE@$POSTGRES_HOST:$POSTGRES_PORT ..."
pg_dump --format=custom \
        -h $POSTGRES_HOST \
        -p $POSTGRES_PORT \
        -U $POSTGRES_USER \
        -d $POSTGRES_DATABASE \
        $PGDUMP_EXTRA_OPTS \
        > db.dump

dump_size=$(du -h db.dump | cut -f1)
echo "Dump complete: $dump_size"

timestamp=$(date +"%Y-%m-%dT%H:%M:%S")
gs_uri_base="gs://${S3_BUCKET}/${S3_PREFIX}/${POSTGRES_DATABASE}_${timestamp}.dump"

if [ -n "$PASSPHRASE" ]; then
  echo "Encrypting backup..."
  rm -f db.dump.gpg
  gpg --symmetric --batch --passphrase "$PASSPHRASE" db.dump
  rm db.dump
  local_file="db.dump.gpg"
  gs_uri="${gs_uri_base}.gpg"
else
  local_file="db.dump"
  gs_uri="$gs_uri_base"
fi

echo "Uploading $local_file ($dump_size) to $gs_uri ..."
gsutil cp "$local_file" "$gs_uri"
rm "$local_file"

echo "Backup complete: $gs_uri"

if [ -n "$BACKUP_KEEP_DAYS" ]; then
  sec=$((86400*BACKUP_KEEP_DAYS))
  date_from_remove=$(date -d "@$(($(date +%s) - sec))" +%Y-%m-%d)

  echo "Removing old backups from $S3_BUCKET..."
  gsutil ls "gs://${S3_BUCKET}/${S3_PREFIX}/${POSTGRES_DATABASE}_" \
    | while read -r obj; do
        obj_date=$(echo "$obj" | grep -oP '\d{4}-\d{2}-\d{2}' || true)
        if [ -n "$obj_date" ] && [ "$obj_date" \< "$date_from_remove" ]; then
          echo "Removing $obj"
          gsutil rm "$obj"
        fi
      done
  echo "Removal complete."
fi
