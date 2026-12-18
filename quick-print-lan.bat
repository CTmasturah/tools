@echo off
setlocal EnableExtensions
set "QP_SELF=%~f0"
set "QP_DROP=%~1"

:: Auto-elevate ke Administrator agar bisa pasang port & printer tanpa klik kanan
net session >nul 2>&1
if %errorlevel% NEQ 0 (
    powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$s=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($env:QP_SELF)); $d=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes([string]$env:QP_DROP)); $cmd = '$env:QP_SELF=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('''+$s+''')); $env:QP_DROP=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('''+$d+''')); $r=[IO.File]::ReadAllText($env:QP_SELF,[Text.Encoding]::UTF8); $m=''###___PS_''+''START___###''; $i=$r.IndexOf($m); if($i -ge 0){ & ([ScriptBlock]::Create($r.Substring($i+$m.Length))) }'; $enc=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)); try { Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-STA','-WindowStyle','Hidden','-EncodedCommand',$enc) -Verb RunAs } catch {}"
    exit /b 0
)

:: Jalankan GUI WPF (jendela CMD langsung tertutup)
start "" /b powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -Command "$r=[IO.File]::ReadAllText($env:QP_SELF,[Text.Encoding]::UTF8); $m='###___PS_'+'START___###'; $i=$r.IndexOf($m); if($i -ge 0){ & ([ScriptBlock]::Create($r.Substring($i+$m.Length))) }"
exit /b 0

###___PS_START___###
$ErrorActionPreference = 'SilentlyContinue'

# ============================================================================
# QUICK PRINT LAN v2.0 - MODERN WPF DESKTOP UI + CYBER SPLASH SCREEN
# ============================================================================
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

# Typed row class agar WPF DataGrid & DataTemplate binding 100% native dan instan di PS 5.1
if (-not ('QuickPrintRow' -as [type])) {
    Add-Type -TypeDefinition @"
public class QuickPrintRow {
    public string DisplayName { get; set; }
    public string RouteLabel  { get; set; }
    public string HostDisp    { get; set; }
    public string DriverText  { get; set; }
    public string StatusText  { get; set; }
    public string BadgeBg     { get; set; }
    public string BadgeBorder { get; set; }
    public string BadgeFg     { get; set; }
    public object RawItem     { get; set; }
}
"@
}

$VIRTUAL_DRV_RE = '^(Microsoft Print To PDF|Microsoft XPS Document Writer.*|Microsoft Shared Fax Driver|Send to Microsoft OneNote.*|Microsoft Virtual Print.*|Microsoft 3D.*|Microsoft enhanced Point and Print.*|Print to Evernote.*|PDF24.*|Foxit .*PDF Printer.*|Fax|OneNote.*)$'
$IPP_AUTO_LABEL = '(Otomatis via IPP - Tanpa Install Driver)'

function New-SolidBrush([string]$hex) {
    return (New-Object System.Windows.Media.BrushConverter).ConvertFromString($hex)
}

# ----------------------------------------------------------------------------
# HELPER JARINGAN, DRIVER LOKAL, & INSTALASI PRINTER
# ----------------------------------------------------------------------------
function Get-ActiveNetworkInfo {
    $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
        $_.Status -eq 'Up' -and $_.Virtual -eq $false -and
        $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|NordLynx|Mullvad|Surfshark|Cloudflare|WARP|WireGuard|TAP|TUN|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale|Hamachi|Radmin|Virtual|Hyper-V|VMware|VirtualBox|Loopback'
    })
    $cand = @()
    foreach ($ad in $adapters) {
        $ip = Get-NetIPAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
              Where-Object { $_.IPAddress -notmatch '^169\.254\.' -and $_.IPAddress -ne '127.0.0.1' } |
              Select-Object -First 1
        if ($ip) {
            $rt = Get-NetRoute -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1
            $prio = if ($rt) { 1 } elseif ($ad.InterfaceDescription -match 'Wi-Fi|Wireless|Ethernet|Realtek|Intel|Qualcomm|MediaTek|Broadcom') { 5 } else { 10 }
            $prof = Get-NetConnectionProfile -InterfaceIndex $ad.ifIndex -ErrorAction SilentlyContinue | Select-Object -First 1
            $cand += [PSCustomObject]@{
                AdapterName = $ad.Name
                ProfileName = if ($prof -and $prof.Name) { $prof.Name } else { $ad.Name }
                IP          = $ip.IPAddress
                Prefix      = [int]$ip.PrefixLength
                Gateway     = if ($rt) { $rt.NextHop } else { '' }
                Prio        = $prio
            }
        }
    }
    if ($cand.Count -eq 0) {
        $defRt = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
        if ($defRt) {
            $ip = Get-NetIPAddress -InterfaceIndex $defRt.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                  Where-Object { $_.IPAddress -notmatch '^169\.254\.' -and $_.IPAddress -ne '127.0.0.1' } |
                  Select-Object -First 1
            $ad = Get-NetAdapter -InterfaceIndex $defRt.InterfaceIndex -ErrorAction SilentlyContinue
            if ($ip -and $ad) {
                $prof = Get-NetConnectionProfile -InterfaceIndex $defRt.InterfaceIndex -ErrorAction SilentlyContinue | Select-Object -First 1
                $cand += [PSCustomObject]@{
                    AdapterName = $ad.Name
                    ProfileName = if ($prof -and $prof.Name) { $prof.Name } else { $ad.Name }
                    IP          = $ip.IPAddress
                    Prefix      = [int]$ip.PrefixLength
                    Gateway     = $defRt.NextHop
                    Prio        = 20
                }
            }
        }
    }
    return ($cand | Sort-Object Prio | Select-Object -First 1)
}

function Get-LocalDrivers {
    param([bool]$IncludeVirtual = $false)
    $all = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name -Unique | Sort-Object)
    if ($IncludeVirtual) { return $all }
    return @($all | Where-Object { $_ -notmatch $VIRTUAL_DRV_RE })
}

function Find-BestLocalDriver {
    param([string]$HintDriver, [string]$ShareOrModel, [string[]]$LocalDrivers)
    if (-not $LocalDrivers -or $LocalDrivers.Count -eq 0) { return '' }
    $tDrv = ($HintDriver + '').Trim()
    $tSh  = ($ShareOrModel + '').Trim()
    if (-not $tDrv -and -not $tSh) { return '' }

    $tDrvNorm = ($tDrv.ToLower() -replace '[^a-z0-9]', '')
    $tShNorm  = ($tSh.ToLower() -replace '[^a-z0-9]', '')
    $rawHint  = ($tDrv + ' ' + $tSh).ToLower()
    $toks = @()
    foreach ($m in [regex]::Matches($rawHint, '[a-z]*\d+[a-z0-9]*')) {
        $tv = $m.Value
        if ($tv.Length -ge 3 -and $tv -notmatch '^(v3|v4|x64|x86|32bit|64bit|9100|515|631)$') {
            $toks += [PSCustomObject]@{ T = $tv; W = 12 }
            if ($tv -match '^([a-z]+\d{2,})[a-z]+$') {
                $toks += [PSCustomObject]@{ T = $matches[1]; W = 6 }
            }
        }
    }
    $brands = @()
    foreach ($br in @('canon','epson','brother','hp','ricoh','xerox','kyocera','samsung','fuji','pantum','zebra','xprinter')) {
        if ($rawHint -match ('\b' + $br + '\b') -or $rawHint.StartsWith($br)) { $brands += $br }
    }

    $best = ''
    $bestScore = 0
    foreach ($nm in $LocalDrivers) {
        if ($nm -match $VIRTUAL_DRV_RE) { continue }
        $low = $nm.ToLower()
        $dNorm = ($low -replace '[^a-z0-9]', '')
        $sc = 0
        if ($tDrv -and $low -eq $tDrv.ToLower()) {
            $sc = 1000
        } else {
            if ($tDrvNorm.Length -ge 4 -and $dNorm.Contains($tDrvNorm)) { $sc += 200 }
            if ($tShNorm.Length -ge 4 -and $dNorm.Contains($tShNorm))   { $sc += 150 }
            foreach ($tk in $toks) {
                if ($low -match ('(^|[^a-z0-9])' + [regex]::Escape($tk.T) + '([^a-z0-9]|$)') -or $dNorm.Contains($tk.T)) {
                    $sc += $tk.W
                }
            }
            if ($sc -gt 0) {
                foreach ($br in $brands) {
                    if ($low.Contains($br)) { $sc += 5 }
                }
            }
        }
        if ($sc -gt $bestScore) {
            $bestScore = $sc
            $best = $nm
        }
    }
    if ($bestScore -ge 10) { return $best }
    return ''
}

function Get-InstalledPrinterLookup {
    $prts = @(Get-Printer -ErrorAction SilentlyContinue)
    $tcpPorts = @{}
    foreach ($tp in @(Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue)) {
        $tcpPorts[$tp.Name] = $tp
    }
    $list = @()
    foreach ($p in $prts) {
        $tp = if ($tcpPorts.ContainsKey($p.PortName)) { $tcpPorts[$p.PortName] } else { $null }
        $list += [PSCustomObject]@{
            Name        = $p.Name
            DriverName  = $p.DriverName
            PortName    = $p.PortName
            HostAddress = if ($tp) { [string]$tp.HostAddress } else { '' }
            PortNumber  = if ($tp) { [int]$tp.PortNumber } else { 0 }
            Protocol    = if ($tp) { [int]$tp.Protocol } else { 0 }
            Queue       = if ($tp) { [string]$tp.Queue } else { '' }
        }
    }
    return $list
}

function Match-InstalledPrinter {
    param($Item, $InstalledList)
    if (-not $InstalledList) { return $null }
    $ipL    = ($Item.IP + '').ToLower()
    $hostL  = ($Item.Host + '').ToLower()
    $hostSh = if ($hostL -and $hostL -ne '-') { $hostL.Split('.')[0] } else { '' }
    $qL     = ($Item.Queue + '').ToLower()
    foreach ($inst in $InstalledList) {
        $ih   = ($inst.HostAddress + '').ToLower()
        $ihSh = if ($ih) { $ih.Split('.')[0] } else { '' }
        $ipn  = ($inst.PortName + '').ToLower()
        $iq   = ($inst.Queue + '').ToLower()
        $inm  = ($inst.Name + '').ToLower()
        $hostMatch = ($ih -eq $ipL) -or ($hostL -and $hostL -ne '-' -and ($ih -eq $hostL -or ($hostSh -and $ihSh -eq $hostSh)))
        if ($Item.Mode -eq 'LPR') {
            if ($inst.Protocol -eq 2 -and $hostMatch -and $iq -eq $qL) { return $inst }
        } elseif ($Item.Mode -eq 'LAN') {
            if ($hostMatch) { return $inst }
            if ($ipn -like "*$ipL*" -or ($hostSh -and $ipn -like "*$hostSh*")) { return $inst }
            if ($inm -like "*$ipL*") { return $inst }
        } elseif ($Item.Mode -eq 'SMB') {
            $uncIp = "\\$ipL\$qL"
            $uncHs = if ($hostSh) { "\\$hostSh\$qL" } else { '' }
            if ($inm -eq $uncIp -or $ipn -eq $uncIp -or ($uncHs -and ($inm -eq $uncHs -or $ipn -eq $uncHs))) { return $inst }
        } elseif ($Item.Mode -eq 'OFFLINE') {
            if ($inst.Name -eq $Item.InstalledName) { return $inst }
        }
    }
    return $null
}

function Resolve-PreferredHost {
    param([string]$HostName, [string]$ExpectedIp)
    if (-not $HostName -or $HostName -eq '-' -or $HostName -eq $ExpectedIp) { return $ExpectedIp }
    $cands = @($HostName.Split('.')[0], $HostName) | Select-Object -Unique
    foreach ($cand in $cands) {
        if (-not $cand) { continue }
        try {
            $iar = [System.Net.Dns]::BeginGetHostAddresses($cand, $null, $null)
            if ($iar.AsyncWaitHandle.WaitOne(700, $false)) {
                $addrs = @([System.Net.Dns]::EndGetHostAddresses($iar) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | Select-Object -ExpandProperty IPAddressToString)
                if ($addrs -contains $ExpectedIp) { return $cand }
            }
        } catch {}
    }
    return $ExpectedIp
}

function Install-NetworkPrinter {
    param($Item, [string]$SelectedDriver)

    if ($Item.Mode -eq 'OFFLINE') {
        return [PSCustomObject]@{ Ok = $false; PrinterName = $Item.InstalledName; Message = "Printer '$($Item.InstalledName)' sedang Offline (PC/printer target belum menyala atau tidak terjangkau di jaringan)." }
    }

    $existing = Match-InstalledPrinter -Item $Item -InstalledList (Get-InstalledPrinterLookup)
    if ($existing) {
        return [PSCustomObject]@{ Ok = $true; PrinterName = $existing.Name; Message = "Printer sudah terpasang sebelumnya: $($existing.Name)"; Reused = $true }
    }

    $useHost = Resolve-PreferredHost -HostName $Item.Host -ExpectedIp $Item.IP

    if ($Item.Mode -eq 'LAN') {
        if ($SelectedDriver -eq $IPP_AUTO_LABEL) {
            if (-not $Item.HasIPP) {
                return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = 'Printer ini tidak membuka Port 631 (IPP). Pilih atau install driver merek printer terlebih dahulu.' }
            }
            $before = @(Get-Printer -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
            $ippCandidates = @("http://$($Item.IP):631/ipp/print", "http://$($Item.IP)/ipp/print", "http://$($Item.IP):631/")
            $lastErr = ''
            foreach ($u in $ippCandidates) {
                try {
                    Add-Printer -IppURL $u -ErrorAction Stop
                    Start-Sleep -Milliseconds 400
                    $after = @(Get-Printer -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
                    $added = @($after | Where-Object { $before -notcontains $_ }) | Select-Object -First 1
                    $finalNm = if ($added) { $added } else { $Item.DisplayName }
                    return [PSCustomObject]@{ Ok = $true; PrinterName = $finalNm; Message = "Berhasil pasang otomatis via IPP ($u) tanpa install driver tambahan." }
                } catch { $lastErr = $_.Exception.Message }
            }
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal pasang otomatis via IPP: $lastErr. Coba install driver resmi merek printer lalu pasang ulang." }
        }
        if (-not $SelectedDriver) {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = 'Driver belum dipilih. Pilih driver lokal atau klik "Install Driver...".' }
        }
        $portName = "IP_$($Item.IP)"
        $prtName  = "$($Item.DisplayName) ($($Item.IP))"
        if ($prtName.Length -gt 80) { $prtName = $prtName.Substring(0, 80).Trim() }
        try {
            if (-not (Get-PrinterPort -Name $portName -ErrorAction SilentlyContinue)) {
                Add-PrinterPort -Name $portName -PrinterHostAddress $Item.IP -PortNumber 9100 -ErrorAction Stop
            }
            $tp = Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $portName }
            if ($tp -and $tp.SNMPEnabled) { Set-CimInstance -InputObject $tp -Property @{ SNMPEnabled = $false } -ErrorAction SilentlyContinue }
            if (Get-Printer -Name $prtName -ErrorAction SilentlyContinue) { Remove-Printer -Name $prtName -ErrorAction SilentlyContinue }
            Add-Printer -Name $prtName -DriverName $SelectedDriver -PortName $portName -ErrorAction Stop
            # Matikan Bidirectional Support agar Canon/Epson Status Monitor tidak mentok di 'Collecting printer status'
            $wmiPrt = Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $prtName }
            if ($wmiPrt -and $wmiPrt.EnableBIDI) { Set-CimInstance -InputObject $wmiPrt -Property @{ EnableBIDI = $false } -ErrorAction SilentlyContinue }
            return [PSCustomObject]@{ Ok = $true; PrinterName = $prtName; Message = "Berhasil pasang printer LAN '$prtName' di Port 9100 (SNMP=Off, BiDi=Off)." }
        } catch {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal pasang printer LAN: $($_.Exception.Message)" }
        }
    }

    if ($Item.Mode -eq 'LPR') {
        if (-not $SelectedDriver -or $SelectedDriver -eq $IPP_AUTO_LABEL) {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Printer PC LPR membutuhkan driver lokal yang cocok (misal '$($Item.RemoteDriver)'). Klik 'Install Driver...' jika belum terpasang." }
        }
        $safeQ = ($Item.Queue -replace '[^A-Za-z0-9]+', '_')
        if ($safeQ.Length -gt 24) { $safeQ = $safeQ.Substring(0, 24) }
        $portName = "LPR_$($Item.IP)_$safeQ"
        $prtName  = "$($Item.DisplayName) (LAN)"
        if ($prtName.Length -gt 80) { $prtName = $prtName.Substring(0, 80).Trim() }
        try {
            if (Get-PrinterPort -Name $portName -ErrorAction SilentlyContinue) {
                $oldTp = Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $portName }
                if ($oldTp -and ($oldTp.HostAddress -ne $useHost -or $oldTp.Queue -ne $Item.Queue)) {
                    $usedBy = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -eq $portName })
                    if ($usedBy.Count -eq 0) {
                        Remove-PrinterPort -Name $portName -ErrorAction SilentlyContinue
                        Add-PrinterPort -Name $portName -LprHostAddress $useHost -LprQueueName $Item.Queue -LprByteCounting -ErrorAction Stop
                    }
                }
            } else {
                Add-PrinterPort -Name $portName -LprHostAddress $useHost -LprQueueName $Item.Queue -LprByteCounting -ErrorAction Stop
            }
            $tp = Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $portName }
            if ($tp -and $tp.SNMPEnabled) { Set-CimInstance -InputObject $tp -Property @{ SNMPEnabled = $false } -ErrorAction SilentlyContinue }
            if (Get-Printer -Name $prtName -ErrorAction SilentlyContinue) { Remove-Printer -Name $prtName -ErrorAction SilentlyContinue }
            Add-Printer -Name $prtName -DriverName $SelectedDriver -PortName $portName -ErrorAction Stop
            # Matikan Bidirectional Support agar Canon/Epson Status Monitor tidak mentok di 'Collecting printer status' pada port LPR 515
            $wmiPrt = Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $prtName }
            if ($wmiPrt -and $wmiPrt.EnableBIDI) { Set-CimInstance -InputObject $wmiPrt -Property @{ EnableBIDI = $false } -ErrorAction SilentlyContinue }
            return [PSCustomObject]@{ Ok = $true; PrinterName = $prtName; Message = "Berhasil pasang '$prtName' lewat LPR Port 515 ke $useHost (BiDi=Off)." }
        } catch {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal pasang printer LPR: $($_.Exception.Message)" }
        }
    }

    if ($Item.Mode -eq 'SMB') {
        $unc = "\\$useHost\$($Item.Queue)"
        try {
            Add-Printer -ConnectionName $unc -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; PrinterName = $unc; Message = "Berhasil tersambung ke share SMB '$unc'." }
        } catch {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal sambung SMB '$unc': $($_.Exception.Message). PC ini belum membuka layanan LPD Port 515 sehingga terblokir kebijakan Windows (biasanya 0x0000011b)." }
        }
    }

    return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = 'Mode printer tidak dikenali.' }
}

function Send-DocumentToPrinter {
    param([string]$FilePath, [string]$PrinterName)

    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        return [PSCustomObject]@{ Ok = $false; OpenedFallback = $false; Message = "File tidak ditemukan: $FilePath" }
    }
    $ext = [System.IO.Path]::GetExtension($FilePath).ToLower()
    $dq = [char]34

    if ($ext -in @('.txt', '.log', '.ini', '.csv')) {
        try {
            Start-Process -FilePath 'notepad.exe' -ArgumentList ("/pt $dq$FilePath$dq $dq$PrinterName$dq") -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; OpenedFallback = $false; Message = "Dokumen teks dikirim ke '$PrinterName' via Notepad." }
        } catch {}
    }

    if ($ext -in @('.jpg', '.jpeg', '.png', '.bmp', '.gif', '.tif', '.tiff')) {
        try {
            Start-Process -FilePath 'mspaint.exe' -ArgumentList ("/pt $dq$FilePath$dq $dq$PrinterName$dq") -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; OpenedFallback = $false; Message = "Gambar dikirim ke '$PrinterName' via Paint." }
        } catch {}
    }

    $hasPrintTo = $false
    try {
        $progId = (Get-ItemProperty -LiteralPath "Registry::HKEY_CLASSES_ROOT\$ext" -ErrorAction SilentlyContinue).'(default)'
        if ($progId) {
            $ptCmd = (Get-ItemProperty -LiteralPath "Registry::HKEY_CLASSES_ROOT\$progId\shell\printto\command" -ErrorAction SilentlyContinue).'(default)'
            if ($ptCmd) { $hasPrintTo = $true }
        }
    } catch {}

    if ($hasPrintTo) {
        try {
            Start-Process -FilePath $FilePath -Verb PrintTo -ArgumentList ($dq + $PrinterName + $dq) -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; OpenedFallback = $false; Message = "Dokumen dikirim ke '$PrinterName' lewat aplikasi bawaan ($ext)." }
        } catch {}
    }

    if ($ext -eq '.pdf') {
        $pdfTools = @(
            @{ Path = 'C:\Program Files\PDF24\pdf24-Reader.exe'; Args = "/printTo $dq$PrinterName$dq $dq$FilePath$dq" },
            @{ Path = 'C:\Program Files (x86)\PDF24\pdf24-Reader.exe'; Args = "/printTo $dq$PrinterName$dq $dq$FilePath$dq" },
            @{ Path = 'C:\Program Files\Foxit Software\Foxit PDF Reader\FoxitPDFReader.exe'; Args = "/t $dq$FilePath$dq $dq$PrinterName$dq" },
            @{ Path = 'C:\Program Files (x86)\Foxit Software\Foxit PDF Reader\FoxitPDFReader.exe'; Args = "/t $dq$FilePath$dq $dq$PrinterName$dq" },
            @{ Path = 'C:\Program Files\Foxit Software\Foxit PhantomPDF\FoxitPhantomPDF.exe'; Args = "/t $dq$FilePath$dq $dq$PrinterName$dq" },
            @{ Path = 'C:\Program Files (x86)\Foxit Software\Foxit PhantomPDF\FoxitPhantomPDF.exe'; Args = "/t $dq$FilePath$dq $dq$PrinterName$dq" },
            @{ Path = 'C:\Program Files\Adobe\Acrobat DC\Acrobat\Acrobat.exe'; Args = "/t $dq$FilePath$dq $dq$PrinterName$dq" },
            @{ Path = 'C:\Program Files (x86)\Adobe\Acrobat Reader DC\Reader\AcroRd32.exe'; Args = "/t $dq$FilePath$dq $dq$PrinterName$dq" },
            @{ Path = "$env:LOCALAPPDATA\SumatraPDF\SumatraPDF.exe"; Args = "-print-to $dq$PrinterName$dq -silent $dq$FilePath$dq" },
            @{ Path = 'C:\Program Files\SumatraPDF\SumatraPDF.exe'; Args = "-print-to $dq$PrinterName$dq -silent $dq$FilePath$dq" }
        )
        foreach ($pt in $pdfTools) {
            if (Test-Path -LiteralPath $pt.Path) {
                try {
                    Start-Process -FilePath $pt.Path -ArgumentList $pt.Args -ErrorAction Stop
                    return [PSCustomObject]@{ Ok = $true; OpenedFallback = $false; Message = "PDF dikirim ke '$PrinterName' via $([IO.Path]::GetFileNameWithoutExtension($pt.Path))." }
                } catch {}
            }
        }
    }

    try {
        Start-Process -FilePath $FilePath -ErrorAction Stop
        return [PSCustomObject]@{
            Ok             = $true
            OpenedFallback = $true
            Message        = "Aplikasi pembuka file '$ext' di PC ini tidak mendukung cetak langsung tanpa dialog. Dokumen sudah dibuka; silakan tekan Ctrl+P lalu pilih printer: $PrinterName"
        }
    } catch {
        return [PSCustomObject]@{ Ok = $false; OpenedFallback = $false; Message = "Gagal mencetak atau membuka file: $($_.Exception.Message)" }
    }
}

# ----------------------------------------------------------------------------
# SCRIPTBLOCK SCANNER BACKGROUND (NON-BLOCKING UI)
# ----------------------------------------------------------------------------
$SCANNER_SCRIPT = {
    param([string]$LocalIp, [int]$Prefix, [bool]$IncludeSmbOnly, [hashtable]$SyncState)
    $ErrorActionPreference = 'SilentlyContinue'

    if ($Prefix -lt 21 -or $Prefix -gt 30) { $Prefix = 24 }
    $ipBytes = ([System.Net.IPAddress]::Parse($LocalIp)).GetAddressBytes()
    [Array]::Reverse($ipBytes)
    $ipInt = [uint64][System.BitConverter]::ToUInt32($ipBytes, 0)
    $blockSize = [uint64][math]::Pow(2, 32 - $Prefix)
    $netInt = [uint64]([math]::Floor($ipInt / $blockSize) * $blockSize)
    $firstHost = $netInt + 1
    $lastHost  = $netInt + $blockSize - 2

    $toIp = { param($n) return ('' + (($n -shr 24) -band 255) + '.' + (($n -shr 16) -band 255) + '.' + (($n -shr 8) -band 255) + '.' + ($n -band 255)) }
    $targets = New-Object System.Collections.Generic.List[System.Net.IPAddress]
    for ($n = $firstHost; $n -le $lastHost; $n++) {
        if ($n -eq $ipInt) { continue }
        $targets.Add([System.Net.IPAddress]::Parse((& $toIp $n)))
    }

    $scanPort = {
        param($ipList, [int]$port, [int]$waitMs, [int]$batchSize)
        $found = New-Object System.Collections.Generic.List[string]
        for ($i = 0; $i -lt $ipList.Count; $i += $batchSize) {
            $end = [Math]::Min($i + $batchSize - 1, $ipList.Count - 1)
            $batch = New-Object System.Collections.Generic.List[object]
            for ($j = $i; $j -le $end; $j++) {
                $addr = $ipList[$j]
                try {
                    $cli = New-Object System.Net.Sockets.TcpClient
                    $iar = $cli.BeginConnect($addr, $port, $null, $null)
                    $batch.Add([PSCustomObject]@{ IP = $addr.ToString(); Client = $cli; Async = $iar })
                } catch {}
            }
            Start-Sleep -Milliseconds $waitMs
            foreach ($it in $batch) {
                try {
                    if ($it.Async.IsCompleted) {
                        $it.Client.EndConnect($it.Async)
                        if ($it.Client.Connected) { $found.Add($it.IP) }
                    }
                } catch {} finally { try { $it.Client.Close() } catch {} }
            }
        }
        return $found
    }

    $SyncState.Pct = 15
    $SyncState.Status = "Memindai printer LAN/Wi-Fi (Port 9100 & 631) pada $($targets.Count) alamat..."
    $p9100 = & $scanPort $targets 9100 350 256
    $SyncState.Pct = 35
    $p631  = & $scanPort $targets 631  350 256

    $SyncState.Pct = 55
    $SyncState.Status = "Memindai layanan PC Printer LPD (Port 515)..."
    $p515  = & $scanPort $targets 515  350 256

    $p445 = New-Object System.Collections.Generic.List[string]
    if ($IncludeSmbOnly) {
        $SyncState.Pct = 68
        $SyncState.Status = "Memindai PC Windows Sharing (Port 445)..."
        $p445 = & $scanPort $targets 445 350 256
    }

    $getHostFast = {
        param([string]$ip)
        try {
            $iar = [System.Net.Dns]::BeginGetHostEntry($ip, $null, $null)
            if ($iar.AsyncWaitHandle.WaitOne(350, $false)) {
                $he = [System.Net.Dns]::EndGetHostEntry($iar)
                if ($he -and $he.HostName -and $he.HostName -ne $ip) { return $he.HostName }
            }
        } catch {}
        return '-'
    }

    $getSnmpModel = {
        param([string]$ip)
        [byte[]]$pkt = 0x30,0x2c,0x02,0x01,0x00,0x04,0x06,0x70,0x75,0x62,0x6c,0x69,0x63,0xa0,0x1f,0x02,0x04,0x00,0x00,0x00,0x02,0x02,0x01,0x00,0x02,0x01,0x00,0x30,0x11,0x30,0x0f,0x06,0x0b,0x2b,0x06,0x01,0x02,0x01,0x19,0x03,0x02,0x01,0x03,0x01,0x05,0x00
        $udp = $null
        try {
            $udp = New-Object System.Net.Sockets.UdpClient
            $udp.Client.ReceiveTimeout = 600
            [void]$udp.Send($pkt, $pkt.Length, $ip, 161)
            $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
            $resp = $udp.Receive([ref]$ep)
            for ($k = $resp.Length - 2; $k -ge 20; $k--) {
                if ($resp[$k] -eq 0x04) {
                    $len = [int]$resp[$k + 1]
                    if ($len -ge 3 -and ($k + 2 + $len) -le $resp.Length) {
                        $val = ([System.Text.Encoding]::ASCII.GetString($resp, $k + 2, $len) -replace '[^\x20-\x7E]+', ' ').Trim()
                        if ($val -and $val -ne 'public') { return $val }
                    }
                }
            }
        } catch {} finally { if ($udp) { try { $udp.Close() } catch {} } }
        return ''
    }

    $getHttpModel = {
        param([string]$ip)
        $c = $null
        try {
            $c = New-Object System.Net.Sockets.TcpClient
            $ar = $c.BeginConnect([System.Net.IPAddress]::Parse($ip), 80, $null, $null)
            if ($ar.AsyncWaitHandle.WaitOne(450, $false)) {
                $c.EndConnect($ar)
                if ($c.Connected) {
                    $st = $c.GetStream(); $st.ReadTimeout = 500; $st.WriteTimeout = 450
                    $req = [System.Text.Encoding]::ASCII.GetBytes("GET / HTTP/1.0`r`nHost: $ip`r`n`r`n")
                    $st.Write($req, 0, $req.Length)
                    $buf = New-Object byte[] 4096; $tot = 0
                    try { while ($tot -lt 4096) { $r = $st.Read($buf, $tot, 4096 - $tot); if ($r -le 0) { break }; $tot += $r } } catch {}
                    $html = [System.Text.Encoding]::UTF8.GetString($buf, 0, $tot)
                    if ($html -match '(?is)<title>\s*([^<]+?)\s*</title>') {
                        $t = ($matches[1] -replace '\s+', ' ').Trim()
                        if ($t -and $t -notmatch '^(Home|Status|Redirect|301|302|404|Login)$') { return $t }
                    }
                }
            }
        } catch {} finally { if ($c) { try { $c.Close() } catch {} } }
        return ''
    }

    $testLpdQueue = {
        param([string]$ip, [string]$queueName)
        $c = $null
        try {
            $c = New-Object System.Net.Sockets.TcpClient
            $ar = $c.BeginConnect([System.Net.IPAddress]::Parse($ip), 515, $null, $null)
            if ($ar.AsyncWaitHandle.WaitOne(600, $false)) {
                $c.EndConnect($ar)
                if ($c.Connected) {
                    $st = $c.GetStream(); $st.ReadTimeout = 800; $st.WriteTimeout = 600
                    $bytes = [System.Text.Encoding]::ASCII.GetBytes(([char]2) + $queueName + "`n")
                    $st.Write($bytes, 0, $bytes.Length)
                    $ack = $st.ReadByte()
                    if ($ack -eq 0) {
                        $ab = [byte[]]@(1, 10)
                        $st.Write($ab, 0, $ab.Length)
                        return $true
                    }
                }
            }
        } catch {} finally { if ($c) { try { $c.Close() } catch {} } }
        return $false
    }

    $getNetViewShares = {
        param([string]$ip)
        $shares = @()
        try {
            $psi = New-Object System.Diagnostics.ProcessStartInfo
            $psi.FileName = 'net.exe'
            $psi.Arguments = "view \\$ip"
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $pr = [System.Diagnostics.Process]::Start($psi)
            $to = $pr.StandardOutput.ReadToEndAsync()
            $te = $pr.StandardError.ReadToEndAsync()
            if ($pr.WaitForExit(1800)) {
                $pr.WaitForExit()
                foreach ($ln in ($to.Result -split '\r?\n')) {
                    if ($ln -notmatch '\s{2,}Disk(?:\s|$)' -and $ln -match '^(.+?)\s{2,}Print\b') {
                        $s = $matches[1].Trim()
                        if ($s -and $s -ne 'Share name') { $shares += $s }
                    }
                }
            } else { try { $pr.Kill() } catch {} }
        } catch {}
        return $shares
    }

    $getRemoteDriverMap = {
        param([string]$ip)
        $map = @{}
        try {
            $ps = [PowerShell]::Create()
            [void]$ps.AddScript('param($h) $m=@{}; try { Get-Printer -ComputerName $h -ErrorAction Stop | ForEach-Object { if ($_.ShareName) { $m[$_.ShareName.ToLower()] = $_.DriverName }; if ($_.Name) { $m[$_.Name.ToLower()] = $_.DriverName } } } catch {}; $m').AddArgument($ip)
            $ar = $ps.BeginInvoke()
            if ($ar.AsyncWaitHandle.WaitOne(1200, $false)) {
                $res = $ps.EndInvoke($ar)
                if ($res -and $res.Count -gt 0 -and $res[0]) { $map = $res[0] }
            } else { try { $ps.BeginStop($null, $null) } catch {} }
            $ps.Dispose()
        } catch {}
        return $map
    }

    $results = New-Object System.Collections.Generic.List[object]

    $lanIps = @($p9100 + $p631 | Select-Object -Unique)
    $SyncState.Pct = 76
    $SyncState.Status = "Mengidentifikasi $($lanIps.Count) printer LAN/Wi-Fi..."
    foreach ($ip in $lanIps) {
        $hn = & $getHostFast $ip
        $mdl = & $getSnmpModel $ip
        if (-not $mdl) { $mdl = & $getHttpModel $ip }
        if (-not $mdl) { $mdl = if ($hn -ne '-') { $hn } else { "Printer LAN $ip" } }
        $hasIpp = ($p631 -contains $ip)
        $has9100 = ($p9100 -contains $ip)
        $jalur = if ($has9100 -and $hasIpp) { 'LAN/Wi-Fi (9100/IPP)' } elseif ($hasIpp) { 'LAN/Wi-Fi (IPP 631)' } else { 'LAN/Wi-Fi (9100)' }
        $results.Add([PSCustomObject]@{
            Mode         = 'LAN'
            DisplayName  = $mdl
            RouteLabel   = $jalur
            IP           = $ip
            Host         = $hn
            Queue        = ''
            RemoteDriver = $mdl
            HasIPP       = $hasIpp
            Has9100      = $has9100
        })
    }

    $lpdPcs = @($p515 | Where-Object { $lanIps -notcontains $_ } | Select-Object -Unique)
    $SyncState.Pct = 88
    $SyncState.Status = "Memverifikasi antrean pada $($lpdPcs.Count) PC LPD (Port 515)..."
    foreach ($ip in $lpdPcs) {
        $shares = @(& $getNetViewShares $ip)
        if ($shares.Count -eq 0) { continue }
        $hn = & $getHostFast $ip
        $drvMap = & $getRemoteDriverMap $ip
        foreach ($sh in $shares) {
            $lpdOk = & $testLpdQueue $ip $sh
            $remDrv = if ($drvMap -and $drvMap.ContainsKey($sh.ToLower())) { [string]$drvMap[$sh.ToLower()] } else { '' }
            if ($lpdOk) {
                $results.Add([PSCustomObject]@{
                    Mode         = 'LPR'
                    DisplayName  = $sh
                    RouteLabel   = 'PC LPR (Port 515)'
                    IP           = $ip
                    Host         = $hn
                    Queue        = $sh
                    RemoteDriver = $remDrv
                    HasIPP       = $false
                    Has9100      = $false
                })
            } elseif ($IncludeSmbOnly) {
                $results.Add([PSCustomObject]@{
                    Mode         = 'SMB'
                    DisplayName  = $sh
                    RouteLabel   = 'PC SMB (Port 445)'
                    IP           = $ip
                    Host         = $hn
                    Queue        = $sh
                    RemoteDriver = $remDrv
                    HasIPP       = $false
                    Has9100      = $false
                })
            }
        }
    }

    if ($IncludeSmbOnly) {
        $smbOnly = @($p445 | Where-Object { $lanIps -notcontains $_ -and $lpdPcs -notcontains $_ } | Select-Object -Unique)
        $SyncState.Pct = 95
        $SyncState.Status = "Memeriksa share pada $($smbOnly.Count) PC SMB..."
        foreach ($ip in $smbOnly) {
            $shares = @(& $getNetViewShares $ip)
            if ($shares.Count -eq 0) { continue }
            $hn = & $getHostFast $ip
            $drvMap = & $getRemoteDriverMap $ip
            foreach ($sh in $shares) {
                $remDrv = if ($drvMap -and $drvMap.ContainsKey($sh.ToLower())) { [string]$drvMap[$sh.ToLower()] } else { '' }
                $results.Add([PSCustomObject]@{
                    Mode         = 'SMB'
                    DisplayName  = $sh
                    RouteLabel   = 'PC SMB (Port 445)'
                    IP           = $ip
                    Host         = $hn
                    Queue        = $sh
                    RemoteDriver = $remDrv
                    HasIPP       = $false
                    Has9100      = $false
                })
            }
        }
    }

    $SyncState.Pct = 100
    $SyncState.Status = "Ditemukan $($results.Count) printer siap di jaringan."
    return $results
}

# ----------------------------------------------------------------------------
# XAML: SPLASH / LOADING SCREEN (CYBER TERMINAL STYLE)
# ----------------------------------------------------------------------------
$SPLASH_XAML = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Quick Print LAN - Loading"
        Width="780" Height="450"
        WindowStartupLocation="CenterScreen"
        WindowStyle="None"
        AllowsTransparency="True"
        Background="Transparent"
        ResizeMode="NoResize"
        Topmost="True">
    <Border Margin="14" CornerRadius="14" BorderThickness="1" BorderBrush="#1D3A52">
        <Border.Background>
            <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                <GradientStop Color="#050C14" Offset="0"/>
                <GradientStop Color="#091624" Offset="0.58"/>
                <GradientStop Color="#0D2234" Offset="1"/>
            </LinearGradientBrush>
        </Border.Background>
        <Border.Effect>
            <DropShadowEffect BlurRadius="22" ShadowDepth="6" Opacity="0.65" Color="#000000"/>
        </Border.Effect>
        <Grid ClipToBounds="True">
            <!-- Latar belakang bintang tipis & watermark radar/printer vektor di sisi kanan -->
            <Canvas IsHitTestVisible="False">
                <!-- Titik bintang halus -->
                <Ellipse Canvas.Left="74" Canvas.Top="48" Width="3" Height="3" Fill="#CBD5E1" Opacity="0.75"/>
                <Ellipse Canvas.Left="248" Canvas.Top="36" Width="2.5" Height="2.5" Fill="#94A3B8" Opacity="0.7"/>
                <Ellipse Canvas.Left="332" Canvas.Top="68" Width="3" Height="3" Fill="#E2E8F0" Opacity="0.8"/>
                <Ellipse Canvas.Left="418" Canvas.Top="94" Width="7" Height="7" Stroke="#CBD5E1" StrokeThickness="1.3" Opacity="0.85"/>
                <Ellipse Canvas.Left="68" Canvas.Top="310" Width="7" Height="7" Stroke="#CBD5E1" StrokeThickness="1.3" Opacity="0.8"/>
                <Ellipse Canvas.Left="124" Canvas.Top="275" Width="2.5" Height="2.5" Fill="#94A3B8" Opacity="0.6"/>
                <Ellipse Canvas.Left="310" Canvas.Top="322" Width="3" Height="3" Fill="#38BDF8" Opacity="0.7"/>
                <Ellipse Canvas.Left="540" Canvas.Top="52" Width="2.5" Height="2.5" Fill="#94A3B8" Opacity="0.6"/>

                <!-- Watermark geometris radar & node jaringan di sisi kanan -->
                <Ellipse Canvas.Left="465" Canvas.Top="36" Width="290" Height="290" Stroke="#17344D" StrokeThickness="2" Opacity="0.65"/>
                <Ellipse Canvas.Left="510" Canvas.Top="81" Width="200" Height="200" Stroke="#1D4160" StrokeThickness="1.8" StrokeDashArray="6 4" Opacity="0.65"/>
                <Ellipse Canvas.Left="555" Canvas.Top="126" Width="110" Height="110" Stroke="#245175" StrokeThickness="1.5" Opacity="0.65"/>
                <Path Data="M 445,181 L 745,181 M 610,20 L 610,340 M 495,68 L 725,295" Stroke="#163047" StrokeThickness="1.2" Opacity="0.55"/>
                <!-- Siluet printer vektor geometris tipis di pusat radar -->
                <Path Data="M 580,148 L 640,148 L 640,166 L 580,166 Z M 568,166 L 652,166 L 652,202 L 638,202 L 638,214 L 582,214 L 582,202 L 568,202 Z M 588,188 L 632,188 L 632,208 L 588,208 Z"
                      Stroke="#2B618C" StrokeThickness="2" Fill="#0F263B" Opacity="0.55"/>
                <Ellipse Canvas.Left="610" Canvas.Top="95" Width="9" Height="9" Fill="#22D3EE" Opacity="0.45"/>
                <Ellipse Canvas.Left="508" Canvas.Top="192" Width="7" Height="7" Fill="#EF4444" Opacity="0.5"/>
                <Ellipse Canvas.Left="682" Canvas.Top="234" Width="8" Height="8" Fill="#84CC16" Opacity="0.45"/>
            </Canvas>

            <!-- Konten Utama Splash Screen -->
            <Grid Margin="28,24,28,20">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- Baris atas kecil: status window & tombol tutup -->
                <DockPanel Grid.Row="0" LastChildFill="False">
                    <TextBlock Text="QUICK PRINT LAN  //  NETWORK DISCOVERY ENGINE"
                               FontFamily="Consolas" FontSize="10.5" Foreground="#64748B" VerticalAlignment="Center"/>
                    <Button x:Name="BtnSplashSkip" DockPanel.Dock="Right" Content="Masuk ke Menu Utama &gt;"
                            FontFamily="Segoe UI" FontSize="11.5" FontWeight="SemiBold"
                            Foreground="#93C5FD" Background="#10253A" BorderBrush="#244B6E" BorderThickness="1"
                            Padding="12,4" Cursor="Hand">
                        <Button.Template>
                            <ControlTemplate TargetType="Button">
                                <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                        BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Border>
                                <ControlTemplate.Triggers>
                                    <Trigger Property="IsMouseOver" Value="True">
                                        <Setter TargetName="bd" Property="Background" Value="#183857"/>
                                        <Setter Property="Foreground" Value="#FFFFFF"/>
                                    </Trigger>
                                </ControlTemplate.Triggers>
                            </ControlTemplate>
                        </Button.Template>
                    </Button>
                </DockPanel>

                <!-- Area ASCII Banner + Reticle + Tagline Hijau (gaya gambar 2) -->
                <Grid Grid.Row="1" Margin="0,12,0,4">
                    <StackPanel VerticalAlignment="Center">
                        <!-- Blok 1: QUICK (kiri atas, biru baja) -->
                        <TextBlock FontFamily="Consolas" FontSize="12.5" FontWeight="Bold" Foreground="#5FA2E8"
                                   LineHeight="15" Margin="8,0,0,10" x:Name="TxtAsciiTop"/>

                        <!-- Blok 2: Reticle cyan + P (merah) + RINT LAN (biru baja) -->
                        <StackPanel Orientation="Horizontal" Margin="138,0,0,14">
                            <TextBlock x:Name="TxtReticle" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold"
                                       Foreground="#22D3EE" LineHeight="15" VerticalAlignment="Center" Margin="0,0,22,0"
                                       TextAlignment="Center"/>
                            <TextBlock x:Name="TxtAsciiRed" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold"
                                       Foreground="#F43F5E" LineHeight="15" Margin="0,0,8,0"/>
                            <TextBlock x:Name="TxtAsciiBlue" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold"
                                       Foreground="#5FA2E8" LineHeight="15"/>
                        </StackPanel>

                        <!-- Tagline hijau terang -->
                        <StackPanel Margin="154,2,0,0">
                            <TextBlock Text="Direct LAN &amp; LPR Network Print Utility"
                                       FontFamily="Consolas" FontSize="13.5" FontWeight="Bold" Foreground="#A3E635"/>
                            <TextBlock Text="Cetak langsung ke printer jaringan tanpa kabel USB"
                                       FontFamily="Consolas" FontSize="12" Foreground="#84CC16" Margin="0,2,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Grid>

                <!-- Terminal Boot Readout (format =[ ... ] seperti gambar 2) -->
                <Border Grid.Row="2" Background="#07121D" BorderBrush="#183148" BorderThickness="1" CornerRadius="8" Padding="14,10" Margin="0,6,0,10">
                    <StackPanel>
                        <TextBlock x:Name="TxtBootHeader" FontFamily="Consolas" FontSize="11.5" Foreground="#EAB308"
                                   Text="       =[ quick-print-lan v2.0-desktop  |  Windows 10 &amp; 11             ]"/>
                        <TextBlock x:Name="TxtBootNet" FontFamily="Consolas" FontSize="11.5" Foreground="#CBD5E1" Margin="0,3,0,0"
                                   Text="+ -- --=[ network: mendeteksi jaringan lokal...                        ]"/>
                        <TextBlock x:Name="TxtBootStep" FontFamily="Consolas" FontSize="11.5" Foreground="#38BDF8" Margin="0,3,0,0"
                                   Text="+ -- --=[ status : menginisialisasi modul pemindai printer...          ]"/>
                    </StackPanel>
                </Border>

                <!-- Progress Bar halus di bawah -->
                <Grid Grid.Row="3">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>
                    <Border Grid.Column="0" Height="7" CornerRadius="4" Background="#12263A" VerticalAlignment="Center" Margin="0,0,12,0">
                        <Border x:Name="BarSplashFill" Height="7" CornerRadius="4" HorizontalAlignment="Left" Width="40">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                    <GradientStop Color="#0EA5E9" Offset="0"/>
                                    <GradientStop Color="#22D3EE" Offset="0.6"/>
                                    <GradientStop Color="#84CC16" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                        </Border>
                    </Border>
                    <TextBlock x:Name="TxtSplashPct" Grid.Column="1" Text="15%" FontFamily="Consolas" FontSize="11.5"
                               FontWeight="Bold" Foreground="#38BDF8" VerticalAlignment="Center" Width="42" TextAlignment="Right"/>
                </Grid>
            </Grid>
        </Grid>
    </Border>
</Window>
'@

# ----------------------------------------------------------------------------
# XAML: MAIN WINDOW MODERN WPF (DPI-SAFE, DARK & LIGHT THEME)
# ----------------------------------------------------------------------------
$MAIN_XAML = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Quick Print LAN - Printer Jaringan Kantor"
        Width="1040" Height="700"
        MinWidth="900" MinHeight="610"
        WindowStartupLocation="CenterScreen"
        AllowDrop="True"
        FontFamily="Segoe UI"
        Background="{DynamicResource WindowBg}"
        Foreground="{DynamicResource TextPrimary}">
    <Window.Resources>
        <!-- Default Dark Theme Brushes (seirama dengan splash screen) -->
        <SolidColorBrush x:Key="WindowBg" Color="#0B131E"/>
        <SolidColorBrush x:Key="HeaderBg" Color="#0E1D2F"/>
        <SolidColorBrush x:Key="HeaderBorder" Color="#1C3550"/>
        <SolidColorBrush x:Key="CardBg" Color="#121F2F"/>
        <SolidColorBrush x:Key="CardBorder" Color="#20354C"/>
        <SolidColorBrush x:Key="InputBg" Color="#0C1622"/>
        <SolidColorBrush x:Key="InputBorder" Color="#2A4461"/>
        <SolidColorBrush x:Key="TextPrimary" Color="#F1F5F9"/>
        <SolidColorBrush x:Key="TextMuted" Color="#94A3B8"/>
        <SolidColorBrush x:Key="SectionTitle" Color="#38BDF8"/>
        <SolidColorBrush x:Key="GridHeaderBg" Color="#0E1A28"/>
        <SolidColorBrush x:Key="GridLine" Color="#1B2E42"/>
        <SolidColorBrush x:Key="RowBg" Color="#121F2F"/>
        <SolidColorBrush x:Key="RowAltBg" Color="#152436"/>
        <SolidColorBrush x:Key="RowHoverBg" Color="#1B3148"/>
        <SolidColorBrush x:Key="RowSelBg" Color="#164E63"/>
        <SolidColorBrush x:Key="RowSelText" Color="#FFFFFF"/>
        <SolidColorBrush x:Key="BtnNeutralBg" Color="#1A2C40"/>
        <SolidColorBrush x:Key="BtnNeutralHover" Color="#233A54"/>
        <SolidColorBrush x:Key="BtnNeutralBorder" Color="#2E4A68"/>
        <SolidColorBrush x:Key="BtnPrimaryBg" Color="#0E7490"/>
        <SolidColorBrush x:Key="BtnPrimaryHover" Color="#0891B2"/>
        <SolidColorBrush x:Key="BtnGreenBg" Color="#15803D"/>
        <SolidColorBrush x:Key="BtnGreenHover" Color="#16A34A"/>
        <SolidColorBrush x:Key="BtnDisabledBg" Color="#1E293B"/>
        <SolidColorBrush x:Key="BtnDisabledText" Color="#64748B"/>
        <SolidColorBrush x:Key="DangerBg" Color="#3B1218"/>
        <SolidColorBrush x:Key="DangerHover" Color="#531A22"/>
        <SolidColorBrush x:Key="DangerBorder" Color="#7F1D1D"/>
        <SolidColorBrush x:Key="DangerText" Color="#FCA5A5"/>
        <SolidColorBrush x:Key="StatusBarBg" Color="#09111B"/>

        <!-- Style Tombol Modern -->
        <Style x:Key="BaseBtn" TargetType="Button">
            <Setter Property="FontFamily" Value="Segoe UI"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Padding" Value="15,8"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd"
                                Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="7"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Background" Value="{DynamicResource BtnDisabledBg}"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="{DynamicResource CardBorder}"/>
                                <Setter Property="Foreground" Value="{DynamicResource BtnDisabledText}"/>
                                <Setter Property="Cursor" Value="Arrow"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="NeutralBtn" TargetType="Button" BasedOn="{StaticResource BaseBtn}">
            <Setter Property="Background" Value="{DynamicResource BtnNeutralBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BtnNeutralBorder}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="{DynamicResource BtnNeutralHover}"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style x:Key="HeaderGhostBtn" TargetType="Button" BasedOn="{StaticResource BaseBtn}">
            <Setter Property="Background" Value="#142940"/>
            <Setter Property="BorderBrush" Value="#2D4F73"/>
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Padding" Value="13,7"/>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="#1D3A59"/>
                    <Setter Property="Foreground" Value="#FFFFFF"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style x:Key="PrimaryBtn" TargetType="Button" BasedOn="{StaticResource BaseBtn}">
            <Setter Property="Background" Value="{DynamicResource BtnPrimaryBg}"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="{DynamicResource BtnPrimaryHover}"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style x:Key="GreenBtn" TargetType="Button" BasedOn="{StaticResource BaseBtn}">
            <Setter Property="Background" Value="{DynamicResource BtnGreenBg}"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="{DynamicResource BtnGreenHover}"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style x:Key="DangerBtn" TargetType="Button" BasedOn="{StaticResource BaseBtn}">
            <Setter Property="Background" Value="{DynamicResource DangerBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource DangerBorder}"/>
            <Setter Property="Foreground" Value="{DynamicResource DangerText}"/>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="{DynamicResource DangerHover}"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <!-- Style TextBox Modern -->
        <Style x:Key="ModernTextBox" TargetType="TextBox">
            <Setter Property="Background" Value="{DynamicResource InputBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="CaretBrush" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource InputBorder}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TextBox">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6">
                            <ScrollViewer x:Name="PART_ContentHost" Margin="2,0"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="bd" Property="BorderBrush" Value="#38BDF8"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Style ComboBox Dark/Light Safe -->
        <Style x:Key="ModernCombo" TargetType="ComboBox">
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="Background" Value="{DynamicResource InputBg}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource InputBorder}"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Height" Value="34"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleButton" Focusable="False"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}"
                                          ClickMode="Press">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="bd" Background="{DynamicResource InputBg}"
                                                BorderBrush="{DynamicResource InputBorder}" BorderThickness="1" CornerRadius="6">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="30"/>
                                                </Grid.ColumnDefinitions>
                                                <Path Grid.Column="1" Data="M 0 0 L 5 5 L 10 0 Z" Fill="{DynamicResource TextMuted}"
                                                      HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="bd" Property="BorderBrush" Value="#38BDF8"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False"
                                              Content="{TemplateBinding SelectionBoxItem}"
                                              ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                              Margin="11,0,32,0" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                                   AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Border MinWidth="{TemplateBinding ActualWidth}" MaxHeight="240" Margin="0,4,0,0"
                                        Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource InputBorder}"
                                        BorderThickness="1" CornerRadius="6" Padding="2">
                                    <ScrollViewer SnapsToDevicePixels="True">
                                        <StackPanel IsItemsHost="True"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Setter Property="ItemContainerStyle">
                <Setter.Value>
                    <Style TargetType="ComboBoxItem">
                        <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                        <Setter Property="Background" Value="Transparent"/>
                        <Setter Property="Padding" Value="10,7"/>
                        <Setter Property="Template">
                            <Setter.Value>
                                <ControlTemplate TargetType="ComboBoxItem">
                                    <Border x:Name="ibd" Background="{TemplateBinding Background}" CornerRadius="4" Padding="{TemplateBinding Padding}">
                                        <ContentPresenter/>
                                    </Border>
                                    <ControlTemplate.Triggers>
                                        <Trigger Property="IsHighlighted" Value="True">
                                            <Setter TargetName="ibd" Property="Background" Value="{DynamicResource RowHoverBg}"/>
                                        </Trigger>
                                        <Trigger Property="IsSelected" Value="True">
                                            <Setter TargetName="ibd" Property="Background" Value="{DynamicResource RowSelBg}"/>
                                            <Setter Property="Foreground" Value="{DynamicResource RowSelText}"/>
                                        </Trigger>
                                    </ControlTemplate.Triggers>
                                </ControlTemplate>
                            </Setter.Value>
                        </Setter>
                    </Style>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Style CheckBox Modern (Dark/Light Safe) -->
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="box" Width="16" Height="16" CornerRadius="4"
                                    Background="{DynamicResource InputBg}" BorderBrush="{DynamicResource InputBorder}" BorderThickness="1.2"
                                    Margin="0,0,7,0" VerticalAlignment="Center">
                                <Path x:Name="chk" Data="M 3,8 L 6.5,11.5 L 13,4.5" Stroke="#FFFFFF" StrokeThickness="2"
                                      StrokeStartLineCap="Round" StrokeEndLineCap="Round" Visibility="Collapsed"/>
                            </Border>
                            <ContentPresenter VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="box" Property="Background" Value="#0E7490"/>
                                <Setter TargetName="box" Property="BorderBrush" Value="#22D3EE"/>
                                <Setter TargetName="chk" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="box" Property="BorderBrush" Value="#38BDF8"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Style ScrollBar Minimalist (Dark/Light Safe) -->
        <Style TargetType="ScrollBar">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Width" Value="10"/>
            <Setter Property="MinWidth" Value="10"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ScrollBar">
                        <Border Background="{DynamicResource GridHeaderBg}" CornerRadius="5" Margin="2">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb>
                                        <Thumb.Template>
                                            <ControlTemplate TargetType="Thumb">
                                                <Border x:Name="tb" Background="{DynamicResource InputBorder}" CornerRadius="4" Margin="1"/>
                                                <ControlTemplate.Triggers>
                                                    <Trigger Property="IsMouseOver" Value="True">
                                                        <Setter TargetName="tb" Property="Background" Value="#38BDF8"/>
                                                    </Trigger>
                                                </ControlTemplate.Triggers>
                                            </ControlTemplate>
                                        </Thumb.Template>
                                    </Thumb>
                                </Track.Thumb>
                            </Track>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Style DataGrid Modern -->
        <Style x:Key="ModernGrid" TargetType="DataGrid">
            <Setter Property="Background" Value="{DynamicResource RowBg}"/>
            <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource CardBorder}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="RowBackground" Value="{DynamicResource RowBg}"/>
            <Setter Property="AlternatingRowBackground" Value="{DynamicResource RowAltBg}"/>
            <Setter Property="HorizontalGridLinesBrush" Value="{DynamicResource GridLine}"/>
            <Setter Property="VerticalGridLinesBrush" Value="Transparent"/>
            <Setter Property="GridLinesVisibility" Value="Horizontal"/>
            <Setter Property="HeadersVisibility" Value="Column"/>
            <Setter Property="AutoGenerateColumns" Value="False"/>
            <Setter Property="IsReadOnly" Value="True"/>
            <Setter Property="SelectionMode" Value="Single"/>
            <Setter Property="SelectionUnit" Value="FullRow"/>
            <Setter Property="CanUserAddRows" Value="False"/>
            <Setter Property="CanUserDeleteRows" Value="False"/>
            <Setter Property="CanUserResizeRows" Value="False"/>
            <Setter Property="RowHeight" Value="38"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="ColumnHeaderStyle">
                <Setter.Value>
                    <Style TargetType="DataGridColumnHeader">
                        <Setter Property="Background" Value="{DynamicResource GridHeaderBg}"/>
                        <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
                        <Setter Property="FontWeight" Value="SemiBold"/>
                        <Setter Property="FontSize" Value="12"/>
                        <Setter Property="Padding" Value="12,9"/>
                        <Setter Property="BorderBrush" Value="{DynamicResource GridLine}"/>
                        <Setter Property="BorderThickness" Value="0,0,0,1"/>
                    </Style>
                </Setter.Value>
            </Setter>
            <Setter Property="RowStyle">
                <Setter.Value>
                    <Style TargetType="DataGridRow">
                        <Setter Property="BorderThickness" Value="0"/>
                        <Style.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter Property="Background" Value="{DynamicResource RowHoverBg}"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter Property="Background" Value="{DynamicResource RowSelBg}"/>
                                <Setter Property="Foreground" Value="{DynamicResource RowSelText}"/>
                            </Trigger>
                        </Style.Triggers>
                    </Style>
                </Setter.Value>
            </Setter>
            <Setter Property="CellStyle">
                <Setter.Value>
                    <Style TargetType="DataGridCell">
                        <Setter Property="BorderThickness" Value="0"/>
                        <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
                        <Setter Property="Padding" Value="12,0"/>
                        <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                        <Setter Property="Template">
                            <Setter.Value>
                                <ControlTemplate TargetType="DataGridCell">
                                    <Border Padding="{TemplateBinding Padding}" Background="Transparent">
                                        <ContentPresenter VerticalAlignment="Center"/>
                                    </Border>
                                </ControlTemplate>
                            </Setter.Value>
                        </Setter>
                        <Style.Triggers>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                                <Setter Property="Background" Value="Transparent"/>
                            </Trigger>
                        </Style.Triggers>
                    </Style>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- 1. HEADER BAR -->
        <Border Grid.Row="0" Background="{DynamicResource HeaderBg}" BorderBrush="{DynamicResource HeaderBorder}" BorderThickness="0,0,0,1" Padding="20,14">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <StackPanel Grid.Column="0" VerticalAlignment="Center">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Width="9" Height="9" CornerRadius="5" Background="#22D3EE" Margin="0,1,9,0" VerticalAlignment="Center"/>
                        <TextBlock Text="Quick Print LAN" FontSize="19" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                        <Border Background="#16324B" BorderBrush="#2A5478" BorderThickness="1" CornerRadius="4" Padding="6,1" Margin="10,2,0,0" VerticalAlignment="Center">
                            <TextBlock Text="v2.0" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#38BDF8"/>
                        </Border>
                    </StackPanel>
                    <TextBlock x:Name="TxtNetInfo" Text="Memeriksa jaringan aktif..." FontSize="12" Foreground="#B9D0E5" Margin="18,4,0,0"/>
                </StackPanel>

                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnTheme" Content="Mode Terang" Style="{StaticResource HeaderGhostBtn}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnAddManual" Content="+ Tambah Manual" Style="{StaticResource HeaderGhostBtn}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnScan" Content="Scan Ulang (F5)" Style="{StaticResource PrimaryBtn}"/>
                </StackPanel>
            </Grid>
        </Border>

        <!-- 2. STEP 1 CARD: DAFTAR PRINTER JARINGAN -->
        <Border Grid.Row="1" Margin="18,16,18,12" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="16,14">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- Toolbar Step 1 -->
                <Grid Grid.Row="0" Margin="0,0,0,12">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="220"/>
                    </Grid.ColumnDefinitions>

                    <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                        <TextBlock Text="1. Pilih Printer Tujuan di Jaringan" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" VerticalAlignment="Center"/>
                        <TextBlock x:Name="TxtPrinterSummary" Text="" FontSize="12" Foreground="{DynamicResource TextMuted}" Margin="10,1,0,0" VerticalAlignment="Center"/>
                    </StackPanel>

                    <CheckBox x:Name="ChkSmb" Grid.Column="1" Content="Sertakan PC SMB saja (445)"
                              Foreground="{DynamicResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="0,0,16,0" Cursor="Hand"/>

                    <Grid Grid.Column="2">
                        <TextBox x:Name="TxtFilter" Style="{StaticResource ModernTextBox}" Padding="10,6,26,6"/>
                        <TextBlock x:Name="TxtFilterPlaceholder" Text="Cari nama / PC / IP..." IsHitTestVisible="False"
                                   Foreground="{DynamicResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="12,0,0,0"/>
                    </Grid>
                </Grid>

                <!-- DataGrid + Empty/Loading Overlay -->
                <Grid Grid.Row="1">
                    <DataGrid x:Name="GridPrinters" Style="{StaticResource ModernGrid}">
                        <DataGrid.Resources>
                            <SolidColorBrush x:Key="{x:Static SystemColors.InactiveSelectionHighlightBrushKey}" Color="#164E63"/>
                            <SolidColorBrush x:Key="{x:Static SystemColors.InactiveSelectionHighlightTextBrushKey}" Color="#FFFFFF"/>
                            <SolidColorBrush x:Key="{x:Static SystemColors.HighlightBrushKey}" Color="#164E63"/>
                            <SolidColorBrush x:Key="{x:Static SystemColors.HighlightTextBrushKey}" Color="#FFFFFF"/>
                        </DataGrid.Resources>
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Nama Printer / Share" Binding="{Binding DisplayName}" Width="2.0*">
                                <DataGridTextColumn.ElementStyle>
                                    <Style TargetType="TextBlock">
                                        <Setter Property="FontWeight" Value="SemiBold"/>
                                        <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
                                        <Setter Property="ToolTip" Value="{Binding DisplayName}"/>
                                    </Style>
                                </DataGridTextColumn.ElementStyle>
                            </DataGridTextColumn>
                            <DataGridTextColumn Header="Jalur Koneksi" Binding="{Binding RouteLabel}" Width="1.15*">
                                <DataGridTextColumn.ElementStyle>
                                    <Style TargetType="TextBlock">
                                        <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
                                    </Style>
                                </DataGridTextColumn.ElementStyle>
                            </DataGridTextColumn>
                            <DataGridTextColumn Header="PC / Alamat IP" Binding="{Binding HostDisp}" Width="1.95*">
                                <DataGridTextColumn.ElementStyle>
                                    <Style TargetType="TextBlock">
                                        <Setter Property="FontFamily" Value="Consolas"/>
                                        <Setter Property="FontSize" Value="12"/>
                                        <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
                                        <Setter Property="ToolTip" Value="{Binding HostDisp}"/>
                                    </Style>
                                </DataGridTextColumn.ElementStyle>
                            </DataGridTextColumn>
                            <DataGridTextColumn Header="Driver Lokal" Binding="{Binding DriverText}" Width="1.35*">
                                <DataGridTextColumn.ElementStyle>
                                    <Style TargetType="TextBlock">
                                        <Setter Property="TextTrimming" Value="CharacterEllipsis"/>
                                        <Setter Property="ToolTip" Value="{Binding DriverText}"/>
                                    </Style>
                                </DataGridTextColumn.ElementStyle>
                            </DataGridTextColumn>
                            <DataGridTemplateColumn Header="Status" Width="1.15*">
                                <DataGridTemplateColumn.CellTemplate>
                                    <DataTemplate>
                                        <Border Background="{Binding BadgeBg}" BorderBrush="{Binding BadgeBorder}"
                                                BorderThickness="1" CornerRadius="11" Padding="9,3" HorizontalAlignment="Left">
                                            <TextBlock Text="{Binding StatusText}" Foreground="{Binding BadgeFg}"
                                                       FontSize="11.5" FontWeight="SemiBold"/>
                                        </Border>
                                    </DataTemplate>
                                </DataGridTemplateColumn.CellTemplate>
                            </DataGridTemplateColumn>
                        </DataGrid.Columns>
                    </DataGrid>

                    <!-- Overlay Empty / Loading State -->
                    <Border x:Name="OverlayEmpty" Background="{DynamicResource RowBg}" Opacity="0.96" Visibility="Collapsed" Margin="1,34,1,1">
                        <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" MaxWidth="580">
                            <TextBlock x:Name="TxtEmptyTitle" Text="Memindai printer di jaringan..." FontSize="14.5" FontWeight="SemiBold"
                                       Foreground="{DynamicResource TextPrimary}" TextAlignment="Center"/>
                            <TextBlock x:Name="TxtEmptySub" Text="Harap tunggu beberapa detik." FontSize="12"
                                       Foreground="{DynamicResource TextMuted}" TextAlignment="Center" TextWrapping="Wrap" Margin="0,6,0,0"/>
                        </StackPanel>
                    </Border>
                </Grid>

                <!-- Baris Driver (Grid Auto / * / Auto -> TIDAK MUNGKIN OVERLAP!) -->
                <Grid Grid.Row="2" Margin="0,12,0,0">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>

                    <TextBlock Grid.Column="0" Text="Driver untuk printer terpilih:" VerticalAlignment="Center"
                               FontSize="12.5" FontWeight="SemiBold" Foreground="{DynamicResource TextPrimary}" Margin="0,0,12,0"/>
                    <ComboBox x:Name="CmbDriver" Grid.Column="1" Style="{StaticResource ModernCombo}" Margin="0,0,10,0"/>
                    <Button x:Name="BtnInstallDrv" Grid.Column="2" Content="Install Driver..." Style="{StaticResource NeutralBtn}" Padding="14,7"/>
                </Grid>
            </Grid>
        </Border>

        <!-- 3. STEP 2 CARD: PILIH DOKUMEN (OPSIONAL) -->
        <Border Grid.Row="2" Margin="18,0,18,12" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="16,13">
            <StackPanel>
                <TextBlock Text="2. Dokumen untuk Cetak Cepat (Opsional - Bisa Drag &amp; Drop File ke Jendela Ini)"
                           FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" Margin="0,0,0,9"/>
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>

                    <Grid Grid.Column="0" Margin="0,0,10,0">
                        <TextBox x:Name="TxtFile" Style="{StaticResource ModernTextBox}" AllowDrop="True"/>
                        <TextBlock x:Name="TxtFilePlaceholder" Text="Seret file PDF / Word / Excel / Gambar ke sini, atau klik Pilih File..."
                                   IsHitTestVisible="False" Foreground="{DynamicResource TextMuted}" FontSize="12"
                                   VerticalAlignment="Center" Margin="12,0,0,0"/>
                    </Grid>
                    <Button x:Name="BtnBrowse" Grid.Column="1" Content="Pilih File..." Style="{StaticResource NeutralBtn}" Padding="15,7" Margin="0,0,8,0"/>
                    <Button x:Name="BtnClearFile" Grid.Column="2" Content="Bersihkan" Style="{StaticResource NeutralBtn}" Padding="13,7"/>
                </Grid>
                <TextBlock Text="Tips: Jika ingin mengatur halaman tertentu atau ukuran kertas (A4/F4/A3), cukup klik 'Pasang Printer ke Windows' lalu cetak normal lewat Ctrl+P."
                           FontSize="11.5" Foreground="{DynamicResource TextMuted}" Margin="2,8,0,0" TextWrapping="Wrap"/>
            </StackPanel>
        </Border>

        <!-- 4. ACTION BAR BAWAH -->
        <Grid Grid.Row="3" Margin="18,0,18,14">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>

            <StackPanel Grid.Column="0" Orientation="Horizontal">
                <Button x:Name="BtnQueue" Content="Buka Antrean &amp; Setting" Style="{StaticResource NeutralBtn}" Height="40" Margin="0,0,10,0"/>
                <Button x:Name="BtnRemove" Content="Hapus Printer" Style="{StaticResource DangerBtn}" Height="40" IsEnabled="False"/>
            </StackPanel>

            <StackPanel Grid.Column="2" Orientation="Horizontal">
                <Button x:Name="BtnInstallOnly" Content="Pasang Printer ke Windows" Style="{StaticResource PrimaryBtn}" Height="40" Padding="18,0" Margin="0,0,10,0" IsEnabled="False"/>
                <Button x:Name="BtnPrintNow" Content="Pasang &amp; Langsung Print" Style="{StaticResource GreenBtn}" Height="40" Padding="20,0" IsEnabled="False"/>
            </StackPanel>
        </Grid>

        <!-- 5. STATUS BAR -->
        <Border Grid.Row="4" Background="{DynamicResource StatusBarBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="0,1,0,0" Padding="18,7">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <Ellipse x:Name="DotStatus" Grid.Column="0" Width="8" Height="8" Fill="#38BDF8" VerticalAlignment="Center" Margin="0,0,9,0"/>
                <TextBlock x:Name="TxtStatus" Grid.Column="1" Text="Siap memindai printer di jaringan..." FontSize="12"
                           Foreground="{DynamicResource TextMuted}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                <ProgressBar x:Name="PrgMain" Grid.Column="2" Width="150" Height="8" IsIndeterminate="True" Visibility="Collapsed"
                             Foreground="#22D3EE" Background="#16293D" BorderThickness="0" VerticalAlignment="Center" Margin="12,0,0,0"/>
            </Grid>
        </Border>
    </Grid>
</Window>
'@

# ----------------------------------------------------------------------------
# DIALOG WPF: TAMBAH MANUAL & INSTALL DRIVER (SEIRAMA TEMA)
# ----------------------------------------------------------------------------
function Show-ManualAddDialogWpf {
    param($OwnerWin, [bool]$IsDark)
    $bg = if ($IsDark) { '#0E1A28' } else { '#F8FAFC' }
    $fg = if ($IsDark) { '#F1F5F9' } else { '#0F172A' }
    $muted = if ($IsDark) { '#94A3B8' } else { '#475569' }
    $inpBg = if ($IsDark) { '#09121C' } else { '#FFFFFF' }
    $bdr = if ($IsDark) { '#2A4461' } else { '#CBD5E1' }

    [xml]$dx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Tambah Printer Jaringan Manual"
        Width="490" Height="340"
        WindowStartupLocation="CenterOwner" ResizeMode="NoResize"
        FontFamily="Segoe UI" Background="$bg" Foreground="$fg">
    <Grid Margin="22,18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0" Margin="0,0,0,12">
            <TextBlock Text="Jenis Koneksi" FontSize="12" FontWeight="SemiBold" Foreground="$muted" Margin="0,0,0,5"/>
            <ComboBox x:Name="CmbMMode" Height="32" FontSize="12.5" SelectedIndex="0">
                <ComboBoxItem Content="PC Share via LPR (Port 515 - Anti 0x0000011b)"/>
                <ComboBoxItem Content="Printer LAN / Wi-Fi Langsung (Port 9100 / IPP)"/>
                <ComboBoxItem Content="PC Windows Share SMB (Port 445)"/>
            </ComboBox>
        </StackPanel>

        <StackPanel Grid.Row="1" Margin="0,0,0,12">
            <TextBlock Text="Alamat IP atau Nama PC (contoh: 10.100.0.204 atau DESKTOP-A36IM8A)" FontSize="12" FontWeight="SemiBold" Foreground="$muted" Margin="0,0,0,5"/>
            <TextBox x:Name="TxtMIp" Height="32" Padding="8,5" FontSize="12.5" Background="$inpBg" Foreground="$fg" CaretBrush="$fg" BorderBrush="$bdr"/>
        </StackPanel>

        <StackPanel Grid.Row="2" Margin="0,0,0,12">
            <TextBlock Text="Nama Share / Queue Printer (wajib untuk LPR 515 &amp; SMB)" FontSize="12" FontWeight="SemiBold" Foreground="$muted" Margin="0,0,0,5"/>
            <TextBox x:Name="TxtMQ" Height="32" Padding="8,5" FontSize="12.5" Background="$inpBg" Foreground="$fg" CaretBrush="$fg" BorderBrush="$bdr"/>
        </StackPanel>

        <StackPanel Grid.Row="4" Orientation="Horizontal" HorizontalAlignment="Right">
            <Button x:Name="BtnMCancel" Content="Batal" IsCancel="True" Width="90" Height="34" Margin="0,0,10,0" Cursor="Hand"/>
            <Button x:Name="BtnMOk" Content="Tambahkan" IsDefault="True" Width="115" Height="34" Background="#0E7490" Foreground="#FFFFFF" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand"/>
        </StackPanel>
    </Grid>
</Window>
"@
    $dlg = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $dx))
    $dlg.Owner = $OwnerWin
    $cmb = $dlg.FindName('CmbMMode')
    $tIp = $dlg.FindName('TxtMIp')
    $tQ  = $dlg.FindName('TxtMQ')
    $bOk = $dlg.FindName('BtnMOk')

    $cmb.Add_SelectionChanged({
        $isLan = ($cmb.SelectedIndex -eq 1)
        $tQ.IsEnabled = -not $isLan
        if ($isLan) { $tQ.Text = '' }
    })

    $script:dlgManualRes = $null
    $bOk.Add_Click({
        $addr = $tIp.Text.Trim()
        $q = $tQ.Text.Trim()
        if (-not $addr) {
            [System.Windows.MessageBox]::Show($dlg, 'Alamat IP atau nama PC wajib diisi.', 'Input Belum Lengkap', 'OK', 'Warning') | Out-Null
            return
        }
        $idx = $cmb.SelectedIndex
        if (($idx -eq 0 -or $idx -eq 2) -and -not $q) {
            [System.Windows.MessageBox]::Show($dlg, 'Nama Share / Queue printer wajib diisi untuk mode LPR / SMB.', 'Input Belum Lengkap', 'OK', 'Warning') | Out-Null
            return
        }
        $mode = if ($idx -eq 0) { 'LPR' } elseif ($idx -eq 1) { 'LAN' } else { 'SMB' }
        $rLbl = if ($idx -eq 0) { 'PC LPR (Port 515)' } elseif ($idx -eq 1) { 'LAN/Wi-Fi (9100/IPP)' } else { 'PC SMB (Port 445)' }
        $disp = if ($q) { $q } else { "Printer LAN $addr" }
        $script:dlgManualRes = [PSCustomObject]@{
            Mode         = $mode
            DisplayName  = $disp
            RouteLabel   = $rLbl
            IP           = $addr
            Host         = $addr
            Queue        = $q
            RemoteDriver = $disp
            HasIPP       = ($mode -eq 'LAN')
            Has9100      = ($mode -eq 'LAN')
        }
        $dlg.DialogResult = $true
        $dlg.Close()
    })

    if ($dlg.ShowDialog() -eq $true) { return $script:dlgManualRes }
    return $null
}

function Show-InstallDriverDialogWpf {
    param($OwnerWin, [string]$HintName, [bool]$IsDark)
    $bg = if ($IsDark) { '#0E1A28' } else { '#F8FAFC' }
    $fg = if ($IsDark) { '#F1F5F9' } else { '#0F172A' }
    $muted = if ($IsDark) { '#94A3B8' } else { '#475569' }
    $safeHint = [System.Security.SecurityElement]::Escape($(if ($HintName) { $HintName } else { '(Umum)' }))

    [xml]$dx = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Install Driver Printer Lokal"
        Width="490" Height="270"
        WindowStartupLocation="CenterOwner" ResizeMode="NoResize"
        FontFamily="Segoe UI" Background="$bg" Foreground="$fg">
    <Grid Margin="22,18">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0" Margin="0,0,0,14">
            <TextBlock Text="Target printer: $safeHint" FontSize="13" FontWeight="SemiBold" Foreground="$fg"/>
            <TextBlock Text="Pilih metode instalasi driver di laptop/PC ini:" FontSize="12" Foreground="$muted" Margin="0,3,0,0"/>
        </StackPanel>

        <Button x:Name="BtnDrvFile" Grid.Row="1" Content="1. Pilih File Installer Driver (.exe / .msi / .inf)..."
                Height="38" Background="#0E7490" Foreground="#FFFFFF" FontWeight="SemiBold" BorderThickness="0" Cursor="Hand" Margin="0,0,0,10"/>
        <Button x:Name="BtnDrvWinUp" Grid.Row="2" Content="2. Buka Wizard Driver Windows Update (Add Printer Driver)"
                Height="38" Cursor="Hand"/>
        <Button x:Name="BtnDrvClose" Grid.Row="4" Content="Tutup" IsCancel="True" Width="90" Height="32" HorizontalAlignment="Right" Cursor="Hand"/>
    </Grid>
</Window>
"@
    $dlg = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $dx))
    $dlg.Owner = $OwnerWin
    $bFile  = $dlg.FindName('BtnDrvFile')
    $bWinUp = $dlg.FindName('BtnDrvWinUp')

    $bFile.Add_Click({
        $ofd = New-Object Microsoft.Win32.OpenFileDialog
        $ofd.Title = 'Pilih Installer Driver (.exe / .msi) atau File .inf'
        $ofd.Filter = 'Driver Printer (*.exe;*.msi;*.inf)|*.exe;*.msi;*.inf|Semua File (*.*)|*.*'
        if ($ofd.ShowDialog($dlg) -eq $true) {
            $fp = $ofd.FileName
            $ext = [IO.Path]::GetExtension($fp).ToLower()
            try {
                if ($ext -eq '.exe') {
                    Start-Process -FilePath $fp -Wait
                } elseif ($ext -eq '.msi') {
                    Start-Process -FilePath 'msiexec.exe' -ArgumentList ('/i "' + $fp + '"') -Wait
                } elseif ($ext -eq '.inf') {
                    & pnputil.exe /add-driver $fp /install | Out-Null
                    $rawInf = [IO.File]::ReadAllText($fp)
                    $addedAny = $false
                    foreach ($m in [regex]::Matches($rawInf, '(?m)^\s*"([^"]{3,80})"\s*=')) {
                        $mdl = $m.Groups[1].Value.Trim()
                        if ($mdl -notmatch '^(ClassName|Provider|Mfg|DiskId|Std)$') {
                            try {
                                Add-PrinterDriver -Name $mdl -InfPath $fp -ErrorAction Stop
                                $addedAny = $true
                                break
                            } catch {}
                        }
                    }
                    if (-not $addedAny) {
                        Start-Process -FilePath 'rundll32.exe' -ArgumentList 'printui.dll,PrintUIEntry /id' -Wait
                    }
                }
                [System.Windows.MessageBox]::Show($dlg, 'Proses instalasi driver selesai. Daftar driver lokal akan diperbarui otomatis.', 'Selesai', 'OK', 'Information') | Out-Null
                $dlg.DialogResult = $true
                $dlg.Close()
            } catch {
                [System.Windows.MessageBox]::Show($dlg, "Gagal menjalankan installer driver: $($_.Exception.Message)", 'Error', 'OK', 'Error') | Out-Null
            }
        }
    })

    $bWinUp.Add_Click({
        Start-Process -FilePath 'rundll32.exe' -ArgumentList 'printui.dll,PrintUIEntry /id' -Wait
        $dlg.DialogResult = $true
        $dlg.Close()
    })

    [void]$dlg.ShowDialog()
}

# ----------------------------------------------------------------------------
# INISIALISASI WPF APPLICATION, SPLASH SCREEN, & MAIN WINDOW
# ----------------------------------------------------------------------------
$app = [System.Windows.Application]::Current
if (-not $app) { $app = New-Object System.Windows.Application }
$app.ShutdownMode = [System.Windows.ShutdownMode]::OnExplicitShutdown

[xml]$splashXml = $SPLASH_XAML
$splashWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $splashXml))

[xml]$mainXml = $MAIN_XAML
$mainWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $mainXml))

# Kontrol Splash Screen
$txtAsciiTop   = $splashWin.FindName('TxtAsciiTop')
$txtReticle    = $splashWin.FindName('TxtReticle')
$txtAsciiRed   = $splashWin.FindName('TxtAsciiRed')
$txtAsciiBlue  = $splashWin.FindName('TxtAsciiBlue')
$txtBootNet    = $splashWin.FindName('TxtBootNet')
$txtBootStep   = $splashWin.FindName('TxtBootStep')
$barSplashFill = $splashWin.FindName('BarSplashFill')
$txtSplashPct  = $splashWin.FindName('TxtSplashPct')
$btnSplashSkip = $splashWin.FindName('BtnSplashSkip')

# ASCII Art bergaya dBBBBBP seperti gambar referensi user
$txtAsciiTop.Text = @"
 dBBBBb  dBP dBP dBP dBBBP  dBP dBP
dBP dBP dBP dBP     dBP    d8P.dBP
dBP dBP dBP dBP dBP dBP    dBBBBP
dBP_dBP dBP_dBP dBP dBP    dBP BB
dBBBBBb dBBBBBP dBP dBBBBP dBP dBP
      ''
"@

$txtAsciiRed.Text = @"
dBBBBb
    dB'
dBBBP'
dBP
dBP
"@

$txtAsciiBlue.Text = @"
dBBBBb  dBP dBBBBb dBBBBBBP   dBP    dBBBBb  dBBBBb
    dB'     dBP dBP   dBP     dBP   dBP dBP dBP dBP
dBBBB'  dBP dBP dBP   dBP     dBP   dBBBBBP dBP dBP
dBP BB  dBP dBP dBP   dBP     dBP   dBP dBP dBP dBP
dBP dB' dBP dBP dBP   dBP     dBBBB dBP dBP dBP dBP
"@

$reticleFrames = @(
    "   .`n   |`n-- o --`n   |`n   '",
    "   .`n   |`n-- + --`n   |`n   '",
    "   .`n   |`n-- * --`n   |`n   '",
    "   .`n   |`n-- o --`n   |`n   '"
)
$txtReticle.Text = $reticleFrames[0]

# Drag splash screen jika ditarik mouse
$splashWin.Add_MouseLeftButtonDown({
    try { $splashWin.DragMove() } catch {}
})

# Kontrol Main Window
$txtNetInfo        = $mainWin.FindName('TxtNetInfo')
$btnTheme          = $mainWin.FindName('BtnTheme')
$btnAddManual      = $mainWin.FindName('BtnAddManual')
$btnScan           = $mainWin.FindName('BtnScan')
$txtPrinterSummary = $mainWin.FindName('TxtPrinterSummary')
$chkSmb            = $mainWin.FindName('ChkSmb')
$txtFilter         = $mainWin.FindName('TxtFilter')
$txtFilterPh       = $mainWin.FindName('TxtFilterPlaceholder')
$gridPrinters      = $mainWin.FindName('GridPrinters')
$overlayEmpty      = $mainWin.FindName('OverlayEmpty')
$txtEmptyTitle     = $mainWin.FindName('TxtEmptyTitle')
$txtEmptySub       = $mainWin.FindName('TxtEmptySub')
$cmbDriver         = $mainWin.FindName('CmbDriver')
$btnInstallDrv     = $mainWin.FindName('BtnInstallDrv')
$txtFile           = $mainWin.FindName('TxtFile')
$txtFilePh         = $mainWin.FindName('TxtFilePlaceholder')
$btnBrowse         = $mainWin.FindName('BtnBrowse')
$btnClearFile      = $mainWin.FindName('BtnClearFile')
$btnQueue          = $mainWin.FindName('BtnQueue')
$btnRemove         = $mainWin.FindName('BtnRemove')
$btnInstallOnly    = $mainWin.FindName('BtnInstallOnly')
$btnPrintNow       = $mainWin.FindName('BtnPrintNow')
$dotStatus         = $mainWin.FindName('DotStatus')
$txtStatus         = $mainWin.FindName('TxtStatus')
$prgMain           = $mainWin.FindName('PrgMain')

# ----------------------------------------------------------------------------
# STATE APLIKASI & TEMA (DARK / LIGHT WORKING TOGGLE)
# ----------------------------------------------------------------------------
$script:isDarkMode      = $true
$script:allDiscovered   = @()
$script:localDrivers    = @()
$script:installedLookup = @()
$script:scanPs          = $null
$script:scanHandle      = $null
$script:scanSync        = [System.Collections.Hashtable]::Synchronized(@{ Status = 'Menginisialisasi pemindai...'; Pct = 10 })
$script:activeNet       = $null
$script:mainShown       = $false
$script:splashStart     = [DateTime]::UtcNow
$script:reticleIdx      = 0

if ($env:QP_DROP -and (Test-Path -LiteralPath $env:QP_DROP -PathType Leaf)) {
    $txtFile.Text = $env:QP_DROP
    $txtFilePh.Visibility = 'Collapsed'
}

function Apply-Theme {
    param([bool]$Dark)
    $script:isDarkMode = $Dark
    $res = $mainWin.Resources
    if ($Dark) {
        $res['WindowBg']         = New-SolidBrush '#0B131E'
        $res['HeaderBg']         = New-SolidBrush '#0E1D2F'
        $res['HeaderBorder']     = New-SolidBrush '#1C3550'
        $res['CardBg']           = New-SolidBrush '#121F2F'
        $res['CardBorder']       = New-SolidBrush '#20354C'
        $res['InputBg']          = New-SolidBrush '#0C1622'
        $res['InputBorder']      = New-SolidBrush '#2A4461'
        $res['TextPrimary']      = New-SolidBrush '#F1F5F9'
        $res['TextMuted']        = New-SolidBrush '#94A3B8'
        $res['SectionTitle']     = New-SolidBrush '#38BDF8'
        $res['GridHeaderBg']     = New-SolidBrush '#0E1A28'
        $res['GridLine']         = New-SolidBrush '#1B2E42'
        $res['RowBg']            = New-SolidBrush '#121F2F'
        $res['RowAltBg']         = New-SolidBrush '#152436'
        $res['RowHoverBg']       = New-SolidBrush '#1B3148'
        $res['RowSelBg']         = New-SolidBrush '#164E63'
        $res['RowSelText']       = New-SolidBrush '#FFFFFF'
        $res['BtnNeutralBg']     = New-SolidBrush '#1A2C40'
        $res['BtnNeutralHover']  = New-SolidBrush '#233A54'
        $res['BtnNeutralBorder'] = New-SolidBrush '#2E4A68'
        $res['BtnDisabledBg']    = New-SolidBrush '#1E293B'
        $res['BtnDisabledText']  = New-SolidBrush '#64748B'
        $res['DangerBg']         = New-SolidBrush '#3B1218'
        $res['DangerHover']      = New-SolidBrush '#531A22'
        $res['DangerBorder']     = New-SolidBrush '#7F1D1D'
        $res['DangerText']       = New-SolidBrush '#FCA5A5'
        $res['StatusBarBg']      = New-SolidBrush '#09111B'
        $btnTheme.Content        = 'Mode Terang'
    } else {
        $res['WindowBg']         = New-SolidBrush '#EEF2F6'
        $res['HeaderBg']         = New-SolidBrush '#1B3B5A'
        $res['HeaderBorder']     = New-SolidBrush '#15304A'
        $res['CardBg']           = New-SolidBrush '#FFFFFF'
        $res['CardBorder']       = New-SolidBrush '#CBD5E1'
        $res['InputBg']          = New-SolidBrush '#FFFFFF'
        $res['InputBorder']      = New-SolidBrush '#94A3B8'
        $res['TextPrimary']      = New-SolidBrush '#0F172A'
        $res['TextMuted']        = New-SolidBrush '#475569'
        $res['SectionTitle']     = New-SolidBrush '#1B3B5A'
        $res['GridHeaderBg']     = New-SolidBrush '#F8FAFC'
        $res['GridLine']         = New-SolidBrush '#E2E8F0'
        $res['RowBg']            = New-SolidBrush '#FFFFFF'
        $res['RowAltBg']         = New-SolidBrush '#F8FAFC'
        $res['RowHoverBg']       = New-SolidBrush '#E0F2FE'
        $res['RowSelBg']         = New-SolidBrush '#0E7490'
        $res['RowSelText']       = New-SolidBrush '#FFFFFF'
        $res['BtnNeutralBg']     = New-SolidBrush '#F1F5F9'
        $res['BtnNeutralHover']  = New-SolidBrush '#E2E8F0'
        $res['BtnNeutralBorder'] = New-SolidBrush '#CBD5E1'
        $res['BtnDisabledBg']    = New-SolidBrush '#E2E8F0'
        $res['BtnDisabledText']  = New-SolidBrush '#94A3B8'
        $res['DangerBg']         = New-SolidBrush '#FEF2F2'
        $res['DangerHover']      = New-SolidBrush '#FEE2E2'
        $res['DangerBorder']     = New-SolidBrush '#FECACA'
        $res['DangerText']       = New-SolidBrush '#B91C1C'
        $res['StatusBarBg']      = New-SolidBrush '#FFFFFF'
        $btnTheme.Content        = 'Mode Gelap'
    }
    if ($script:allDiscovered.Count -gt 0 -or $script:installedLookup.Count -gt 0) {
        Render-PrinterList
    }
}

function Set-MainStatus {
    param([string]$Text, [string]$Kind = 'Info')
    $txtStatus.Text = $Text
    switch ($Kind) {
        'Ok'    { $dotStatus.Fill = New-SolidBrush '#22C55E' }
        'Warn'  { $dotStatus.Fill = New-SolidBrush '#F59E0B' }
        'Error' { $dotStatus.Fill = New-SolidBrush '#EF4444' }
        default { $dotStatus.Fill = New-SolidBrush '#38BDF8' }
    }
}

function Get-BadgeColors {
    param([string]$StatusText)
    if ($script:isDarkMode) {
        switch ($StatusText) {
            'Sudah Terpasang'     { return @{ Bg = '#052E16'; Border = '#166534'; Fg = '#4ADE80' } }
            'Siap Dipakai'        { return @{ Bg = '#082F49'; Border = '#0369A1'; Fg = '#38BDF8' } }
            'Terpasang (Offline)' { return @{ Bg = '#450A0A'; Border = '#991B1B'; Fg = '#FCA5A5' } }
            default               { return @{ Bg = '#422006'; Border = '#92400E'; Fg = '#FCD34D' } }
        }
    } else {
        switch ($StatusText) {
            'Sudah Terpasang'     { return @{ Bg = '#DCFCE7'; Border = '#86EFAC'; Fg = '#15803D' } }
            'Siap Dipakai'        { return @{ Bg = '#E0F2FE'; Border = '#7DD3FC'; Fg = '#0369A1' } }
            'Terpasang (Offline)' { return @{ Bg = '#FEE2E2'; Border = '#FCA5A5'; Fg = '#B91C1C' } }
            default               { return @{ Bg = '#FEF3C7'; Border = '#FCD34D'; Fg = '#92400E' } }
        }
    }
}

function Refresh-LocalState {
    $script:localDrivers    = @(Get-LocalDrivers -IncludeVirtual:$false)
    $script:installedLookup = @(Get-InstalledPrinterLookup)
}

function Refresh-DriverDropdown {
    param($SelectedItem)
    $cmbDriver.Items.Clear()
    if ($SelectedItem -and $SelectedItem.Mode -eq 'LAN' -and $SelectedItem.HasIPP) {
        [void]$cmbDriver.Items.Add($IPP_AUTO_LABEL)
    }
    foreach ($d in $script:localDrivers) {
        [void]$cmbDriver.Items.Add($d)
    }
    if ($cmbDriver.Items.Count -eq 0) {
        [void]$cmbDriver.Items.Add('(Belum ada driver printer lokal terpasang)')
        $cmbDriver.SelectedIndex = 0
        return
    }
    if ($SelectedItem) {
        $best = Find-BestLocalDriver -HintDriver $SelectedItem.RemoteDriver -ShareOrModel $SelectedItem.DisplayName -LocalDrivers $script:localDrivers
        if ($best -and $cmbDriver.Items.Contains($best)) {
            $cmbDriver.SelectedItem = $best
            return
        }
        if ($SelectedItem.Mode -eq 'LAN' -and $SelectedItem.HasIPP -and $cmbDriver.Items.Contains($IPP_AUTO_LABEL)) {
            $cmbDriver.SelectedItem = $IPP_AUTO_LABEL
            return
        }
    }
    $cmbDriver.SelectedIndex = 0
}

function Update-ActionButtons {
    $row = $gridPrinters.SelectedItem
    $item = if ($row) { $row.RawItem } else { $null }
    $hasSel = ($null -ne $item)
    $hasFile = ($txtFile.Text.Trim() -ne '')

    $btnInstallOnly.IsEnabled = $hasSel -and ($item.Mode -ne 'OFFLINE')
    $btnPrintNow.IsEnabled    = $hasSel -and $hasFile -and ($item.Mode -ne 'OFFLINE')

    if ($item) {
        $inst = Match-InstalledPrinter -Item $item -InstalledList $script:installedLookup
        $btnRemove.IsEnabled = ($null -ne $inst)
        if ($item.Mode -eq 'OFFLINE') {
            $btnInstallOnly.Content = 'PC / Printer Offline'
            $btnPrintNow.Content    = 'Sedang Offline'
        } elseif ($inst) {
            $btnInstallOnly.Content = 'Sudah Terpasang'
            $btnPrintNow.Content    = 'Langsung Print File'
        } else {
            $btnInstallOnly.Content = 'Pasang Printer ke Windows'
            $btnPrintNow.Content    = 'Pasang & Langsung Print'
        }
    } else {
        $btnRemove.IsEnabled    = $false
        $btnInstallOnly.Content = 'Pasang Printer ke Windows'
        $btnPrintNow.Content    = 'Pasang & Langsung Print'
    }
}

function Render-PrinterList {
    param([bool]$ReloadLocal = $false)
    if ($ReloadLocal -or $script:installedLookup.Count -eq 0) {
        Refresh-LocalState
    }
    $installed = $script:installedLookup
    $q = $txtFilter.Text.Trim().ToLower()

    $prevKey = ''
    if ($gridPrinters.SelectedItem -and $gridPrinters.SelectedItem.RawItem) {
        $pt = $gridPrinters.SelectedItem.RawItem
        $prevKey = "$($pt.Mode)|$($pt.IP)|$($pt.Queue)|$($pt.DisplayName)"
    }

    $combined = New-Object System.Collections.Generic.List[object]
    $matchedInstNames = @{}
    foreach ($it in $script:allDiscovered) {
        $combined.Add($it)
        $m = Match-InstalledPrinter -Item $it -InstalledList $installed
        if ($m) { $matchedInstNames[$m.Name] = $true }
    }
    foreach ($inst in $installed) {
        if ($matchedInstNames.ContainsKey($inst.Name)) { continue }
        if ($inst.PortName -match '^(LPR_|IP_)' -or ($inst.Protocol -in @(1,2) -and $inst.HostAddress)) {
            $routeLbl = if ($inst.Protocol -eq 2) { 'PC LPR (Port 515)' } else { 'LAN/Wi-Fi (9100)' }
            $combined.Add([PSCustomObject]@{
                Mode          = 'OFFLINE'
                DisplayName   = $inst.Name
                RouteLabel    = $routeLbl
                IP            = $inst.HostAddress
                Host          = $inst.HostAddress
                Queue         = $inst.Queue
                RemoteDriver  = $inst.DriverName
                HasIPP        = $false
                Has9100       = $false
                InstalledName = $inst.Name
            })
        }
    }

    $rows = New-Object System.Collections.Generic.List[object]
    $selIdx = -1
    foreach ($it in $combined) {
        if ($q) {
            $hay = "$($it.DisplayName) $($it.RouteLabel) $($it.IP) $($it.Host) $($it.Queue) $($it.RemoteDriver)".ToLower()
            if (-not $hay.Contains($q)) { continue }
        }
        $inst = Match-InstalledPrinter -Item $it -InstalledList $installed
        $bestDrv = Find-BestLocalDriver -HintDriver $it.RemoteDriver -ShareOrModel $it.DisplayName -LocalDrivers $script:localDrivers

        $drvText = if ($inst) {
            $inst.DriverName
        } elseif ($bestDrv) {
            $bestDrv
        } elseif ($it.Mode -eq 'LAN' -and $it.HasIPP) {
            'Otomatis (IPP)'
        } elseif ($it.RemoteDriver) {
            "Perlu: $($it.RemoteDriver)"
        } else {
            'Belum Terpasang'
        }

        $statusText = if ($it.Mode -eq 'OFFLINE') {
            'Terpasang (Offline)'
        } elseif ($inst) {
            'Sudah Terpasang'
        } elseif ($bestDrv -or ($it.Mode -eq 'LAN' -and $it.HasIPP)) {
            'Siap Dipakai'
        } elseif ($it.Mode -eq 'SMB') {
            'SMB (Cek Izin)'
        } else {
            'Butuh Driver'
        }

        $hostDisp = if ($it.Host -and $it.Host -ne '-' -and $it.Host -ne $it.IP) { "$($it.Host) ($($it.IP))" } else { $it.IP }
        $bc = Get-BadgeColors -StatusText $statusText

        $rowObj = New-Object QuickPrintRow
        $rowObj.DisplayName = [string]$it.DisplayName
        $rowObj.RouteLabel  = [string]$it.RouteLabel
        $rowObj.HostDisp    = [string]$hostDisp
        $rowObj.DriverText  = [string]$drvText
        $rowObj.StatusText  = [string]$statusText
        $rowObj.BadgeBg     = [string]$bc.Bg
        $rowObj.BadgeBorder = [string]$bc.Border
        $rowObj.BadgeFg     = [string]$bc.Fg
        $rowObj.RawItem     = $it
        $rows.Add($rowObj)
        $curKey = "$($it.Mode)|$($it.IP)|$($it.Queue)|$($it.DisplayName)"
        if ($prevKey -and $curKey -eq $prevKey) { $selIdx = $rows.Count - 1 }
    }

    $gridPrinters.ItemsSource = $rows

    $lanCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LAN' }).Count
    $lprCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LPR' }).Count
    $smbCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'SMB' }).Count
    if ($script:allDiscovered.Count -gt 0) {
        $txtPrinterSummary.Text = "($lanCnt LAN/Wi-Fi, $lprCnt PC LPR 515" + $(if ($smbCnt -gt 0) { ", $smbCnt SMB" } else { '' }) + ')'
    } else {
        $txtPrinterSummary.Text = ''
    }

    if ($rows.Count -eq 0) {
        $overlayEmpty.Visibility = 'Visible'
        if ($script:scanPs) {
            $txtEmptyTitle.Text = 'Sedang memindai printer di jaringan...'
            $txtEmptySub.Text   = $script:scanSync.Status
        } elseif ($combined.Count -eq 0) {
            $txtEmptyTitle.Text = 'Belum ada printer LAN/Wi-Fi (9100) atau PC LPD (515) ditemukan.'
            $txtEmptySub.Text   = 'Pastikan tersambung ke Wi-Fi kantor, matikan VPN, atau klik "+ Tambah Manual" / centang "Sertakan PC SMB saja".'
        } else {
            $txtEmptyTitle.Text = "Tidak ada printer cocok dengan '$($txtFilter.Text.Trim())'"
            $txtEmptySub.Text   = 'Hapus atau ubah kata kunci pencarian untuk melihat semua printer.'
        }
    } else {
        $overlayEmpty.Visibility = 'Collapsed'
        if ($selIdx -ge 0) {
            $gridPrinters.SelectedIndex = $selIdx
        } else {
            $gridPrinters.SelectedIndex = 0
        }
    }

    $selRaw = if ($gridPrinters.SelectedItem) { $gridPrinters.SelectedItem.RawItem } else { $null }
    Refresh-DriverDropdown -SelectedItem $selRaw
    Update-ActionButtons
}

# ----------------------------------------------------------------------------
# TRANSISI SPLASH -> MAIN WINDOW & SCAN ASYNC
# ----------------------------------------------------------------------------
function Show-MainWindowNow {
    if ($script:mainShown) { return }
    $script:mainShown = $true
    try { $splashTimer.Stop() } catch {}
    try { $splashWin.Close() } catch {}
    $mainWin.Show()
    $mainWin.Activate()
    Render-PrinterList -ReloadLocal:$true
    if ($script:scanPs) {
        $prgMain.Visibility = 'Visible'
        $btnScan.IsEnabled  = $false
        $chkSmb.IsEnabled   = $false
        Set-MainStatus -Text $script:scanSync.Status -Kind 'Info'
    }
}

$scanPollTimer = New-Object System.Windows.Threading.DispatcherTimer
$scanPollTimer.Interval = [TimeSpan]::FromMilliseconds(160)

function Start-NetworkScan {
    if ($script:scanPs) { return }
    $script:activeNet = Get-ActiveNetworkInfo
    if (-not $script:activeNet) {
        $txtNetInfo.Text = 'Jaringan tidak terdeteksi (Wi-Fi / LAN belum tersambung)'
        $txtBootNet.Text = '+ -- --=[ adapter: TIDAK ADA KONEKSI WI-FI / LAN AKTIF            ]'
        $txtBootStep.Text = '+ -- --=[ status : sambungkan ke jaringan kantor terlebih dahulu  ]'
        Set-MainStatus -Text 'Error: Tidak ada adapter Wi-Fi atau LAN IPv4 aktif.' -Kind 'Error'
        $overlayEmpty.Visibility = 'Visible'
        $txtEmptyTitle.Text = 'Tidak ada koneksi Wi-Fi / LAN aktif'
        $txtEmptySub.Text   = 'Sambungkan ke jaringan kantor lalu tekan Scan Ulang (F5).'
        return
    }

    $netLabel = "$($script:activeNet.ProfileName) ($($script:activeNet.AdapterName))  |  IP: $($script:activeNet.IP)/$($script:activeNet.Prefix)"
    $txtNetInfo.Text = "Jaringan: $netLabel"
    $padNet = $netLabel
    if ($padNet.Length -gt 51) { $padNet = $padNet.Substring(0, 51) }
    $txtBootNet.Text = "+ -- --=[ network: $($padNet.PadRight(51)) ]"

    $btnScan.IsEnabled = $false
    $chkSmb.IsEnabled  = $false
    $prgMain.Visibility = 'Visible'
    $script:scanSync.Pct = 12
    $script:scanSync.Status = "Memulai pemindaian subnet $($script:activeNet.IP)/$($script:activeNet.Prefix)..."
    Set-MainStatus -Text $script:scanSync.Status -Kind 'Info'

    if ($script:mainShown -and $gridPrinters.Items.Count -eq 0) {
        $overlayEmpty.Visibility = 'Visible'
        $txtEmptyTitle.Text = 'Sedang memindai printer di jaringan...'
        $txtEmptySub.Text   = $script:scanSync.Status
    }

    $ps = [PowerShell]::Create()
    [void]$ps.AddScript($SCANNER_SCRIPT).AddArgument($script:activeNet.IP).AddArgument($script:activeNet.Prefix).AddArgument([bool]$chkSmb.IsChecked).AddArgument($script:scanSync)
    $script:scanPs = $ps
    $script:scanHandle = $ps.BeginInvoke()
    $scanPollTimer.Start()
}

$scanPollTimer.Add_Tick({
    if (-not $script:scanPs) {
        $scanPollTimer.Stop()
        return
    }
    if ($script:scanSync.Status) {
        Set-MainStatus -Text $script:scanSync.Status -Kind 'Info'
        if ($overlayEmpty.Visibility -eq 'Visible' -and $script:mainShown) {
            $txtEmptySub.Text = $script:scanSync.Status
        }
    }
    if ($script:scanHandle.IsCompleted) {
        $scanPollTimer.Stop()
        try {
            $out = $script:scanPs.EndInvoke($script:scanHandle)
            $script:allDiscovered = @($out | Sort-Object @{ Expression = { if ($_.Mode -eq 'LAN') { 0 } elseif ($_.Mode -eq 'LPR') { 1 } else { 2 } } }, DisplayName)
        } catch {
            $script:allDiscovered = @()
            Set-MainStatus -Text "Scan gagal: $($_.Exception.Message)" -Kind 'Error'
        } finally {
            try { $script:scanPs.Dispose() } catch {}
            $script:scanPs = $null
            $script:scanHandle = $null
        }
        $prgMain.Visibility = 'Collapsed'
        $btnScan.IsEnabled  = $true
        $chkSmb.IsEnabled   = $true

        $lanCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LAN' }).Count
        $lprCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LPR' }).Count
        $smbCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'SMB' }).Count
        $summaryMsg = "Scan selesai: ditemukan $($script:allDiscovered.Count) printer ($lanCnt LAN/Wi-Fi, $lprCnt PC LPR 515" + $(if ($smbCnt -gt 0) { ", $smbCnt PC SMB" } else { '' }) + ').'
        Set-MainStatus -Text $summaryMsg -Kind 'Ok'
        $script:scanSync.Pct = 100
        $script:scanSync.Status = $summaryMsg

        if ($script:mainShown) {
            Render-PrinterList -ReloadLocal:$true
        }
    }
})

# Timer animasi Splash Screen (Reticle pulse + live progress bar + auto-masuk saat scan selesai)
$splashTimer = New-Object System.Windows.Threading.DispatcherTimer
$splashTimer.Interval = [TimeSpan]::FromMilliseconds(140)
$splashTimer.Add_Tick({
    $script:reticleIdx = ($script:reticleIdx + 1) % $reticleFrames.Count
    $txtReticle.Text = $reticleFrames[$script:reticleIdx]

    $elapsed = ([DateTime]::UtcNow - $script:splashStart).TotalSeconds
    $st = [string]$script:scanSync.Status
    if ($st.Length -gt 51) { $st = $st.Substring(0, 48) + '...' }
    $txtBootStep.Text = "+ -- --=[ status : $($st.PadRight(51)) ]"

    $targetPct = [int]$script:scanSync.Pct
    $timePct = [int][Math]::Min(95, $elapsed * 18)
    $dispPct = if ($null -eq $script:scanPs) { 100 } else { [Math]::Max($targetPct, [Math]::Min($timePct, $targetPct + 12)) }
    if ($dispPct -gt 100) { $dispPct = 100 }

    $txtSplashPct.Text = "$dispPct%"
    $barSplashFill.Width = [Math]::Max(20, 640 * ($dispPct / 100.0))

    # Auto-masuk ke Main Window setelah scan selesai dan minimal 2.2 detik animasi tampil
    if ($null -eq $script:scanPs -and $elapsed -ge 2.2) {
        Show-MainWindowNow
    }
})

$btnSplashSkip.Add_Click({ Show-MainWindowNow })
$splashWin.Add_KeyDown({
    param($s, $e)
    if ($e.Key -in @([System.Windows.Input.Key]::Enter, [System.Windows.Input.Key]::Space, [System.Windows.Input.Key]::Escape)) {
        Show-MainWindowNow
    }
})

# ----------------------------------------------------------------------------
# EVENT HANDLER MAIN WINDOW
# ----------------------------------------------------------------------------
$btnTheme.Add_Click({ Apply-Theme -Dark:(-not $script:isDarkMode) })
$btnScan.Add_Click({ Start-NetworkScan })
$chkSmb.Add_Checked({ Start-NetworkScan })
$chkSmb.Add_Unchecked({ Start-NetworkScan })

$txtFilter.Add_TextChanged({
    $txtFilterPh.Visibility = if ($txtFilter.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
    Render-PrinterList
})

$txtFile.Add_TextChanged({
    $txtFilePh.Visibility = if ($txtFile.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
    Update-ActionButtons
})

$gridPrinters.Add_SelectionChanged({
    $selRaw = if ($gridPrinters.SelectedItem) { $gridPrinters.SelectedItem.RawItem } else { $null }
    Refresh-DriverDropdown -SelectedItem $selRaw
    Update-ActionButtons
})

# Drag & Drop di Main Window & File TextBox
$onDragOver = {
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
        $e.Effects = [System.Windows.DragDropEffects]::Copy
    } else {
        $e.Effects = [System.Windows.DragDropEffects]::None
    }
    $e.Handled = $true
}
$onDrop = {
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
        $files = $e.Data.GetData([System.Windows.DataFormats]::FileDrop)
        if ($files -and $files.Count -gt 0 -and (Test-Path -LiteralPath $files[0] -PathType Leaf)) {
            $txtFile.Text = $files[0]
            Set-MainStatus -Text "Dokumen dipilih: $([IO.Path]::GetFileName($files[0]))" -Kind 'Info'
        }
    }
}
$mainWin.Add_PreviewDragOver($onDragOver)
$mainWin.Add_Drop($onDrop)
$txtFile.Add_PreviewDragOver($onDragOver)
$txtFile.Add_Drop($onDrop)

$btnBrowse.Add_Click({
    $ofd = New-Object Microsoft.Win32.OpenFileDialog
    $ofd.Title = 'Pilih Dokumen yang Akan Dicetak'
    $ofd.Filter = 'Dokumen Cetak (*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.txt;*.rtf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff)|*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.txt;*.rtf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff|Semua File (*.*)|*.*'
    if ($ofd.ShowDialog($mainWin) -eq $true) {
        $txtFile.Text = $ofd.FileName
        Set-MainStatus -Text "Dokumen dipilih: $([IO.Path]::GetFileName($ofd.FileName))" -Kind 'Info'
    }
})

$btnClearFile.Add_Click({
    $txtFile.Text = ''
    Set-MainStatus -Text 'Pilihan dokumen dikosongkan.' -Kind 'Info'
})

$btnAddManual.Add_Click({
    $mItem = Show-ManualAddDialogWpf -OwnerWin $mainWin -IsDark $script:isDarkMode
    if ($mItem) {
        $script:allDiscovered = @($mItem) + @($script:allDiscovered)
        Render-PrinterList
        if ($gridPrinters.Items.Count -gt 0) { $gridPrinters.SelectedIndex = 0 }
        Set-MainStatus -Text "Target manual ditambahkan: $($mItem.DisplayName) ($($mItem.IP))." -Kind 'Ok'
    }
})

$btnInstallDrv.Add_Click({
    $hint = ''
    if ($gridPrinters.SelectedItem) {
        $it = $gridPrinters.SelectedItem.RawItem
        $hint = if ($it.RemoteDriver) { $it.RemoteDriver } else { $it.DisplayName }
    }
    Show-InstallDriverDialogWpf -OwnerWin $mainWin -HintName $hint -IsDark $script:isDarkMode
    Render-PrinterList -ReloadLocal:$true
})

$btnQueue.Add_Click({
    if ($gridPrinters.SelectedItem) {
        $it = $gridPrinters.SelectedItem.RawItem
        $inst = Match-InstalledPrinter -Item $it -InstalledList $script:installedLookup
        if ($inst) {
            Start-Process -FilePath 'rundll32.exe' -ArgumentList ('printui.dll,PrintUIEntry /o /n "' + $inst.Name + '"')
            return
        }
    }
    Start-Process -FilePath 'control.exe' -ArgumentList 'printers'
})

$btnRemove.Add_Click({
    if (-not $gridPrinters.SelectedItem) { return }
    $it = $gridPrinters.SelectedItem.RawItem
    $inst = Match-InstalledPrinter -Item $it -InstalledList $script:installedLookup
    if (-not $inst) { return }

    $ask = [System.Windows.MessageBox]::Show($mainWin, "Hapus printer '$($inst.Name)' dari laptop ini?", 'Konfirmasi Hapus Printer', 'YesNo', 'Question')
    if ($ask -ne [System.Windows.MessageBoxResult]::Yes) { return }

    try {
        $portToClean = $inst.PortName
        Remove-Printer -Name $inst.Name -ErrorAction Stop
        if ($portToClean -match '^(LPR_|IP_)') {
            $stillUsed = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -eq $portToClean })
            if ($stillUsed.Count -eq 0) { Remove-PrinterPort -Name $portToClean -ErrorAction SilentlyContinue }
        }
        Set-MainStatus -Text "Printer '$($inst.Name)' berhasil dihapus." -Kind 'Ok'
        Render-PrinterList -ReloadLocal:$true
    } catch {
        [System.Windows.MessageBox]::Show($mainWin, "Gagal menghapus printer: $($_.Exception.Message)", 'Error', 'OK', 'Error') | Out-Null
    }
})

$btnInstallOnly.Add_Click({
    if (-not $gridPrinters.SelectedItem) { return }
    $it = $gridPrinters.SelectedItem.RawItem
    $selDrv = if ($cmbDriver.SelectedItem) { [string]$cmbDriver.SelectedItem } else { '' }
    if ($selDrv -like '(Belum ada driver*') { $selDrv = '' }

    $mainWin.Cursor = [System.Windows.Input.Cursors]::Wait
    Set-MainStatus -Text "Memasang printer '$($it.DisplayName)'..." -Kind 'Info'
    $res = Install-NetworkPrinter -Item $it -SelectedDriver $selDrv
    $mainWin.Cursor = [System.Windows.Input.Cursors]::Arrow

    if ($res.Ok) {
        Set-MainStatus -Text $res.Message -Kind 'Ok'
        Render-PrinterList -ReloadLocal:$true
        [System.Windows.MessageBox]::Show($mainWin, "$($res.Message)`r`n`r`nSekarang Anda bisa menekan Ctrl+P dari Word, Excel, PDF, atau Chrome lalu pilih:`r`n$($res.PrinterName)", 'Printer Siap Dipakai', 'OK', 'Information') | Out-Null
    } else {
        Set-MainStatus -Text $res.Message -Kind 'Error'
        [System.Windows.MessageBox]::Show($mainWin, $res.Message, 'Gagal Memasang Printer', 'OK', 'Error') | Out-Null
    }
})

$btnPrintNow.Add_Click({
    if (-not $gridPrinters.SelectedItem) { return }
    $fp = $txtFile.Text.Trim()
    if (-not $fp -or -not (Test-Path -LiteralPath $fp -PathType Leaf)) {
        [System.Windows.MessageBox]::Show($mainWin, 'Pilih file dokumen yang valid terlebih dahulu.', 'Dokumen Belum Dipilih', 'OK', 'Warning') | Out-Null
        return
    }
    $it = $gridPrinters.SelectedItem.RawItem
    $selDrv = if ($cmbDriver.SelectedItem) { [string]$cmbDriver.SelectedItem } else { '' }
    if ($selDrv -like '(Belum ada driver*') { $selDrv = '' }

    $confirmMsg = "Kirim dokumen berikut ke printer sekarang?`r`n`r`nDokumen : $([IO.Path]::GetFileName($fp))`r`nPrinter  : $($it.DisplayName) ($($it.IP))`r`n`r`nCatatan: Cetak cepat akan mencetak seluruh halaman sesuai pengaturan kertas default printer."
    $ans = [System.Windows.MessageBox]::Show($mainWin, $confirmMsg, 'Konfirmasi Cetak Cepat', 'YesNo', 'Question')
    if ($ans -ne [System.Windows.MessageBoxResult]::Yes) { return }

    $mainWin.Cursor = [System.Windows.Input.Cursors]::Wait
    Set-MainStatus -Text "Menyiapkan printer '$($it.DisplayName)'..." -Kind 'Info'
    $instRes = Install-NetworkPrinter -Item $it -SelectedDriver $selDrv
    if (-not $instRes.Ok) {
        $mainWin.Cursor = [System.Windows.Input.Cursors]::Arrow
        Set-MainStatus -Text $instRes.Message -Kind 'Error'
        [System.Windows.MessageBox]::Show($mainWin, $instRes.Message, 'Gagal Menyiapkan Printer', 'OK', 'Error') | Out-Null
        return
    }

    Render-PrinterList -ReloadLocal:$true
    Set-MainStatus -Text "Mengirim dokumen ke '$($instRes.PrinterName)'..." -Kind 'Info'
    $prtRes = Send-DocumentToPrinter -FilePath $fp -PrinterName $instRes.PrinterName
    $mainWin.Cursor = [System.Windows.Input.Cursors]::Arrow

    if ($prtRes.Ok) {
        Set-MainStatus -Text $prtRes.Message -Kind 'Ok'
        [System.Windows.MessageBox]::Show($mainWin, $prtRes.Message, 'Cetak Cepat', 'OK', 'Information') | Out-Null
    } else {
        Set-MainStatus -Text $prtRes.Message -Kind 'Error'
        [System.Windows.MessageBox]::Show($mainWin, $prtRes.Message, 'Gagal Mencetak', 'OK', 'Error') | Out-Null
    }
})

$mainWin.Add_KeyDown({
    param($s, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::F5 -and $btnScan.IsEnabled) {
        Start-NetworkScan
        $e.Handled = $true
    }
})

$mainWin.Add_Closed({
    try { $scanPollTimer.Stop() } catch {}
    try { $splashTimer.Stop() } catch {}
    if ($script:scanPs) {
        try { $script:scanPs.BeginStop($null, $null) } catch {}
        try { $script:scanPs.Dispose() } catch {}
        $script:scanPs = $null
    }
    $app.Shutdown()
})

# Jalankan Splash Screen + Scan Otomatis bersamaan
$splashWin.Add_Loaded({
    $script:splashStart = [DateTime]::UtcNow
    Start-NetworkScan
    $splashTimer.Start()
})

$splashWin.Show()
[void]$app.Run()
