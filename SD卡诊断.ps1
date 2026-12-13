# =============================================================
# SD卡只读诊断脚本  ——  安全说明
# 本脚本只读取信息，不会删除文件、不会格式化、不会写入SD卡。
# 如需停止，随时关闭窗口即可。
# 使用方法：
#   1. 右键"开始菜单" → "终端(管理员)" 或 "Windows PowerShell(管理员)"
#   2. 执行：  Set-ExecutionPolicy -Scope Process Bypass -Force
#   3. 把本文件拖进窗口（或粘贴完整路径）回车运行
#   4. 把全部输出复制发给我
# =============================================================

Write-Host "`n========== 1. 系统时间 ==========" -ForegroundColor Cyan
Get-Date

Write-Host "`n========== 2. 所有磁盘（对应'磁盘管理'）==========" -ForegroundColor Cyan
Get-Disk | Select-Object Number, FriendlyName, SerialNumber, @{N='SizeGB';E={[math]::Round($_.Size/1GB,2)}}, PartitionStyle, OperationalStatus, HealthStatus, IsReadOnly, IsBoot, IsSystem | Format-Table -AutoSize

Write-Host "`n========== 3. 所有分区 ==========" -ForegroundColor Cyan
Get-Partition | Select-Object DiskNumber, PartitionNumber, DriveLetter, @{N='SizeGB';E={[math]::Round($_.Size/1GB,2)}}, Type, IsActive, IsHidden, IsReadOnly | Format-Table -AutoSize

Write-Host "`n========== 4. 所有卷（含文件系统）==========" -ForegroundColor Cyan
Get-Volume | Select-Object DriveLetter, FileSystemLabel, FileSystem, @{N='SizeGB';E={[math]::Round($_.Size/1GB,2)}}, @{N='FreeGB';E={[math]::Round($_.SizeRemaining/1GB,2)}}, DriveType, HealthStatus, OperationalStatus | Format-Table -AutoSize

Write-Host "`n========== 5. 重点看 E: 盘 ==========" -ForegroundColor Yellow
$vol = Get-Volume -DriveLetter E -ErrorAction SilentlyContinue
if ($vol) { $vol | Format-List * } else { Write-Host "未检测到 E: 盘" -ForegroundColor Red }

Write-Host "`n========== 6. E: 盘所在磁盘的详细信息 ==========" -ForegroundColor Yellow
$part = Get-Partition -DriveLetter E -ErrorAction SilentlyContinue
if ($part) {
    $diskNum = $part.DiskNumber
    Write-Host "E: 位于磁盘 $diskNum" -ForegroundColor Green
    Get-Disk -Number $diskNum | Format-List *
    Write-Host "--- 该磁盘上的全部分区 ---"
    Get-Partition -DiskNumber $diskNum | Format-List *
} else {
    Write-Host "未找到 E: 对应的分区" -ForegroundColor Red
}

Write-Host "`n========== 7. 尝试只读列目录（可能失败，属正常现象）==========" -ForegroundColor Yellow
try {
    Get-ChildItem E:\ -Force -ErrorAction Stop | Select-Object -First 20 Mode, Length, Name | Format-Table -AutoSize
} catch {
    Write-Host "读取 E:\ 失败：" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
}

Write-Host "`n========== 8. fsutil 查 E: 文件系统信息（只读）==========" -ForegroundColor Yellow
cmd /c "fsutil fsinfo volumeinfo E:" 2>&1
cmd /c "fsutil fsinfo ntfsinfo E:" 2>&1

Write-Host "`n========== 9. 事件日志：磁盘/Ntfs/Fat 相关错误（最近 50 条）==========" -ForegroundColor Yellow
Get-WinEvent -FilterHashtable @{LogName='System'; Level=2,3; StartTime=(Get-Date).AddDays(-3)} -ErrorAction SilentlyContinue |
    Where-Object { $_.ProviderName -match 'disk|Ntfs|Fat|volmgr|storahci|partmgr' } |
    Select-Object -First 50 TimeCreated, ProviderName, Id, LevelDisplayName, Message |
    Format-List

Write-Host "`n========== 10. 只读 chkdsk E:（不修复，仅检测，可能较慢）==========" -ForegroundColor Yellow
Write-Host "如果提示'是否要强制卸下该卷'，选 N（不卸），只读检测即可。" -ForegroundColor Gray
cmd /c "echo n | chkdsk E:" 2>&1

Write-Host "`n========== 11. 物理磁盘只读 SMART/健康（如能读到）==========" -ForegroundColor Yellow
try {
    Get-PhysicalDisk | Select-Object FriendlyName, MediaType, BusType, @{N='SizeGB';E={[math]::Round($_.Size/1GB,2)}}, HealthStatus, OperationalStatus | Format-Table -AutoSize
} catch { Write-Host $_.Exception.Message }

Write-Host "`n========== 诊断完成，请把以上全部输出发给我 ==========" -ForegroundColor Green
Read-Host "按回车关闭"
