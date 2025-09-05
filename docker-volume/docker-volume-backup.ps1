<# 
.SYNOPSIS
  Export/Import Docker volumes บน Windows

.PARAMETER Mode
  'export' หรือ 'import'

.PARAMETER Volume
  ชื่อ Docker volume (จำเป็น)

.PARAMETER File
  โฟลเดอร์ปลายทาง (ตอน export) หรือไฟล์ .tar(.gz) (ตอน import)

.PARAMETER Compress
  เพิ่ม -Compress เพื่อบีบอัดเป็น .tar.gz ตอน export (ค่าเริ่มต้น: เปิด)

.PARAMETER Chown
  ระบุ uid:gid เพื่อ chown หลัง import (เช่น '999:999' สำหรับ postgres)

.EXAMPLES
  # Export volume เป็นไฟล์ .tar.gz ไปที่โฟลเดอร์ D:\backups
  .\docker-volume-backup.ps1 -Mode export -Volume my_pgdata -File D:\backups

  # Import จากไฟล์ .tar.gz เข้า volume ใหม่ชื่อ my_pgdata
  .\docker-volume-backup.ps1 -Mode import -Volume my_pgdata -File D:\backups\my_pgdata-2025-09-06_02-30.tar.gz

  # Import แล้วแก้สิทธิ์ให้ uid:gid = 999:999
  .\docker-volume-backup.ps1 -Mode import -Volume my_pgdata -File D:\backups\my_pgdata.tar.gz -Chown 999:999
#>

param(
  [Parameter(Mandatory=$true)]
  [ValidateSet('export','import')]
  [string]$Mode,

  [Parameter(Mandatory=$true)]
  [string]$Volume,

  [Parameter(Mandatory=$true)]
  [string]$File,

  [switch]$NoCompress,   # ใช้ -NoCompress ถ้าไม่อยากได้ .tar.gz
  [string]$Chown         # รูปแบบ 'uid:gid' ใช้เฉพาะตอน import
)

function Test-Docker {
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw "ไม่พบคำสั่ง 'docker' กรุณาติดตั้ง Docker Desktop/CLI ก่อน"
  }
}

function Export-Volume {
  param([string]$Vol, [string]$TargetPath, [bool]$Compress)

  # ตรวจโวลุ่มมีจริงไหม
  $exists = docker volume ls --format '{{.Name}}' | Where-Object { $_ -eq $Vol }
  if (-not $exists) { throw "ไม่พบ volume '$Vol'" }

  # เตรียมโฟลเดอร์และชื่อไฟล์
  $resolved = Resolve-Path -LiteralPath $TargetPath -ErrorAction SilentlyContinue
  if (-not $resolved) {
    New-Item -ItemType Directory -Path $TargetPath -Force | Out-Null
    $resolved = Resolve-Path -LiteralPath $TargetPath
  }
  $stamp = (Get-Date).ToString('yyyy-MM-dd_HH-mm')
  $baseName = "$Vol-$stamp"
  $outFile = Join-Path $resolved.Path ($baseName + ($(if ($Compress) {'.tar.gz'} else {'.tar'})))

  Write-Host "Exporting volume '$Vol' => $outFile"

  if ($Compress) {
    docker run --rm -v "$Vol:/volume" -v "${PWD}:/backup" busybox `
      sh -c "tar czf /backup/backup.tar.gz -C /volume ."
    Move-Item -Force ".\backup.tar.gz" $outFile
  } else {
    docker run --rm -v "$Vol:/volume" -v "${PWD}:/backup" busybox `
      sh -c "tar cf /backup/backup.tar -C /volume ."
    Move-Item -Force ".\backup.tar" $outFile
  }

  Write-Host "เสร็จแล้ว: $outFile"
}

function Import-Volume {
  param([string]$Vol, [string]$ArchivePath, [string]$ChownOpt)

  $resolved = Resolve-Path -LiteralPath $ArchivePath -ErrorAction Stop
  # สร้าง volume ถ้ายังไม่มี
  $exists = docker volume ls --format '{{.Name}}' | Where-Object { $_ -eq $Vol }
  if (-not $exists) {
    Write-Host "Creating volume '$Vol' ..."
    docker volume create $Vol | Out-Null
  }

  $fileName = Split-Path -Leaf $resolved.Path
  $ext = [System.IO.Path]::GetExtension($fileName).ToLowerInvariant()

  Write-Host "Importing $fileName => volume '$Vol'"

  if ($fileName -like '*.tar.gz') {
    docker run --rm -v "$Vol:/volume" -v "${PWD}:/backup" busybox `
      sh -c "tar xzf /backup/$fileName -C /volume"
  } elseif ($ext -eq '.tar') {
    docker run --rm -v "$Vol:/volume" -v "${PWD}:/backup" busybox `
      sh -c "tar xf /backup/$fileName -C /volume"
  } else {
    throw "ไฟล์ต้องเป็น .tar หรือ .tar.gz"
  }

  if ($ChownOpt) {
    Write-Host "Applying chown -R $ChownOpt /volume"
    docker run --rm -v "$Vol:/volume" busybox sh -c "chown -R $ChownOpt /volume"
  }

  Write-Host "เสร็จแล้ว (import) → volume '$Vol'"
}

try {
  Test-Docker

  # เปลี่ยนไปไดเรกทอรีของไฟล์ (เพื่อให้ -v ${PWD} ใช้งานง่าย)
  $orig = Get-Location
  $workDir = if (Test-Path -LiteralPath $File) { Split-Path -Parent (Resolve-Path -LiteralPath $File).Path } else { Split-Path -Parent $File }
  if ($workDir) { Set-Location $workDir }

  switch ($Mode) {
    'export' {
      Export-Volume -Vol $Volume -TargetPath $File -Compress:(!$NoCompress)
    }
    'import' {
      Import-Volume -Vol $Volume -ArchivePath $File -ChownOpt $Chown
    }
  }
}
catch {
  Write-Error $_.Exception.Message
  exit 1
}
finally {
  if ($orig) { Set-Location $orig }
}
