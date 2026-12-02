param([switch]$DryRun)
$ErrorActionPreference='Stop'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$cfg=Get-Content "$PSScriptRoot\web_config.json" -Raw | ConvertFrom-Json
$base=([string]$cfg.url).TrimEnd('/') -replace '/rest/v1$',''
$hdr=@{apikey=[string]$cfg.service_key;Prefer='resolution=merge-duplicates,return=minimal'}
if(-not ([string]$cfg.service_key).StartsWith('sb_')){$hdr.Authorization='Bearer '+$cfg.service_key}
$conn=New-Object System.Data.Odbc.OdbcConnection("DSN=$($cfg.dsn)")
try{$conn.Open();$cmd=$conn.CreateCommand();$cmd.CommandText=Get-Content "$PSScriptRoot\web_productos.sql" -Raw -Encoding UTF8;$cmd.CommandTimeout=900;$ad=New-Object System.Data.Odbc.OdbcDataAdapter($cmd);$dt=New-Object System.Data.DataTable;[void]$ad.Fill($dt)}finally{$conn.Dispose()}
$seen=@{};$rows=New-Object 'System.Collections.Generic.List[object]';$stamp=[datetime]::UtcNow.ToString('o')
foreach($r in $dt.Rows){$code=([string]$r.codigo).Trim();if(!$code){throw 'Codigo vacio'};if($seen.ContainsKey($code)){throw "Codigo duplicado: $code. Revisar articulos_especificaciones antes de cargar."};$seen[$code]=1;$props=@{};foreach($col in $dt.Columns){$v=$r[$col.ColumnName];if($v -is [DBNull]){$v=$null}elseif($v -is [datetime]){$v=$v.ToString('o')};$props[$col.ColumnName]=$v};$rows.Add(@{codigo=$code;proveedor=[string]$r.proveedor;generico=[string]$r.generico;propiedades=$props;actualizado=$stamp})}
Write-Host "Productos: $($rows.Count); DryRun=$DryRun"
if(!$DryRun){for($i=0;$i -lt $rows.Count;$i+=500){$batch=@($rows.GetRange($i,[Math]::Min(500,$rows.Count-$i)).ToArray());$body=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $batch -Depth 6 -Compress));Invoke-RestMethod -Method Post -Uri "$base/rest/v1/catalogo_productos_web?on_conflict=codigo" -Headers $hdr -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 180 | Out-Null;Write-Host "Cargados: $([Math]::Min($i+500,$rows.Count)) / $($rows.Count)"}}
