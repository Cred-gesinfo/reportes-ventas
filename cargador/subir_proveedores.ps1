param([switch]$DryRun)
$ErrorActionPreference='Stop'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$cfg=Get-Content "$PSScriptRoot\web_config.json" -Raw | ConvertFrom-Json
$base=([string]$cfg.url).TrimEnd('/') -replace '/rest/v1$',''
$hdr=@{apikey=[string]$cfg.service_key;Prefer='return=minimal'}
if(-not ([string]$cfg.service_key).StartsWith('sb_')){$hdr.Authorization='Bearer '+$cfg.service_key}
$id=[guid]::NewGuid().ToString();$today=(Get-Date).Date;$start=[datetime]::new($today.Year-2,1,1)
function Send($uri,$obj){$body=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $obj -Depth 8 -Compress));Invoke-RestMethod -Method Post -Uri "$base/rest/v1/$uri" -Headers $hdr -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 180 | Out-Null}
function Load($clase,$file,$d,$h){
$sql=(Get-Content "$PSScriptRoot\$file" -Raw -Encoding UTF8).Replace('{{DESDE}}',$d.ToString('yyyy-MM-dd')).Replace('{{HASTA1}}',$h.ToString('yyyy-MM-dd'))
$conn=New-Object System.Data.Odbc.OdbcConnection("DSN=$($cfg.dsn)")
try{$conn.Open();$cmd=$conn.CreateCommand();$cmd.CommandText=$sql;$cmd.CommandTimeout=900;$ad=New-Object System.Data.Odbc.OdbcDataAdapter($cmd);$dt=New-Object System.Data.DataTable;[void]$ad.Fill($dt)}finally{$conn.Dispose()}
$batch=New-Object 'System.Collections.Generic.List[object]'
foreach($r in $dt.Rows){$f=@{};foreach($col in $dt.Columns){$v=$r[$col.ColumnName];if($v -is [DBNull]){$v=$null};$f[$col.ColumnName]=$v};$batch.Add(@{corte=$id;clase=$clase;fila=$f});if($batch.Count -ge 500){if(!$DryRun){Send 'v11_datos' ($batch.ToArray())};$batch.Clear()}}
if($batch.Count -gt 0 -and !$DryRun){Send 'v11_datos' ($batch.ToArray())}
Write-Host "$clase $($d.ToString('yyyy-MM-dd')) : $($dt.Rows.Count) filas"
}
Load 'proveedor' 'web_proveedores.sql' $start $today
Load 'generico' 'v11_genericos.sql' $start $today
Load 'producto' 'v11_productos.sql' $start $today
for($d=$start;$d -le $today;$d=$d.AddMonths(1)){$h=$d.AddMonths(1);if($h -gt $today.AddDays(1)){$h=$today.AddDays(1)};Load 'compra' 'web_proveedores_compras.sql' $d $h;Load 'venta' 'web_proveedores_ventas.sql' $d $h}
Load 'inventario' 'web_proveedores_inventario.sql' $start $today
if(!$DryRun){Send 'rpc/v11_activar' @{p_corte=$id}}
Write-Host "Terminado. DryRun=$DryRun; corte=$id"
