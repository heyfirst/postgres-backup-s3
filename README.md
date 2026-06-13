# postgres-backup-s3

Docker images to periodically back up a PostgreSQL database to Google Cloud Storage (GCS) or S3-compatible storage, and to restore from backup as needed.

Uses **gsutil** (Google Cloud SDK) for GCS uploads and **rclone** for S3-compatible endpoints.

# Usage

## Backup

```yaml
services:
  postgres:
    image: postgres:18
    environment:
      POSTGRES_USER: user
      POSTGRES_PASSWORD: password

  backup:
    image: heyfirst/postgres-backup-s3:18
    environment:
      SCHEDULE: '@weekly'     # optional
      BACKUP_KEEP_DAYS: 7     # optional
      PASSPHRASE: passphrase  # optional
      S3_REGION: region
      S3_ACCESS_KEY_ID: key
      S3_SECRET_ACCESS_KEY: secret
      S3_BUCKET: my-bucket
      S3_PREFIX: backup
      S3_ENDPOINT: https://storage.googleapis.com  # for GCS
      POSTGRES_HOST: postgres
      POSTGRES_DATABASE: dbname
      POSTGRES_USER: user
      POSTGRES_PASSWORD: password
```

- Images are tagged by the major PostgreSQL version supported: `14`, `15`, `16`, `17`, `18`.
- The `SCHEDULE` variable determines backup frequency. See go-cron schedules documentation [here](http://godoc.org/github.com/robfig/cron#hdr-Predefined_schedules). Omit to run the backup immediately and then exit.
- If `PASSPHRASE` is provided, the backup will be encrypted using GPG.
- Run `docker exec <container name> sh backup.sh` to trigger a backup ad-hoc.
- If `BACKUP_KEEP_DAYS` is set, backups older than this many days will be deleted from S3.
- Set `S3_ENDPOINT` to `https://storage.googleapis.com` for GCS, or leave empty for AWS S3.

## Restore

> [!CAUTION]
> DATA LOSS! All database objects will be dropped and re-created.

### ... from latest backup

```sh
docker exec <container name> sh restore.sh
```

> [!NOTE]
> If your bucket has more than a 1000 files, the latest may not be restored -- only one `ls` command is used

### ... from specific backup

```sh
docker exec <container name> sh restore.sh <timestamp>
```

# Development

## Build the image locally

`POSTGRES_VERSION` determines the PostgreSQL version. See [`build-and-push-images.yml`](.github/workflows/build-and-push-images.yml) for the latest mapping.

```sh
DOCKER_BUILDKIT=1 docker build --build-arg POSTGRES_VERSION=18 .
```

## Run a simple test environment with Docker Compose

```sh
cp template.env .env
# fill out your secrets/params in .env
docker compose up -d
```

# Acknowledgements

This project is a fork and re-structuring of @schickling's [postgres-backup-s3](https://github.com/schickling/dockerfiles/tree/master/postgres-backup-s3) and [postgres-restore-s3](https://github.com/schickling/dockerfiles/tree/master/postgres-restore-s3), and @eeshugerman's [postgres-backup-s3](https://github.com/eeshugerman/postgres-backup-s3).

## Changes from upstream

- Uses **gsutil** (Google Cloud SDK) instead of aws-cli for native GCS support
- Uses **rclone** for S3-compatible storage providers
- Support for PostgreSQL 14-18
- Uses `pg_dump`'s `custom` format (see [docs](https://www.postgresql.org/docs/10/app-pgdump.html))
- Drop and re-create all database objects on restore
- Backup blobs and all schemas by default
- Filter backups on S3/GCS by database name
- Support encrypted (password-protected) backups
- Support for restoring from a specific backup by timestamp
- Support for auto-removal of old backups
