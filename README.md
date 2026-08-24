# Linux Application Log Disaster Recovery Backup

A lightweight Bash-based solution for creating nightly, compressed backups of application logs and uploading them to Amazon S3 for disaster recovery. Local backup archives are retained for 90 days.

## Use Case

Production Linux application servers continuously generate logs used for incident investigation and troubleshooting. Keeping the only backup copy on the application server is not a disaster-recovery strategy because a VM, disk, or filesystem failure could destroy both the application and its backups.

This project demonstrates a simple nightly DR backup pattern: application logs are compressed and copied to both a local backup directory and Amazon S3. Local backup archives are retained for **90 days**.

```text
                 Application Server
                        |
                        v
                 /var/log/myapp
                        |
                        v
                  Bash Script
                        |
                   tar + gzip
                        |
              +---------+---------+
              |                   |
              v                   v
     Local Backup             Amazon S3
 /var/backups/myapp-logs      DR Storage
              |
              v
       Keep 90 days
              |
              v
     Delete older backups
```

The local `/var/backups/myapp-logs` directory keeps backup archives for 90 days. The same backup is uploaded to Amazon S3 so a remote DR copy remains available if the application server or its local storage fails.

## What the Script Does

* Creates a timestamped `tar.gz` archive of application logs.
* Uploads the archive to Amazon S3.
* Removes local staged archives older than 90 days.
* Does not delete objects from S3; S3 is used as the remote DR destination.
* Returns a non-zero status when the backup or upload fails.

## Example Backup Layout

```text
s3://myapp-dr-backups/logs/
├── myapp-logs_2026-08-22_02-00-00.tar.gz
├── myapp-logs_2026-08-23_02-00-00.tar.gz
└── myapp-logs_2026-08-24_02-00-00.tar.gz
```

## Configuration

```bash
LOG_DIR="/var/log/myapp"
BACKUP_DIR="/var/backups/myapp-logs"
S3_BUCKET="s3://myapp-dr-backups/logs"
RETENTION_DAYS=90
```

Use an IAM role or the organization's approved AWS credential mechanism rather than static access keys.

Required S3 permission for the example script:

```text
s3:PutObject
```

Restrict access to the required bucket/prefix.

---

## Requirements

* Linux
* Bash
* AWS CLI
* `tar`, `gzip`, and `find`
* IAM permissions for the configured S3 backup prefix

Run manually with:

```bash
chmod +x backup-rotate-logs.sh
./backup-rotate-logs.sh
```

---

## Scheduling with Cron

The backup should run automatically every night.

The repository includes a cron definition under:

```text
cron/backup-rotate-logs
```

The cron entry is:

```bash
0 2 * * * /opt/scripts/backup-rotate-logs.sh >> /var/log/backup-rotate-logs.log 2>&1
```

This runs the backup every day at **02:00**.

For a system-wide deployment, the file can be installed as:

```cron
sudo cp cron/backup-rotate-logs /etc/cron.d/backup-rotate-logs
sudo chmod 644 /etc/cron.d/backup-rotate-logs
```

The cron file should use an absolute path to the script and redirect output to
a dedicated log file so that failures can be investigated.

The output is written to:

```text
/var/log/backup-rotate-logs.log
```

This provides a simple operational record that can be checked if the scheduled job fails.

---

## Disaster Recovery Considerations

For production use:

* Keep backups outside the application server's failure domain.
* Enable S3 encryption and Block Public Access.
* Restrict IAM access to the backup prefix.
* If remote retention is also required, configure an S3 Lifecycle Policy independently from the backup script.
* Consider Versioning/Object Lock where immutability is required.
* Consider cross-region replication for critical workloads.
* Alert when the scheduled backup fails.
* Perform periodic restore tests.
* Confirm the 90-day retention period with business and compliance requirements.

For active log rotation, Linux `logrotate` is normally the standard tool because it supports rotation, compression, retention, and scheduled execution natively.

This project focuses specifically on the **backup and disaster-recovery** requirement.

---

## Repository Structure

```text
linux-log-backup-rotation/
├── backup-rotate-logs.sh
├── cron/
│   └── backup-rotate-logs
└── README.md
```

---

## License

MIT
