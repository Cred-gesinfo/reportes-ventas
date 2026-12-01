param([string]$Fecha='', [switch]$MesesCerrados, [switch]$DryRun, [switch]$HistorialTodasLasTiendas, [switch]$PromoSinIva, [switch]$PrecioMapSinIva)
$ErrorActionPreference='Stop'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
$cfg=Get-Content "$PSScriptRoot\web_config.json" -Raw | ConvertFrom-Json
$base=([string]$cfg.url).TrimEnd('/') -replace '/rest/v1$',''
$hdr=@{apikey=[string]$cfg.service_key;Prefer='resolution=merge-duplicates,return=minimal'}
if(-not ([string]$cfg.service_key).StartsWith('sb_')){$hdr.Authorization='Bearer '+$cfg.service_key}
$ci=[Globalization.CultureInfo]::InvariantCulture
$today=(Get-Date).Date
$dates=@($(if($Fecha){[datetime]::ParseExact($Fecha,'yyyy-MM-dd',$ci)}else{$today}))
if($MesesCerrados){for($i=1;$i -lt $today.Month;$i++){$dates+=([datetime]::new($today.Year,$i,1).AddMonths(1).AddDays(-1))}}
$stores=@('TC42','TC70','TC17','TC33','TC09','TC07','TC43')
if(Test-Path "$PSScriptRoot\tiendas.json"){$stores=@((Get-Content "$PSScriptRoot\tiendas.json" -Raw | ConvertFrom-Json).PSObject.Properties.Name)}
$stores=@($stores | Where-Object {$_ -ne 'TC29'})
$reglasPorDefecto = @(
    'COLCHON ESTANDAR|COLCHONES',
    'COLCHON CON COLCHONETA|COLCHONES',
    'PAQUETE COLCHON|COLCHONES',
    'MINI SPLIT ESTANDAR 110V (SF)|MINI SPLIT',
    'MINI SPLIT ESTANDAR 220V (SF)|MINI SPLIT',
    'MINI SPLIT ESTANDAR 110V (HP) FRIO/CALOR|MINI SPLIT',
    'MINI SPLIT ESTANDAR 220V (HP) FRIO/CALOR|MINI SPLIT',
    'MINI SPLIT INVERTER 220V (SF)|MINI SPLIT',
    'MINI SPLIT INVERTER 110V (SF)|MINI SPLIT',
    'MINI SPLIT INVERTER 110V (HP) FRIO/CALOR|MINI SPLIT',
    'MINI SPLIT INVERTER 220V (HP) FRIO/CALOR|MINI SPLIT'
)
$reglas=@($reglasPorDefecto | ForEach-Object {$p=$_.Split('|');[pscustomobject]@{buscar=$p[0];reemplazar=$p[1]}})
if(Test-Path "$PSScriptRoot\categorias_agrupar.json"){$reglas=@(Get-Content "$PSScriptRoot\categorias_agrupar.json" -Raw | ConvertFrom-Json)}
function Rows($file,$d=$null,$h=$null){
 $sql=Get-Content "$PSScriptRoot\$file" -Raw -Encoding UTF8
 if($null -ne $d){$sql=$sql.Replace('{{DESDE}}',$d.ToString('yyyy-MM-dd')).Replace('{{HASTA1}}',$h.AddDays(1).ToString('yyyy-MM-dd'))}
 $conn=New-Object System.Data.Odbc.OdbcConnection("DSN=$($cfg.dsn)")
 try{$conn.Open();$cmd=$conn.CreateCommand();$cmd.CommandText=$sql;$cmd.CommandTimeout=900;$ad=New-Object System.Data.Odbc.OdbcDataAdapter($cmd);$dt=New-Object System.Data.DataTable;[void]$ad.Fill($dt);return @($dt.Rows)}finally{$conn.Dispose()}
}
function Num($v){if($null -eq $v -or $v -is [DBNull] -or "$v" -eq ''){return [decimal]0};return [decimal]::Parse([string]$v,$ci)}
$names=@{};foreach($r in (Rows 'semanal_proveedores.sql')){$names[([string]$r.codigo_proveedor).Trim()]=([string]$r.razon_social).Trim()}
$invent=@(Rows 'semanal_inventario.sql');$prom=@(Rows 'semanal_inv_promedio.sql')
function Metric($r){$cat=([string]$r.categoria).Trim();foreach($rg in $reglas){if($rg.buscar){$cat=$cat.Replace([string]$rg.buscar,[string]$rg.reemplazar)}};if(!$cat){$cat='SIN CATEGORIA'};$prov=([string]$r.proveedor).Trim();$key=$cat+[char]31+$prov;if(!$map.ContainsKey($key)){$map[$key]=@{categoria=$cat;proveedor=$prov;nombre=$names[$prov];p=0;q=0;r=0;lp=0;lq=0;lr=0;inv=0;iv=0;qw=0;q12=0;ip=0}};return $map[$key]}
function Ventas($d,$h,$mode){foreach($r in (Rows 'semanal_ventas.sql' $d $h)){if($stores -notcontains ([string]$r.tienda).Trim() -and !($HistorialTodasLasTiendas -and $mode -in @('qw','q12'))){continue};$m=Metric $r;switch($mode){'a'{$m.p+=Num $r.pesos;$m.q+=Num $r.piezas;$m.r+=Num $r.retail};'l'{$m.lp+=Num $r.pesos;$m.lq+=Num $r.piezas;$m.lr+=Num $r.retail};default{$m[$mode]+=Num $r.piezas}}}}
foreach($date in ($dates | Sort-Object -Unique)){
 if($date -gt $today){throw 'Fecha futura'}
 $map=@{};$start=[datetime]::new($date.Year,$date.Month,1);$ly=$date.AddYears(-1);if($date.AddDays(1).Day -eq 1){$ly=[datetime]::new($ly.Year,$ly.Month,1).AddMonths(1).AddDays(-1)}
 Ventas $start $date 'a';Ventas $start.AddYears(-1) $ly 'l'
 $window=$date.AddDays(1).AddYears(-1);Ventas $window $window.AddMonths(2).AddDays(-1) 'qw';Ventas $date.AddYears(-1).AddDays(1) $date 'q12'
 foreach($r in $invent){$m=Metric $r;$m.inv+=Num $r.piezas;$vp=Num $r.valor_promo;$vm=Num $r.valor_map;if(!$PromoSinIva){$vp/=1.16};if(!$PrecioMapSinIva){$vm/=1.16};$m.iv+=$vp+$vm}
 foreach($r in $prom){$m=Metric $r;$m.ip+=Num $r.inv_prom}
 $payload=@{fecha=$date.ToString('yyyy-MM-dd');actualizado=[datetime]::UtcNow.ToString('o');datos=@($map.Values)}
 if(!$DryRun){$body=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $payload -Depth 5 -Compress));Invoke-RestMethod -Method Post -Uri "$base/rest/v1/pareto_cortes?on_conflict=fecha" -Headers $hdr -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 180 | Out-Null}
 Write-Host "$($payload.fecha): $($map.Count) filas; DryRun=$DryRun"
}
