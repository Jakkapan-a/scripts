# Docker Volume Backup Scripts

Scripts สำหรับการ Export และ Import Docker volumes บน Windows และ Linux

## ไฟล์ในโปรเจกต์

- `docker-volume-backup.ps1` - PowerShell script สำหรับ Windows
- `docker-volume-backup.sh` - Bash script สำหรับ Linux/WSL
- `docker-compose.yaml` - Docker Compose configuration สำหรับ Docker Registry

## ความต้องการระบบ

- Docker Desktop หรือ Docker CLI
- PowerShell (สำหรับ Windows) หรือ Bash (สำหรับ Linux/WSL)

## การใช้งาน PowerShell Script (Windows)

### Syntax
```powershell
.\docker-volume-backup.ps1 -Mode <export|import> -Volume <volume-name> -File <path> [options]
```

### Parameters

| Parameter | ความหมาย | จำเป็น | ค่าเริ่มต้น |
|-----------|----------|--------|-------------|
| `-Mode` | โหมดการทำงาน: `export` หรือ `import` | ✅ | - |
| `-Volume` | ชื่อ Docker volume | ✅ | - |
| `-File` | โฟลเดอร์ปลายทาง (export) หรือไฟล์ .tar/.tar.gz (import) | ✅ | - |
| `-NoCompress` | ไม่บีบอัดไฟล์ (สร้างเป็น .tar แทน .tar.gz) | ❌ | false |
| `-Chown` | กำหนด uid:gid หลัง import (เช่น '999:999') | ❌ | - |

### ตัวอย่างการใช้งาน

#### Export Volume
```powershell
# Export volume เป็นไฟล์ .tar.gz (บีบอัด)
.\docker-volume-backup.ps1 -Mode export -Volume my_pgdata -File D:\backups

# Export volume เป็นไฟล์ .tar (ไม่บีบอัด)
.\docker-volume-backup.ps1 -Mode export -Volume my_pgdata -File D:\backups -NoCompress
```

#### Import Volume
```powershell
# Import จากไฟล์ .tar.gz
.\docker-volume-backup.ps1 -Mode import -Volume my_pgdata -File D:\backups\my_pgdata-2025-09-06_02-30.tar.gz

# Import และแก้สิทธิ์ไฟล์สำหรับ PostgreSQL
.\docker-volume-backup.ps1 -Mode import -Volume my_pgdata -File D:\backups\my_pgdata.tar.gz -Chown 999:999
```

## การใช้งาน Bash Script (Linux/WSL)

### Syntax
```bash
./docker-volume-backup.sh <export|import> <volume-name> <path> [options]
```

### ตัวอย่างการใช้งาน

#### Export Volume
```bash
# Export volume เป็นไฟล์ .tar.gz (บีบอัด)
./docker-volume-backup.sh export my_pgdata /backups

# Export volume เป็นไฟล์ .tar (ไม่บีบอัด)
./docker-volume-backup.sh export my_pgdata /backups --no-compress
```

#### Import Volume
```bash
# Import จากไฟล์ .tar.gz
./docker-volume-backup.sh import my_pgdata /backups/my_pgdata-2025-09-06_02-30.tar.gz

# Import และแก้สิทธิ์ไฟล์
./docker-volume-backup.sh import my_pgdata /backups/my_pgdata.tar.gz --chown 999:999
```

## รูปแบบไฟล์ที่สนับสนุน

- `.tar` - ไฟล์ tar ธรรมดา (ไม่บีบอัด)
- `.tar.gz` - ไฟล์ tar ที่บีบอัดด้วย gzip

## การตั้งชื่อไฟล์ Export

ไฟล์ที่ export จะมีรูปแบบ: `{volume-name}-{timestamp}.tar[.gz]`

ตัวอย่าง: `my_pgdata-2025-09-06_02-30.tar.gz`

## กรณีการใช้งานทั่วไป

### 1. Backup Database Volume (PostgreSQL)
```powershell
# Export PostgreSQL data
.\docker-volume-backup.ps1 -Mode export -Volume postgres_data -File D:\backups

# Import PostgreSQL data (ต้องกำหนด chown สำหรับ postgres user)
.\docker-volume-backup.ps1 -Mode import -Volume postgres_data -File D:\backups\postgres_data-2025-09-06_02-30.tar.gz -Chown 999:999
```

### 2. Backup Web Application Volume
```powershell
# Export web app files
.\docker-volume-backup.ps1 -Mode export -Volume webapp_files -File D:\backups

# Import web app files
.\docker-volume-backup.ps1 -Mode import -Volume webapp_files -File D:\backups\webapp_files-2025-09-06_02-30.tar.gz
```

### 3. Registry Data Backup
```powershell
# Export Docker Registry data
.\docker-volume-backup.ps1 -Mode export -Volume registry_data -File D:\backups

# Import Docker Registry data
.\docker-volume-backup.ps1 -Mode import -Volume registry_data -File D:\backups\registry_data-2025-09-06_02-30.tar.gz
```

## Tips และข้อควรระวัง

### ✅ Best Practices
- หยุด container ก่อน export/import เพื่อความปลอดภัยของข้อมูล
- ใช้ไฟล์ .tar.gz เพื่อประหยัดพื้นที่จัดเก็บ
- กำหนด `-Chown` ที่ถูกต้องสำหรับ database containers
- สำรองข้อมูลเป็นประจำ

### ⚠️ ข้อควรระวัง
- Volume ต้องมีอยู่ในระบบก่อน import
- ไฟล์ backup ต้องเป็น .tar หรือ .tar.gz เท่านั้น
- การ import จะเขียนทับข้อมูลเดิมใน volume
- ตรวจสอบพื้นที่ว่างเพียงพอก่อน import

### 🔧 Troubleshooting

#### ปัญหา: "ไม่พบคำสั่ง 'docker'"
**แก้ไข:** ติดตั้ง Docker Desktop หรือ Docker CLI

#### ปัญหา: "ไม่พบ volume"
**แก้ไข:** ตรวจสอบชื่อ volume ด้วย `docker volume ls`

#### ปัญหา: Permission denied หลัง import
**แก้ไข:** ใช้ parameter `-Chown` พร้อม uid:gid ที่ถูกต้อง

#### ปัญหา: ไฟล์ใหญ่เกินไป
**แก้ไข:** ใช้ -NoCompress ถ้าต้องการความเร็วในการ export

## ตัวอย่าง Docker Compose Usage

หากคุณใช้ Docker Compose สามารถสำรองข้อมูลได้ดังนี้:

```powershell
# หยุด services
docker compose down

# สำรอง volumes
.\docker-volume-backup.ps1 -Mode export -Volume registry_registry-data -File D:\backups

# เริ่ม services ใหม่
docker compose up -d
```

## License

สามารถใช้งานได้ฟรี สำหรับการใช้งานส่วนตัวและเชิงพาณิชย์
