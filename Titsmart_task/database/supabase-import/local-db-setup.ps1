# =============================================================================
# DỰNG DATABASE SUPABASE RIÊNG TRÊN MÁY (LOCAL) CHO TITSMART
# -----------------------------------------------------------------------------
#   1. Khởi động Supabase local (Docker) và áp toàn bộ supabase/migrations
#   2. Nạp dữ liệu từ datasets/*.csv            (02_import_csv.cjs)
#   3. Gán công ty / phòng ban, tạo tài khoản đăng nhập (03_local_after_import.sql)
#
# Cách chạy (PowerShell, Docker Desktop phải đang chạy):
#   cd "C:\Users\DELL\Downloads\tsm admin\Titsmart_task"
#   powershell -ExecutionPolicy Bypass -File database\supabase-import\local-db-setup.ps1
#
# Thêm -Reset để XÓA SẠCH database local rồi dựng lại từ đầu (supabase db reset).
# Thêm -SchemaOnly để chỉ dựng bảng, không nạp dữ liệu CSV.
# Script chỉ đụng tới Supabase local (127.0.0.1), không đụng Supabase cloud.
# =============================================================================
param(
  [switch]$Reset,
  [switch]$SchemaOnly
)

# Không dùng 'Stop': PowerShell 5.1 coi dòng WARN ở stderr của npx/docker là lỗi và dừng
# script. Mỗi bước tự kiểm tra $LASTEXITCODE trong Invoke-Step.
$ErrorActionPreference = 'Continue'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
Set-Location $root
$dbContainer = 'supabase_db_titsmart-task'

function Invoke-Step([string]$title, [scriptblock]$block) {
  Write-Host ""
  Write-Host "=== $title ===" -ForegroundColor Cyan
  & $block
  if ($LASTEXITCODE -ne 0) { throw "Lỗi ở bước: $title (exit code $LASTEXITCODE)" }
}

docker info *> $null
if ($LASTEXITCODE -ne 0) {
  throw 'Docker chưa chạy. Mở Docker Desktop, đợi biểu tượng cá voi báo "Engine running" rồi chạy lại.'
}

Invoke-Step '1/3 Khởi động Supabase local + áp migrations' {
  npx -y supabase start
}
if ($Reset) {
  Invoke-Step '1b Xóa và dựng lại database local (supabase db reset)' {
    npx -y supabase db reset
  }
}

# Lấy URL + khóa service_role của Supabase local
$status = @{}
npx -y supabase status -o env 2>$null | ForEach-Object {
  if ($_ -match '^\s*([A-Z_]+)\s*=\s*"?([^"]*)"?\s*$') { $status[$Matches[1]] = $Matches[2] }
}
$apiUrl = $status['API_URL']
$serviceKey = if ($status['SECRET_KEY']) { $status['SECRET_KEY'] } else { $status['SERVICE_ROLE_KEY'] }
if (-not $apiUrl -or -not $serviceKey) { throw 'Không đọc được API_URL / SECRET_KEY từ "npx supabase status -o env".' }

if (-not $SchemaOnly) {
  Invoke-Step '2/3 Nạp dữ liệu CSV vào database local' {
    node database\supabase-import\02_import_csv.cjs --url $apiUrl --key $serviceKey
  }

  Invoke-Step '3/3 Gán công ty / phòng ban + tạo tài khoản đăng nhập' {
    docker cp database\supabase-import\03_local_after_import.sql "${dbContainer}:/tmp/03_local_after_import.sql"
    if ($LASTEXITCODE -ne 0) { return }
    docker exec $dbContainer psql -U postgres -d postgres -v ON_ERROR_STOP=1 -q -f /tmp/03_local_after_import.sql
  }
}

Write-Host ""
Write-Host "XONG. Database local đang chạy:" -ForegroundColor Green
Write-Host "  API (app kết nối) : $apiUrl"
Write-Host "  Studio (xem bảng)  : $($status['STUDIO_URL'])"
Write-Host "  Chạy app với DB local: cd web-admin; npm run dev:web:local"
Write-Host "  Đăng nhập bằng username + mật khẩu đang lưu ở cột password của bảng engineers."
