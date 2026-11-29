# Week 14 measurement script. Run while the backend (port 8080) is running.
# Usage: powershell -ExecutionPolicy Bypass -File .\measure.ps1 -Rows 1000
#   -Rows : number of decoy_customers rows in this condition (10, 1000, 10000). Used only as a label.
param([Parameter(Mandatory = $true)][int]$Rows)

# Stop on any error (e.g. if switching to HONEY fails, do not measure in the wrong mode)
$ErrorActionPreference = "Stop"

# Use 127.0.0.1, not localhost: on Windows, localhost adds ~10ms of connection delay (IPv6 tried first).
$B = "http://127.0.0.1:8080"
$N = 35        # requests per session
$Warmup = 5    # first N requests to discard
$tmp = Join-Path $env:TEMP "week14"
New-Item -ItemType Directory -Force $tmp | Out-Null

# Login bodies are passed as files (quotes break on the command line).
# Inside a single-quoted PowerShell string, '' means one ' character.
$logins = [ordered]@{
  normal = '{"id":"admin","password":"admin1234"}'
  decoy  = '{"id":"'' OR ''1''=''1'' --","password":"x"}'
}

# 1) Set mode to HONEY (a server restart resets it to VULNERABLE)
Invoke-RestMethod -Method Put -Uri "$B/api/mode" -ContentType "application/json" -Body '{"mode":"HONEY"}' | Out-Null

$result = @()
foreach ($session in $logins.Keys) {
  $json = Join-Path $tmp "$session.json"
  $jar  = Join-Path $tmp "$session.jar"
  [IO.File]::WriteAllText($json, $logins[$session])
  if (Test-Path $jar) { Remove-Item $jar }

  # 2) Log in once and save the session cookie
  $code = curl.exe -s -o NUL -w "%{http_code}" -c $jar -H "Content-Type: application/json" --data-binary "@$json" "$B/api/login"
  if ($code -ne "200") { throw "$session login failed (HTTP $code)" }

  # 3) Request the customer list N times with the same cookie
  for ($i = 1; $i -le $N; $i++) {
    $out = curl.exe -s -o NUL -b $jar -w "%{http_code},%{time_total},%{size_download}" "$B/api/admin/customers"
    $c, $t, $size = $out -split ","
    if ($c -ne "200") { throw "$session request $i failed (HTTP $c)" }
    $result += [pscustomobject]@{
      decoy_rows = $Rows
      session    = $session
      seq        = $i
      warmup     = ($i -le $Warmup)
      time_ms    = [math]::Round([double]::Parse($t, [Globalization.CultureInfo]::InvariantCulture) * 1000, 3)
      bytes      = [int]$size
    }
  }
}

# Save next to this script. Never overwrite an earlier run: result-1000.csv, result-1000-run2.csv, ...
$csv = Join-Path $PSScriptRoot "result-$Rows.csv"
$k = 1
while (Test-Path $csv) { $k++; $csv = Join-Path $PSScriptRoot "result-$Rows-run$k.csv" }
$result | Export-Csv -Path $csv -NoTypeInformation -Encoding UTF8
Write-Host "saved: $csv"

# 4) Summary (warm-up excluded)
foreach ($session in $logins.Keys) {
  $v = @($result | Where-Object { $_.session -eq $session -and -not $_.warmup } | ForEach-Object { $_.time_ms } | Sort-Object)
  $n = $v.Count
  if ($n % 2) { $median = $v[[int](($n - 1) / 2)] } else { $median = ($v[$n / 2 - 1] + $v[$n / 2]) / 2 }
  $bytes = ($result | Where-Object { $_.session -eq $session } | Select-Object -First 1).bytes
  "{0,-6} n={1} median={2:N3}ms min={3:N3}ms max={4:N3}ms body={5}bytes" -f $session, $n, $median, $v[0], $v[-1], $bytes
}
