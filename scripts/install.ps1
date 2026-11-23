<#
.SYNOPSIS
Instaluje i uruchamia Start TV na telewizorze z Android TV / Google TV przez ADB po Wi-Fi.
Gdy nie podano adresu IP, wyszukuje urządzenie w sieci lokalnej.

.EXAMPLE
.\scripts\install.ps1

.EXAMPLE
.\scripts\install.ps1 -Build

.EXAMPLE
.\scripts\install.ps1 -TvIp 192.168.1.50
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, HelpMessage = 'Adres IP telewizora, np. 192.168.1.50; pomiń, aby wyszukać urządzenie w sieci')]
    [string]$TvIp,

    [ValidateRange(1, 65535)]
    [int]$Port = 5555,

    [string]$ApkPath,

    [switch]$Build
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$applicationId = 'pl.aleks.starttv'
$launcherActivity = '.MainActivity'
$castPort = 8009
$eurekaPort = 8008
$fallbackAdbPort = 5555
$discoveryPorts = @($castPort, $fallbackAdbPort)
$discoveryTimeoutMs = 4000

function Resolve-AdbPath {
    $adbCommand = Get-Command -Name adb -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($adbCommand) {
        return $adbCommand.Source
    }

    $sdkRoots = @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME, (Join-Path $env:LOCALAPPDATA 'Android\Sdk')) |
        Where-Object { $_ }
    foreach ($sdkRoot in $sdkRoots) {
        $candidate = Join-Path $sdkRoot 'platform-tools\adb.exe'
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }

    throw 'Nie znaleziono adb. Dodaj platform-tools do PATH albo ustaw zmienną ANDROID_SDK_ROOT.'
}

function Invoke-Adb {
    param(
        [string]$AdbPath,
        [string[]]$Arguments
    )

    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        return @(& $AdbPath @Arguments 2>&1 | ForEach-Object { [string]$_ })
    } finally {
        $ErrorActionPreference = $previousPreference
    }
}

function Get-DeviceState([string]$AdbPath, [string]$Serial) {
    $match = Invoke-Adb -AdbPath $AdbPath -Arguments @('devices') |
        Select-String -Pattern ('^' + [regex]::Escape($Serial) + '\s+(\S+)$') |
        Select-Object -First 1
    if (-not $match) {
        return $null
    }
    return $match.Matches[0].Groups[1].Value
}

function Get-AdbMdnsEndpoints {
    param([string]$AdbPath)

    $mdnsOutput = Invoke-Adb -AdbPath $AdbPath -Arguments @('mdns', 'services')
    $endpoints = foreach ($line in $mdnsOutput) {
        $fields = $line -split "`t"
        if ($fields.Count -lt 3 -or $fields[1] -ne '_adb-tls-connect._tcp') {
            continue
        }
        $address, $mdnsPort = $fields[2] -split ':'
        [pscustomobject]@{
            Ip   = $address
            Port = [int]$mdnsPort
            Name = $fields[0]
        }
    }
    return @($endpoints)
}

function Get-LanPrefixes {
    $ipAddresses = foreach ($configuration in @(Get-NetIPConfiguration -ErrorAction SilentlyContinue)) {
        if (-not $configuration.IPv4DefaultGateway) {
            continue
        }
        foreach ($address in @($configuration.IPv4Address)) {
            if ($address.IPAddress -and $address.IPAddress -notlike '169.254.*') {
                $address.IPAddress
            }
        }
    }

    $prefixes = @(
        foreach ($ipAddress in $ipAddresses) {
            $octets = $ipAddress.Split('.')
            '{0}.{1}.{2}' -f $octets[0], $octets[1], $octets[2]
        }
    ) | Sort-Object -Unique

    if (-not $prefixes) {
        throw 'Nie znaleziono interfejsu sieciowego z bramą. Podaj adres telewizora przez -TvIp.'
    }
    return @($prefixes)
}

function Find-TvDevices {
    param(
        [string[]]$NetworkPrefixes,
        [object[]]$MdnsEndpoints
    )

    $connections = New-Object System.Collections.Generic.List[object]
    foreach ($prefix in $NetworkPrefixes) {
        foreach ($lastOctet in 1..254) {
            foreach ($discoveryPort in $discoveryPorts) {
                $client = New-Object System.Net.Sockets.TcpClient
                $client.NoDelay = $true
                try {
                    $task = $client.ConnectAsync("$prefix.$lastOctet", $discoveryPort)
                } catch {
                    $client.Dispose()
                    continue
                }
                $connections.Add([pscustomobject]@{
                        Ip     = "$prefix.$lastOctet"
                        Port   = $discoveryPort
                        Client = $client
                        Task   = $task
                    })
            }
        }
    }

    $deadline = [DateTime]::UtcNow.AddMilliseconds($discoveryTimeoutMs)
    while ([DateTime]::UtcNow -lt $deadline) {
        $pendingConnection = $connections | Where-Object { -not $_.Task.IsCompleted } | Select-Object -First 1
        if (-not $pendingConnection) {
            break
        }
        Start-Sleep -Milliseconds 100
    }

    $portsByIp = @{}
    foreach ($connection in $connections) {
        if ($connection.Task.Status -eq 'RanToCompletion' -and $connection.Client.Connected) {
            if (-not $portsByIp.ContainsKey($connection.Ip)) {
                $portsByIp[$connection.Ip] = New-Object System.Collections.Generic.List[int]
            }
            $portsByIp[$connection.Ip].Add($connection.Port)
        }
        $connection.Client.Dispose()
    }

    $adbPortsByIp = @{}
    foreach ($endpoint in $MdnsEndpoints) {
        $adbPortsByIp[$endpoint.Ip] = $endpoint.Port
    }

    $candidateIps = @(@($portsByIp.Keys) + @($adbPortsByIp.Keys)) | Sort-Object -Unique
    $devices = foreach ($ip in $candidateIps) {
        $displayName = $ip
        $eurekaInfo = $null
        try {
            $eurekaInfo = Invoke-RestMethod -Uri ('http://{0}:{1}/setup/eureka_info?options=detail' -f $ip, $eurekaPort) -TimeoutSec 3
        } catch {
            $eurekaInfo = $null
        }
        if ($eurekaInfo -and $eurekaInfo.PSObject.Properties['name'] -and $eurekaInfo.name) {
            $displayName = [string]$eurekaInfo.name
        }

        $isAdb = $adbPortsByIp.ContainsKey($ip) -or
            ($portsByIp.ContainsKey($ip) -and $portsByIp[$ip].Contains($fallbackAdbPort))
        $deviceAdbPort = if ($adbPortsByIp.ContainsKey($ip)) { $adbPortsByIp[$ip] } else { $fallbackAdbPort }

        [pscustomobject]@{
            Ip      = $ip
            Name    = $displayName
            Cast    = $portsByIp.ContainsKey($ip) -and $portsByIp[$ip].Contains($castPort)
            Adb     = $isAdb
            AdbPort = $deviceAdbPort
        }
    }

    return @($devices | Sort-Object -Property @{ Expression = { if ($_.Cast) { 0 } else { 1 } } }, Name)
}

function Select-TvDevice {
    param([object[]]$Devices)

    if ($Devices.Count -eq 0) {
        throw 'Nie znaleziono w sieci urządzeń Cast / Android TV. Sprawdź, czy TV jest w tej samej sieci Wi-Fi, albo podaj adres: -TvIp 192.168.1.50'
    }
    if ($Devices.Count -eq 1) {
        return $Devices[0]
    }

    Write-Host 'Znaleziono kilka urządzeń:'
    for ($index = 0; $index -lt $Devices.Count; $index++) {
        $device = $Devices[$index]
        $serviceNames = @()
        if ($device.Cast) { $serviceNames += 'Cast' }
        if ($device.Adb) { $serviceNames += 'ADB' }
        Write-Host ('  [{0}] {1} ({2}) — {3}' -f ($index + 1), $device.Name, $device.Ip, ($serviceNames -join ', '))
    }

    $answer = $null
    try {
        $answer = Read-Host 'Wybierz numer urządzenia'
    } catch {
        $answer = $null
    }

    $deviceNumber = 0
    if (-not [int]::TryParse($answer, [ref]$deviceNumber) -or $deviceNumber -lt 1 -or $deviceNumber -gt $Devices.Count) {
        throw ('Nie wybrano urządzenia. Wskaż adres przez -TvIp: {0}' -f (($Devices | ForEach-Object { $_.Ip }) -join ', '))
    }
    return $Devices[$deviceNumber - 1]
}

if ($Build) {
    Write-Host 'Budowanie APK (assembleDebug)...'
    & (Join-Path $projectRoot 'gradlew.bat') assembleDebug --console=plain
    if ($LASTEXITCODE -ne 0) {
        throw 'Build nie powiódł się.'
    }
}

$apk = if ($ApkPath) { $ApkPath } else { Join-Path $projectRoot 'app\build\outputs\apk\debug\app-debug.apk' }
$apk = [System.IO.Path]::GetFullPath($apk)
if (-not (Test-Path -LiteralPath $apk)) {
    throw "Brak pliku APK: $apk`nZbuduj go: .\gradlew.bat assembleDebug"
}

$adb = Resolve-AdbPath
$mdnsEndpoints = Get-AdbMdnsEndpoints -AdbPath $adb
$device = $null

if (-not $TvIp) {
    Write-Host 'Szukam urządzeń Cast / Android TV w sieci lokalnej ...'
    $devices = Find-TvDevices -NetworkPrefixes (Get-LanPrefixes) -MdnsEndpoints $mdnsEndpoints
    $device = Select-TvDevice -Devices $devices
    $TvIp = $device.Ip
    Write-Host ('Znaleziono: {0} ({1})' -f $device.Name, $device.Ip)
    if (-not $device.Adb) {
        Write-Host 'Port ADB nie jest otwarty — włącz w opcjach programisty TV „Debugowanie USB” albo „Debugowanie przez sieć”.' -ForegroundColor Yellow
    }
}

$serialPort = $Port
if (-not $PSBoundParameters.ContainsKey('Port')) {
    if ($device -and $device.AdbPort) {
        $serialPort = $device.AdbPort
    } else {
        $endpoint = $mdnsEndpoints | Where-Object { $_.Ip -eq $TvIp } | Select-Object -First 1
        if ($endpoint) {
            $serialPort = $endpoint.Port
        }
    }
}

$serial = '{0}:{1}' -f $TvIp, $serialPort

Write-Host "ADB: $adb"
Write-Host "Łączenie z $serial ..."
Invoke-Adb -AdbPath $adb -Arguments @('connect', $serial) | Out-Host

$state = $null
for ($attempt = 1; $attempt -le 10; $attempt++) {
    $state = Get-DeviceState -AdbPath $adb -Serial $serial
    if ($state -eq 'device') {
        break
    }
    if ($state -eq 'unauthorized') {
        throw 'Telewizor oczekuje zgody: zaakceptuj okno „Zezwalaj na debugowanie USB” na ekranie TV i uruchom skrypt ponownie.'
    }
    Start-Sleep -Seconds 2
}
if ($state -ne 'device') {
    $stateLabel = if ($state) { $state } else { 'brak połączenia' }
    throw ('Nie udało się połączyć z {0} (stan: {1}). Włącz debugowanie na TV: Ustawienia → System → Informacje → 7× „Android TV OS build”, następnie Ustawienia → System → Opcje programisty → Debugowanie USB. Przy „Debugowaniu przez sieć” najpierw sparuj urządzenie: adb pair {2} <kod_z_TV>.' -f $serial, $stateLabel, $TvIp)
}

Write-Host "Instalowanie $([System.IO.Path]::GetFileName($apk)) ..."
$installOutput = Invoke-Adb -AdbPath $adb -Arguments @('-s', $serial, 'install', '-r', $apk)
$installOutput | ForEach-Object { Write-Host $_ }
if (-not ($installOutput -match 'Success')) {
    throw 'Instalacja nie powiodła się.'
}

Write-Host 'Uruchamianie Start TV ...'
$launchOutput = Invoke-Adb -AdbPath $adb -Arguments @('-s', $serial, 'shell', 'am', 'start', '-n', "$applicationId/$launcherActivity")
$launchOutput | ForEach-Object { Write-Host $_ }
if ($launchOutput -match 'Error') {
    throw 'Nie udało się uruchomić aplikacji.'
}

Write-Host "Gotowe — Start TV działa na $serial."
