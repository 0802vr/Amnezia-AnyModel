param([string]$Server = "147.45.61.212")

$results = @()
$timestamp = Get-Date -Format "yyyy-MM-dd HH:mm"

# --- Тест 1: Upload (4 потока) ---
Write-Host "TCP Upload (4 потока)..." -NoNewline
$up = iperf3 -c $Server -t 15 -P 4 -J | ConvertFrom-Json
$upSpeed = [math]::Round($up.end.sum_sent.bits_per_second / 1e6, 2)
$results += [PSCustomObject]@{ Test="TCP Upload (4 потока)"; Value="$upSpeed Mbit/s"; Time=$timestamp }
Write-Host " $upSpeed Mbit/s"

# --- Тест 2: Download (4 потока) ---
Write-Host "TCP Download (4 потока)..." -NoNewline
$down = iperf3 -c $Server -t 15 -P 4 -R -J | ConvertFrom-Json
$downSpeed = [math]::Round($down.end.sum_received.bits_per_second / 1e6, 2)
$results += [PSCustomObject]@{ Test="TCP Download (4 потока)"; Value="$downSpeed Mbit/s"; Time=$timestamp }
Write-Host " $downSpeed Mbit/s"

# --- Тест 3: UDP потери ---
Write-Host "UDP 100M (потери)..." -NoNewline
$udp = iperf3 -c $Server -u -b 100M -t 10 -J | ConvertFrom-Json
$loss = $udp.end.sum.lost_percent
if ($null -eq $loss) { $lossStr = "N/A" } else { $lossStr = "$([math]::Round($loss, 3)) %" }
$results += [PSCustomObject]@{ Test="UDP 100M (потери)"; Value=$lossStr; Time=$timestamp }
Write-Host " $lossStr"

# --- Тест 4: Ping под нагрузкой ---
Write-Host "Ping под нагрузкой..." -NoNewline
$job = Start-Job -ScriptBlock { param($s) iperf3 -c $s -t 10 -P 4 } -ArgumentList $Server
Start-Sleep -Seconds 2
$ping = Test-Connection -ComputerName $Server -Count 6 -Delay 1 -ErrorAction SilentlyContinue
Stop-Job $job; Remove-Job $job
if ($ping) {
    $avgPing = [math]::Round(($ping | Measure-Object -Property ResponseTime -Average).Average, 2)
    $results += [PSCustomObject]@{ Test="Ping под нагрузкой"; Value="$avgPing ms"; Time=$timestamp }
    Write-Host " $avgPing ms"
} else {
    $results += [PSCustomObject]@{ Test="Ping под нагрузкой"; Value="не измерен"; Time=$timestamp }
    Write-Host " не измерен"
}

# --- Сохранить в CSV ---
$results | Export-Csv -Path ".\vpn-test-results.csv" -NoTypeInformation -Encoding UTF8
Write-Host "`nРезультаты сохранены в vpn-test-results.csv" -ForegroundColor Green
