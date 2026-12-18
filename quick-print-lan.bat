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

:: Jalankan GUI PowerShell WinForms (jendela CMD langsung tertutup)
start "" /b powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -Command "$r=[IO.File]::ReadAllText($env:QP_SELF,[Text.Encoding]::UTF8); $m='###___PS_'+'START___###'; $i=$r.IndexOf($m); if($i -ge 0){ & ([ScriptBlock]::Create($r.Substring($i+$m.Length))) }"
exit /b 0

###___PS_START___###
$ErrorActionPreference = 'SilentlyContinue'

# ============================================================================
# QUICK PRINT LAN - GUI PRINTER JARINGAN KANTOR (WINDOWS 10 & WINDOWS 11)
# ============================================================================
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

try {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class WinDpiHelper {
    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();
}
"@ -ErrorAction SilentlyContinue
    [void][WinDpiHelper]::SetProcessDPIAware()
} catch {}

[System.Windows.Forms.Application]::EnableVisualStyles()

# ----------------------------------------------------------------------------
# KONSTANTA & PALET WARNA (High Contrast WCAG AA >= 7:1)
# ----------------------------------------------------------------------------
$C_NAVY        = [System.Drawing.Color]::FromArgb(27, 59, 90)
$C_NAVY_SUB    = [System.Drawing.Color]::FromArgb(214, 228, 240)
$C_BG          = [System.Drawing.Color]::FromArgb(243, 245, 248)
$C_CARD        = [System.Drawing.Color]::FromArgb(255, 255, 255)
$C_BORDER      = [System.Drawing.Color]::FromArgb(212, 220, 228)
$C_TEXT        = [System.Drawing.Color]::FromArgb(30, 41, 59)
$C_MUTED       = [System.Drawing.Color]::FromArgb(71, 85, 105)
$C_GREEN       = [System.Drawing.Color]::FromArgb(22, 101, 52)
$C_GREEN_TEXT  = [System.Drawing.Color]::FromArgb(21, 101, 58)
$C_AMBER_TEXT  = [System.Drawing.Color]::FromArgb(146, 64, 14)
$C_RED_TEXT    = [System.Drawing.Color]::FromArgb(153, 27, 27)
$C_RED_BG      = [System.Drawing.Color]::FromArgb(254, 242, 242)
$C_BTN_NEUTRAL = [System.Drawing.Color]::FromArgb(238, 242, 246)
$C_ROW_ALT     = [System.Drawing.Color]::FromArgb(248, 250, 252)

$F_TITLE  = New-Object System.Drawing.Font('Segoe UI', 13, [System.Drawing.FontStyle]::Bold)
$F_SUB    = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
$F_SEC    = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$F_BODY   = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
$F_SMALL  = New-Object System.Drawing.Font('Segoe UI', 8.5, [System.Drawing.FontStyle]::Regular)
$F_BTN    = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)

$VIRTUAL_DRV_RE = '^(Microsoft Print To PDF|Microsoft XPS Document Writer.*|Microsoft Shared Fax Driver|Send to Microsoft OneNote.*|Microsoft Virtual Print.*|Microsoft 3D.*|Microsoft enhanced Point and Print.*|Print to Evernote.*|PDF24.*|Foxit .*PDF Printer.*|Fax|OneNote.*)$'
$IPP_AUTO_LABEL = '(Otomatis via IPP - Tanpa Install Driver)'

# ----------------------------------------------------------------------------
# HELPER JARINGAN & DRIVER LOKAL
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
            if ($inst.Protocol -eq 2 -and $hostMatch -and $iq -eq $qL) {
                return $inst
            }
        } elseif ($Item.Mode -eq 'LAN') {
            if ($hostMatch) { return $inst }
            if ($ipn -like "*$ipL*" -or ($hostSh -and $ipn -like "*$hostSh*")) { return $inst }
            if ($inm -like "*$ipL*") { return $inst }
        } elseif ($Item.Mode -eq 'SMB') {
            $uncIp = "\\$ipL\$qL"
            $uncHs = if ($hostSh) { "\\$hostSh\$qL" } else { '' }
            if ($inm -eq $uncIp -or $ipn -eq $uncIp -or ($uncHs -and ($inm -eq $uncHs -or $ipn -eq $uncHs))) {
                return $inst
            }
        } elseif ($Item.Mode -eq 'OFFLINE') {
            if ($inst.Name -eq $Item.InstalledName) { return $inst }
        }
    }
    return $null
}

# ----------------------------------------------------------------------------
# LOGIKA PASANG PRINTER & CETAK FILE
# ----------------------------------------------------------------------------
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
        return [PSCustomObject]@{ Ok = $false; PrinterName = $Item.InstalledName; Message = "Printer '$($Item.InstalledName)' saat ini sedang Offline (PC/printer target belum menyala atau tidak terjangkau di jaringan)." }
    }

    # Cek jika sudah terpasang persis sebelumnya
    $existing = Match-InstalledPrinter -Item $Item -InstalledList (Get-InstalledPrinterLookup)
    if ($existing) {
        return [PSCustomObject]@{ Ok = $true; PrinterName = $existing.Name; Message = "Printer sudah terpasang sebelumnya: $($existing.Name)"; Reused = $true }
    }

    $useHost = Resolve-PreferredHost -HostName $Item.Host -ExpectedIp $Item.IP

    # --- MODE 1: LAN/Wi-Fi Mandiri (Port 9100 / IPP 631) ---
    if ($Item.Mode -eq 'LAN') {
        if ($SelectedDriver -eq $IPP_AUTO_LABEL) {
            if (-not $Item.HasIPP) {
                return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = 'Printer ini tidak membuka Port 631 (IPP). Pilih atau install driver merek printer terlebih dahulu.' }
            }
            $before = @(Get-Printer -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
            $ippCandidates = @(
                "http://$($Item.IP):631/ipp/print",
                "http://$($Item.IP)/ipp/print",
                "http://$($Item.IP):631/"
            )
            $lastErr = ''
            foreach ($u in $ippCandidates) {
                try {
                    Add-Printer -IppURL $u -ErrorAction Stop
                    Start-Sleep -Milliseconds 400
                    $after = @(Get-Printer -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
                    $added = @($after | Where-Object { $before -notcontains $_ }) | Select-Object -First 1
                    $finalNm = if ($added) { $added } else { $Item.DisplayName }
                    return [PSCustomObject]@{ Ok = $true; PrinterName = $finalNm; Message = "Berhasil pasang via IPP ($u) tanpa install driver tambahan." }
                } catch {
                    $lastErr = $_.Exception.Message
                }
            }
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal pasang otomatis via IPP: $lastErr. Coba pilih/install driver resmi merek printer lalu pasang ulang." }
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
            if ($tp -and $tp.SNMPEnabled) {
                Set-CimInstance -InputObject $tp -Property @{ SNMPEnabled = $false } -ErrorAction SilentlyContinue
            }
            if (Get-Printer -Name $prtName -ErrorAction SilentlyContinue) {
                Remove-Printer -Name $prtName -ErrorAction SilentlyContinue
            }
            Add-Printer -Name $prtName -DriverName $SelectedDriver -PortName $portName -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; PrinterName = $prtName; Message = "Berhasil pasang printer LAN '$prtName' di Port 9100 (SNMP=Off)." }
        } catch {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal pasang printer LAN: $($_.Exception.Message)" }
        }
    }

    # --- MODE 2: PC Share via LPD/LPR (Port 515 - Anti 0x0000011b) ---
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
                # Pastikan konfigurasi port sudah sesuai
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
            if ($tp -and $tp.SNMPEnabled) {
                Set-CimInstance -InputObject $tp -Property @{ SNMPEnabled = $false } -ErrorAction SilentlyContinue
            }
            if (Get-Printer -Name $prtName -ErrorAction SilentlyContinue) {
                Remove-Printer -Name $prtName -ErrorAction SilentlyContinue
            }
            Add-Printer -Name $prtName -DriverName $SelectedDriver -PortName $portName -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; PrinterName = $prtName; Message = "Berhasil pasang '$prtName' lewat LPR Port 515 ke $useHost." }
        } catch {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal pasang printer LPR: $($_.Exception.Message)" }
        }
    }

    # --- MODE 3: PC SMB Only (Port 445) ---
    if ($Item.Mode -eq 'SMB') {
        $unc = "\\$useHost\$($Item.Queue)"
        try {
            Add-Printer -ConnectionName $unc -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; PrinterName = $unc; Message = "Berhasil tersambung ke share SMB '$unc'." }
        } catch {
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal sambung SMB '$unc': $($_.Exception.Message). PC ini belum membuka layanan LPD Port 515 sehingga terblokir kebijakan Windows (biasanya 0x0000011b). Gunakan printer berlabel LAN/Wi-Fi atau PC LPR (515), atau jalankan sharing-printer-win1011.bat Menu [2] di PC tersebut." }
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

    # 1. File teks sederhana -> Notepad built-in (/pt = PrintTo printer spesifik)
    if ($ext -in @('.txt', '.log', '.ini', '.csv')) {
        try {
            Start-Process -FilePath 'notepad.exe' -ArgumentList ("/pt $dq$FilePath$dq $dq$PrinterName$dq") -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; OpenedFallback = $false; Message = "Dokumen teks dikirim ke '$PrinterName' via Notepad." }
        } catch {}
    }

    # 2. Gambar -> Paint built-in (/pt = PrintTo printer spesifik)
    if ($ext -in @('.jpg', '.jpeg', '.png', '.bmp', '.gif', '.tif', '.tiff')) {
        try {
            Start-Process -FilePath 'mspaint.exe' -ArgumentList ("/pt $dq$FilePath$dq $dq$PrinterName$dq") -ErrorAction Stop
            return [PSCustomObject]@{ Ok = $true; OpenedFallback = $false; Message = "Gambar dikirim ke '$PrinterName' via Paint." }
        } catch {}
    }

    # 3. Cek apakah ekstensi terdaftar punya shell verb PrintTo (PDF24, Foxit, Acrobat, Word, Excel, dll.)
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
        } catch {
            # Lanjut ke fallback aplikasi spesifik di bawah
        }
    }

    # 4. Fallback khusus PDF (PDF24 / Foxit / SumatraPDF / Acrobat jika tidak jadi default handler)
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

    # 5. Fallback terakhir: buka dokumen di aplikasi default agar user tinggal tekan Ctrl+P
    try {
        Start-Process -FilePath $FilePath -ErrorAction Stop
        return [PSCustomObject]@{
            Ok             = $true
            OpenedFallback = $true
            Message        = "Aplikasi pembuka file '$ext' di PC ini (misalnya browser Edge/Chrome) tidak mendukung cetak langsung tanpa dialog. Dokumen sudah dibuka; silakan tekan Ctrl+P lalu pilih printer: $PrinterName"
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

    $SyncState.Status = "Memindai printer LAN/Wi-Fi (Port 9100 & 631) pada $($targets.Count) alamat..."
    $p9100 = & $scanPort $targets 9100 350 256
    $p631  = & $scanPort $targets 631  350 256

    $SyncState.Status = "Memindai layanan PC Printer LPD (Port 515)..."
    $p515  = & $scanPort $targets 515  350 256

    $p445 = New-Object System.Collections.Generic.List[string]
    if ($IncludeSmbOnly) {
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
        # SNMPv1 GET public hrDeviceDescr (1.3.6.1.2.1.25.3.2.1.3.1)
        [byte[]]$pkt = 0x30,0x2c,0x02,0x01,0x00,0x04,0x06,0x70,0x75,0x62,0x6c,0x69,0x63,0xa0,0x1f,0x02,0x04,0x00,0x00,0x00,0x02,0x02,0x01,0x00,0x02,0x01,0x00,0x30,0x11,0x30,0x0f,0x06,0x0b,0x2b,0x06,0x01,0x02,0x01,0x19,0x03,0x02,0x01,0x03,0x01,0x05,0x00
        $udp = $null
        try {
            $udp = New-Object System.Net.Sockets.UdpClient
            $udp.Client.ReceiveTimeout = 600
            [void]$udp.Send($pkt, $pkt.Length, $ip, 161)
            $ep = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)
            $resp = $udp.Receive([ref]$ep)
            # Parse OCTET STRING value at end of SNMP response (type 0x04 after OID)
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
                        # Abort bersih tanpa mengirim dokumen apapun (RFC 1179 0x01)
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
            } else {
                try { $pr.Kill() } catch {}
            }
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
            } else {
                try { $ps.BeginStop($null, $null) } catch {}
            }
            $ps.Dispose()
        } catch {}
        return $map
    }

    $results = New-Object System.Collections.Generic.List[object]

    # 1. Identifikasi Printer LAN/Wi-Fi Mandiri (Port 9100 / 631)
    $lanIps = @($p9100 + $p631 | Select-Object -Unique)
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

    # 2. Identifikasi PC Printer LPD (Port 515, bukan printer LAN 9100/631)
    $lpdPcs = @($p515 | Where-Object { $lanIps -notcontains $_ } | Select-Object -Unique)
    $SyncState.Status = "Memeriksa share printer pada $($lpdPcs.Count) PC LPD (Port 515)..."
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

    # 3. Opsional: PC SMB saja (Port 445 tanpa LPD 515)
    if ($IncludeSmbOnly) {
        $smbOnly = @($p445 | Where-Object { $lanIps -notcontains $_ -and $lpdPcs -notcontains $_ } | Select-Object -Unique)
        $SyncState.Status = "Memeriksa share printer pada $($smbOnly.Count) PC SMB..."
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

    return $results
}

# ----------------------------------------------------------------------------
# DIALOG TAMBAHAN: TAMBAH PRINTER MANUAL & INSTALL DRIVER
# ----------------------------------------------------------------------------
function Show-ManualAddDialog {
    param($OwnerForm)
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Tambah Printer Jaringan Manual'
    $dlg.Size = New-Object System.Drawing.Size(470, 315)
    $dlg.StartPosition = 'CenterParent'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.BackColor = $C_BG
    $dlg.Font = $F_BODY

    $lblMode = New-Object System.Windows.Forms.Label
    $lblMode.Text = 'Jenis Koneksi:'
    $lblMode.Location = New-Object System.Drawing.Point(20, 20)
    $lblMode.AutoSize = $true
    $dlg.Controls.Add($lblMode)

    $cmbMode = New-Object System.Windows.Forms.ComboBox
    $cmbMode.DropDownStyle = 'DropDownList'
    $cmbMode.Location = New-Object System.Drawing.Point(20, 42)
    $cmbMode.Size = New-Object System.Drawing.Size(415, 25)
    [void]$cmbMode.Items.Add('PC Share via LPR (Port 515 - Anti 0x0000011b)')
    [void]$cmbMode.Items.Add('Printer LAN / Wi-Fi Langsung (Port 9100 / IPP)')
    [void]$cmbMode.Items.Add('PC Windows Share SMB (Port 445)')
    $cmbMode.SelectedIndex = 0
    $dlg.Controls.Add($cmbMode)

    $lblIp = New-Object System.Windows.Forms.Label
    $lblIp.Text = 'Alamat IP atau Nama PC (contoh: 10.100.0.204 atau DESKTOP-A36IM8A):'
    $lblIp.Location = New-Object System.Drawing.Point(20, 80)
    $lblIp.AutoSize = $true
    $dlg.Controls.Add($lblIp)

    $txtIp = New-Object System.Windows.Forms.TextBox
    $txtIp.Location = New-Object System.Drawing.Point(20, 102)
    $txtIp.Size = New-Object System.Drawing.Size(415, 25)
    $dlg.Controls.Add($txtIp)

    $lblQ = New-Object System.Windows.Forms.Label
    $lblQ.Text = 'Nama Share / Queue Printer (wajib untuk LPR 515 & SMB):'
    $lblQ.Location = New-Object System.Drawing.Point(20, 140)
    $lblQ.AutoSize = $true
    $dlg.Controls.Add($lblQ)

    $txtQ = New-Object System.Windows.Forms.TextBox
    $txtQ.Location = New-Object System.Drawing.Point(20, 162)
    $txtQ.Size = New-Object System.Drawing.Size(415, 25)
    $dlg.Controls.Add($txtQ)

    $cmbMode.Add_SelectedIndexChanged({
        $isLan = ($cmbMode.SelectedIndex -eq 1)
        $txtQ.Enabled = -not $isLan
        if ($isLan) { $txtQ.Text = '' }
    })

    $btnCancel = New-Object System.Windows.Forms.Button
    $btnCancel.Text = 'Batal'
    $btnCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $btnCancel.Location = New-Object System.Drawing.Point(255, 220)
    $btnCancel.Size = New-Object System.Drawing.Size(85, 34)
    $btnCancel.FlatStyle = 'Flat'
    $btnCancel.BackColor = $C_BTN_NEUTRAL
    $btnCancel.ForeColor = $C_TEXT
    $btnCancel.FlatAppearance.BorderColor = $C_BORDER
    $dlg.Controls.Add($btnCancel)

    $btnOk = New-Object System.Windows.Forms.Button
    $btnOk.Text = 'Tambahkan'
    $btnOk.Location = New-Object System.Drawing.Point(348, 220)
    $btnOk.Size = New-Object System.Drawing.Size(87, 34)
    $btnOk.FlatStyle = 'Flat'
    $btnOk.BackColor = $C_NAVY
    $btnOk.ForeColor = [System.Drawing.Color]::White
    $btnOk.FlatAppearance.BorderSize = 0
    $dlg.Controls.Add($btnOk)

    $dlg.AcceptButton = $btnOk
    $dlg.CancelButton = $btnCancel

    $script:manualResult = $null
    $btnOk.Add_Click({
        $addr = $txtIp.Text.Trim()
        $q = $txtQ.Text.Trim()
        if (-not $addr) {
            [System.Windows.Forms.MessageBox]::Show($dlg, 'Alamat IP atau nama PC wajib diisi.', 'Input Belum Lengkap', 'OK', 'Warning') | Out-Null
            return
        }
        $idx = $cmbMode.SelectedIndex
        if (($idx -eq 0 -or $idx -eq 2) -and -not $q) {
            [System.Windows.Forms.MessageBox]::Show($dlg, 'Nama Share / Queue printer wajib diisi untuk mode LPR / SMB.', 'Input Belum Lengkap', 'OK', 'Warning') | Out-Null
            return
        }
        $mode = if ($idx -eq 0) { 'LPR' } elseif ($idx -eq 1) { 'LAN' } else { 'SMB' }
        $rLabel = if ($idx -eq 0) { 'PC LPR (Port 515)' } elseif ($idx -eq 1) { 'LAN/Wi-Fi (9100/IPP)' } else { 'PC SMB (Port 445)' }
        $disp = if ($q) { $q } else { "Printer LAN $addr" }
        $script:manualResult = [PSCustomObject]@{
            Mode         = $mode
            DisplayName  = $disp
            RouteLabel   = $rLabel
            IP           = $addr
            Host         = $addr
            Queue        = $q
            RemoteDriver = $disp
            HasIPP       = ($mode -eq 'LAN')
            Has9100      = ($mode -eq 'LAN')
        }
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dlg.Close()
    })

    if ($dlg.ShowDialog($OwnerForm) -eq [System.Windows.Forms.DialogResult]::OK) {
        return $script:manualResult
    }
    return $null
}

function Show-InstallDriverDialog {
    param($OwnerForm, [string]$HintName)
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Install Driver Printer Lokal'
    $dlg.Size = New-Object System.Drawing.Size(480, 260)
    $dlg.StartPosition = 'CenterParent'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.BackColor = $C_BG
    $dlg.Font = $F_BODY

    $lbl = New-Object System.Windows.Forms.Label
    $lbl.Text = "Target printer: $(if ($HintName) { $HintName } else { '(Umum)' })`r`nPilih salah satu metode instalasi driver di PC ini:"
    $lbl.Location = New-Object System.Drawing.Point(20, 18)
    $lbl.Size = New-Object System.Drawing.Size(435, 42)
    $dlg.Controls.Add($lbl)

    $btnFile = New-Object System.Windows.Forms.Button
    $btnFile.Text = '1. Pilih File Installer Driver (.exe / .msi / .inf)...'
    $btnFile.Location = New-Object System.Drawing.Point(20, 72)
    $btnFile.Size = New-Object System.Drawing.Size(430, 38)
    $btnFile.FlatStyle = 'Flat'
    $btnFile.BackColor = $C_NAVY
    $btnFile.ForeColor = [System.Drawing.Color]::White
    $btnFile.FlatAppearance.BorderSize = 0
    $btnFile.Font = $F_BTN
    $dlg.Controls.Add($btnFile)

    $btnWinUp = New-Object System.Windows.Forms.Button
    $btnWinUp.Text = '2. Buka Wizard Driver Windows Update (Add Printer Driver)'
    $btnWinUp.Location = New-Object System.Drawing.Point(20, 120)
    $btnWinUp.Size = New-Object System.Drawing.Size(430, 36)
    $btnWinUp.FlatStyle = 'Flat'
    $btnWinUp.BackColor = $C_CARD
    $btnWinUp.ForeColor = $C_TEXT
    $btnWinUp.FlatAppearance.BorderColor = $C_BORDER
    $dlg.Controls.Add($btnWinUp)

    $btnClose = New-Object System.Windows.Forms.Button
    $btnClose.Text = 'Tutup'
    $btnClose.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $btnClose.Location = New-Object System.Drawing.Point(365, 174)
    $btnClose.Size = New-Object System.Drawing.Size(85, 32)
    $btnClose.FlatStyle = 'Flat'
    $btnClose.BackColor = $C_BTN_NEUTRAL
    $btnClose.ForeColor = $C_TEXT
    $btnClose.FlatAppearance.BorderColor = $C_BORDER
    $dlg.Controls.Add($btnClose)
    $dlg.CancelButton = $btnClose

    $btnFile.Add_Click({
        $ofd = New-Object System.Windows.Forms.OpenFileDialog
        $ofd.Title = 'Pilih Installer Driver (.exe / .msi) atau File .inf'
        $ofd.Filter = 'Driver Printer (*.exe;*.msi;*.inf)|*.exe;*.msi;*.inf|Semua File (*.*)|*.*'
        if ($ofd.ShowDialog($dlg) -eq [System.Windows.Forms.DialogResult]::OK) {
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
                [System.Windows.Forms.MessageBox]::Show($dlg, 'Proses instalasi driver selesai. Daftar driver lokal akan diperbarui otomatis.', 'Selesai', 'OK', 'Information') | Out-Null
                $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
                $dlg.Close()
            } catch {
                [System.Windows.Forms.MessageBox]::Show($dlg, "Gagal menjalankan installer driver: $($_.Exception.Message)", 'Error', 'OK', 'Error') | Out-Null
            }
        }
    })

    $btnWinUp.Add_Click({
        Start-Process -FilePath 'rundll32.exe' -ArgumentList 'printui.dll,PrintUIEntry /id' -Wait
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $dlg.Close()
    })

    [void]$dlg.ShowDialog($OwnerForm)
}

# ----------------------------------------------------------------------------
# BANGUN FORM UTAMA WINFORMS
# ----------------------------------------------------------------------------
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Quick Print LAN - Printer Jaringan Kantor'
$form.Size = New-Object System.Drawing.Size(930, 665)
$form.MinimumSize = New-Object System.Drawing.Size(840, 590)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $C_BG
$form.ForeColor = $C_TEXT
$form.Font = $F_BODY
$form.AllowDrop = $true
$form.KeyPreview = $true

# --- 1. HEADER BAR ---
$pnlHeader = New-Object System.Windows.Forms.Panel
$pnlHeader.Dock = 'Top'
$pnlHeader.Height = 64
$pnlHeader.BackColor = $C_NAVY
$form.Controls.Add($pnlHeader)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = 'Quick Print LAN'
$lblTitle.Font = $F_TITLE
$lblTitle.ForeColor = [System.Drawing.Color]::White
$lblTitle.Location = New-Object System.Drawing.Point(18, 10)
$lblTitle.AutoSize = $true
$pnlHeader.Controls.Add($lblTitle)

$lblNetInfo = New-Object System.Windows.Forms.Label
$lblNetInfo.Text = 'Memeriksa jaringan aktif...'
$lblNetInfo.Font = $F_SMALL
$lblNetInfo.ForeColor = $C_NAVY_SUB
$lblNetInfo.Location = New-Object System.Drawing.Point(20, 37)
$lblNetInfo.AutoSize = $true
$pnlHeader.Controls.Add($lblNetInfo)

$btnScan = New-Object System.Windows.Forms.Button
$btnScan.Text = 'Scan Ulang (F5)'
$btnScan.Font = $F_BTN
$btnScan.Size = New-Object System.Drawing.Size(128, 34)
$btnScan.Location = New-Object System.Drawing.Point(770, 15)
$btnScan.Anchor = 'Top, Right'
$btnScan.FlatStyle = 'Flat'
$btnScan.BackColor = [System.Drawing.Color]::FromArgb(43, 89, 134)
$btnScan.ForeColor = [System.Drawing.Color]::White
$btnScan.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(120, 160, 200)
$btnScan.Cursor = [System.Windows.Forms.Cursors]::Hand
$pnlHeader.Controls.Add($btnScan)

$btnAddManual = New-Object System.Windows.Forms.Button
$btnAddManual.Text = '+ Tambah Manual'
$btnAddManual.Font = $F_BODY
$btnAddManual.Size = New-Object System.Drawing.Size(130, 34)
$btnAddManual.Location = New-Object System.Drawing.Point(632, 15)
$btnAddManual.Anchor = 'Top, Right'
$btnAddManual.FlatStyle = 'Flat'
$btnAddManual.BackColor = $C_NAVY
$btnAddManual.ForeColor = [System.Drawing.Color]::White
$btnAddManual.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(120, 160, 200)
$btnAddManual.Cursor = [System.Windows.Forms.Cursors]::Hand
$pnlHeader.Controls.Add($btnAddManual)

# --- 2. STATUS STRIP BAWAH ---
$statusStrip = New-Object System.Windows.Forms.StatusStrip
$statusStrip.BackColor = $C_CARD
$statusStrip.SizingGrip = $true
$lblStatus = New-Object System.Windows.Forms.ToolStripStatusLabel
$lblStatus.Text = 'Siap memindai printer di jaringan...'
$lblStatus.Spring = $true
$lblStatus.TextAlign = 'MiddleLeft'
$lblStatus.ForeColor = $C_TEXT
$prgScan = New-Object System.Windows.Forms.ToolStripProgressBar
$prgScan.Style = 'Marquee'
$prgScan.MarqueeAnimationSpeed = 28
$prgScan.Visible = $false
$prgScan.Size = New-Object System.Drawing.Size(150, 16)
[void]$statusStrip.Items.Add($lblStatus)
[void]$statusStrip.Items.Add($prgScan)
$form.Controls.Add($statusStrip)

# --- 3. CARD STEP 1: DAFTAR PRINTER JARINGAN ---
$pnlStep1 = New-Object System.Windows.Forms.Panel
$pnlStep1.Location = New-Object System.Drawing.Point(16, 78)
$pnlStep1.Size = New-Object System.Drawing.Size(882, 348)
$pnlStep1.Anchor = 'Top, Bottom, Left, Right'
$pnlStep1.BackColor = $C_CARD
$pnlStep1.BorderStyle = 'FixedSingle'
$form.Controls.Add($pnlStep1)

$lblSec1 = New-Object System.Windows.Forms.Label
$lblSec1.Text = '1. Pilih Printer Tujuan di Jaringan'
$lblSec1.Font = $F_SEC
$lblSec1.ForeColor = $C_NAVY
$lblSec1.Location = New-Object System.Drawing.Point(14, 12)
$lblSec1.AutoSize = $true
$pnlStep1.Controls.Add($lblSec1)

$chkSmb = New-Object System.Windows.Forms.CheckBox
$chkSmb.Text = 'Sertakan PC SMB saja (tanpa LPD 515)'
$chkSmb.Font = $F_SMALL
$chkSmb.ForeColor = $C_MUTED
$chkSmb.Location = New-Object System.Drawing.Point(405, 11)
$chkSmb.AutoSize = $true
$chkSmb.Anchor = 'Top, Right'
$pnlStep1.Controls.Add($chkSmb)

$lblFilter = New-Object System.Windows.Forms.Label
$lblFilter.Text = 'Cari:'
$lblFilter.Font = $F_SMALL
$lblFilter.ForeColor = $C_MUTED
$lblFilter.Location = New-Object System.Drawing.Point(650, 13)
$lblFilter.AutoSize = $true
$lblFilter.Anchor = 'Top, Right'
$pnlStep1.Controls.Add($lblFilter)

$txtFilter = New-Object System.Windows.Forms.TextBox
$txtFilter.Location = New-Object System.Drawing.Point(685, 10)
$txtFilter.Size = New-Object System.Drawing.Size(182, 23)
$txtFilter.Anchor = 'Top, Right'
$pnlStep1.Controls.Add($txtFilter)

$lvPrinters = New-Object System.Windows.Forms.ListView
$lvPrinters.Location = New-Object System.Drawing.Point(14, 40)
$lvPrinters.Size = New-Object System.Drawing.Size(853, 250)
$lvPrinters.Anchor = 'Top, Bottom, Left, Right'
$lvPrinters.View = 'Details'
$lvPrinters.FullRowSelect = $true
$lvPrinters.MultiSelect = $false
$lvPrinters.GridLines = $true
$lvPrinters.HideSelection = $false
$lvPrinters.BorderStyle = 'FixedSingle'
[void]$lvPrinters.Columns.Add('Nama Printer / Share', 255)
[void]$lvPrinters.Columns.Add('Jalur Koneksi', 135)
[void]$lvPrinters.Columns.Add('Host / IP', 180)
[void]$lvPrinters.Columns.Add('Driver yang Cocok', 165)
[void]$lvPrinters.Columns.Add('Status', 110)
$pnlStep1.Controls.Add($lvPrinters)

# Empty / Loading overlay label di atas ListView
$lblListState = New-Object System.Windows.Forms.Label
$lblListState.Location = New-Object System.Drawing.Point(34, 120)
$lblListState.Size = New-Object System.Drawing.Size(810, 72)
$lblListState.Anchor = 'Top, Left, Right'
$lblListState.TextAlign = 'MiddleCenter'
$lblListState.ForeColor = $C_MUTED
$lblListState.BackColor = $C_CARD
$lblListState.Font = $F_BODY
$lblListState.Text = 'Sedang memindai printer di jaringan...'
$pnlStep1.Controls.Add($lblListState)
$lblListState.BringToFront()

# Baris pilih driver di bagian bawah Card 1
$lblDrv = New-Object System.Windows.Forms.Label
$lblDrv.Text = 'Driver untuk printer terpilih:'
$lblDrv.Font = $F_BODY
$lblDrv.ForeColor = $C_TEXT
$lblDrv.Location = New-Object System.Drawing.Point(14, 306)
$lblDrv.Anchor = 'Bottom, Left'
$lblDrv.AutoSize = $true
$pnlStep1.Controls.Add($lblDrv)

$cmbDriver = New-Object System.Windows.Forms.ComboBox
$cmbDriver.DropDownStyle = 'DropDownList'
$cmbDriver.Location = New-Object System.Drawing.Point(188, 303)
$cmbDriver.Size = New-Object System.Drawing.Size(530, 25)
$cmbDriver.Anchor = 'Bottom, Left, Right'
$pnlStep1.Controls.Add($cmbDriver)

$btnInstallDrv = New-Object System.Windows.Forms.Button
$btnInstallDrv.Text = 'Install Driver...'
$btnInstallDrv.Location = New-Object System.Drawing.Point(728, 301)
$btnInstallDrv.Size = New-Object System.Drawing.Size(139, 29)
$btnInstallDrv.Anchor = 'Bottom, Right'
$btnInstallDrv.FlatStyle = 'Flat'
$btnInstallDrv.BackColor = $C_BTN_NEUTRAL
$btnInstallDrv.ForeColor = $C_TEXT
$btnInstallDrv.FlatAppearance.BorderColor = $C_BORDER
$btnInstallDrv.Cursor = [System.Windows.Forms.Cursors]::Hand
$pnlStep1.Controls.Add($btnInstallDrv)

# --- 4. CARD STEP 2: PILIH DOKUMEN (OPSIONAL) ---
$pnlStep2 = New-Object System.Windows.Forms.Panel
$pnlStep2.Location = New-Object System.Drawing.Point(16, 438)
$pnlStep2.Size = New-Object System.Drawing.Size(882, 102)
$pnlStep2.Anchor = 'Bottom, Left, Right'
$pnlStep2.BackColor = $C_CARD
$pnlStep2.BorderStyle = 'FixedSingle'
$form.Controls.Add($pnlStep2)

$lblSec2 = New-Object System.Windows.Forms.Label
$lblSec2.Text = '2. Dokumen untuk Cetak Cepat (Opsional - Bisa Drag & Drop File ke Jendela Ini)'
$lblSec2.Font = $F_SEC
$lblSec2.ForeColor = $C_NAVY
$lblSec2.Location = New-Object System.Drawing.Point(14, 11)
$lblSec2.AutoSize = $true
$pnlStep2.Controls.Add($lblSec2)

$txtFile = New-Object System.Windows.Forms.TextBox
$txtFile.Location = New-Object System.Drawing.Point(14, 38)
$txtFile.Size = New-Object System.Drawing.Size(650, 25)
$txtFile.Anchor = 'Top, Left, Right'
$txtFile.AllowDrop = $true
$pnlStep2.Controls.Add($txtFile)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = 'Pilih File...'
$btnBrowse.Location = New-Object System.Drawing.Point(674, 36)
$btnBrowse.Size = New-Object System.Drawing.Size(102, 28)
$btnBrowse.Anchor = 'Top, Right'
$btnBrowse.FlatStyle = 'Flat'
$btnBrowse.BackColor = $C_BTN_NEUTRAL
$btnBrowse.ForeColor = $C_TEXT
$btnBrowse.FlatAppearance.BorderColor = $C_BORDER
$btnBrowse.Cursor = [System.Windows.Forms.Cursors]::Hand
$pnlStep2.Controls.Add($btnBrowse)

$btnClearFile = New-Object System.Windows.Forms.Button
$btnClearFile.Text = 'Bersihkan'
$btnClearFile.Location = New-Object System.Drawing.Point(782, 36)
$btnClearFile.Size = New-Object System.Drawing.Size(85, 28)
$btnClearFile.Anchor = 'Top, Right'
$btnClearFile.FlatStyle = 'Flat'
$btnClearFile.BackColor = $C_BTN_NEUTRAL
$btnClearFile.ForeColor = $C_MUTED
$btnClearFile.FlatAppearance.BorderColor = $C_BORDER
$btnClearFile.Cursor = [System.Windows.Forms.Cursors]::Hand
$pnlStep2.Controls.Add($btnClearFile)

$lblFileHint = New-Object System.Windows.Forms.Label
$lblFileHint.Text = 'Tips: Jika ingin atur halaman tertentu atau ukuran kertas (A4/F4/A3), cukup klik "Pasang Printer ke Windows" lalu cetak normal lewat Ctrl+P.'
$lblFileHint.Font = $F_SMALL
$lblFileHint.ForeColor = $C_MUTED
$lblFileHint.Location = New-Object System.Drawing.Point(14, 72)
$lblFileHint.Size = New-Object System.Drawing.Size(852, 20)
$lblFileHint.Anchor = 'Top, Left, Right'
$pnlStep2.Controls.Add($lblFileHint)

# --- 5. ACTION BAR BAWAH ---
$btnQueue = New-Object System.Windows.Forms.Button
$btnQueue.Text = 'Buka Antrean / Setting'
$btnQueue.Location = New-Object System.Drawing.Point(16, 554)
$btnQueue.Size = New-Object System.Drawing.Size(162, 38)
$btnQueue.Anchor = 'Bottom, Left'
$btnQueue.FlatStyle = 'Flat'
$btnQueue.BackColor = $C_CARD
$btnQueue.ForeColor = $C_TEXT
$btnQueue.FlatAppearance.BorderColor = $C_BORDER
$btnQueue.Cursor = [System.Windows.Forms.Cursors]::Hand
$form.Controls.Add($btnQueue)

$btnRemove = New-Object System.Windows.Forms.Button
$btnRemove.Text = 'Hapus Printer'
$btnRemove.Location = New-Object System.Drawing.Point(188, 554)
$btnRemove.Size = New-Object System.Drawing.Size(120, 38)
$btnRemove.Anchor = 'Bottom, Left'
$btnRemove.FlatStyle = 'Flat'
$btnRemove.BackColor = $C_RED_BG
$btnRemove.ForeColor = $C_RED_TEXT
$btnRemove.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(254, 202, 202)
$btnRemove.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnRemove.Enabled = $false
$form.Controls.Add($btnRemove)

$btnInstallOnly = New-Object System.Windows.Forms.Button
$btnInstallOnly.Text = 'Pasang Printer ke Windows'
$btnInstallOnly.Font = $F_BTN
$btnInstallOnly.Location = New-Object System.Drawing.Point(480, 554)
$btnInstallOnly.Size = New-Object System.Drawing.Size(204, 38)
$btnInstallOnly.Anchor = 'Bottom, Right'
$btnInstallOnly.FlatStyle = 'Flat'
$btnInstallOnly.BackColor = $C_NAVY
$btnInstallOnly.ForeColor = [System.Drawing.Color]::White
$btnInstallOnly.FlatAppearance.BorderSize = 0
$btnInstallOnly.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnInstallOnly.Enabled = $false
$form.Controls.Add($btnInstallOnly)

$btnPrintNow = New-Object System.Windows.Forms.Button
$btnPrintNow.Text = 'Pasang && Langsung Print'
$btnPrintNow.Font = $F_BTN
$btnPrintNow.Location = New-Object System.Drawing.Point(694, 554)
$btnPrintNow.Size = New-Object System.Drawing.Size(204, 38)
$btnPrintNow.Anchor = 'Bottom, Right'
$btnPrintNow.FlatStyle = 'Flat'
$btnPrintNow.BackColor = $C_GREEN
$btnPrintNow.ForeColor = [System.Drawing.Color]::White
$btnPrintNow.FlatAppearance.BorderSize = 0
$btnPrintNow.Cursor = [System.Windows.Forms.Cursors]::Hand
$btnPrintNow.Enabled = $false
$form.Controls.Add($btnPrintNow)

# ----------------------------------------------------------------------------
# STATE APLIKASI & FUNGSI RENDER UI (CACHE LOKAL AGAR UI RESPONSIF 0ms)
# ----------------------------------------------------------------------------
$script:allDiscovered   = @()
$script:localDrivers    = @()
$script:installedLookup = @()
$script:scanPs          = $null
$script:scanHandle      = $null
$script:scanSync        = [System.Collections.Hashtable]::Synchronized(@{ Status = '' })
$script:activeNet       = $null

$tip = New-Object System.Windows.Forms.ToolTip
$tip.SetToolTip($btnInstallOnly, 'Pasang printer ke Windows agar bisa dipilih lewat Ctrl+P di Word, Excel, PDF, atau Chrome.')
$tip.SetToolTip($btnPrintNow, 'Otomatis pasang printer (jika belum ada) lalu langsung cetak file yang dipilih.')
$tip.SetToolTip($btnQueue, 'Buka jendela antrean cetak atau pengaturan ukuran kertas printer terpilih.')
$tip.SetToolTip($btnRemove, 'Hapus printer jaringan yang sudah terpasang di laptop ini beserta port-nya.')
$tip.SetToolTip($btnAddManual, 'Tambahkan IP atau hostname printer secara manual jika berada di subnet lain.')

if ($env:QP_DROP -and (Test-Path -LiteralPath $env:QP_DROP -PathType Leaf)) {
    $txtFile.Text = $env:QP_DROP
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
    $hasSel = ($lvPrinters.SelectedItems.Count -gt 0)
    $item = if ($hasSel) { $lvPrinters.SelectedItems[0].Tag } else { $null }
    $hasFile = ($txtFile.Text.Trim() -ne '')

    $btnInstallOnly.Enabled = $hasSel -and ($item.Mode -ne 'OFFLINE')
    $btnPrintNow.Enabled    = $hasSel -and $hasFile -and ($item.Mode -ne 'OFFLINE')

    if ($item) {
        $inst = Match-InstalledPrinter -Item $item -InstalledList $script:installedLookup
        $btnRemove.Enabled = ($null -ne $inst)
        if ($item.Mode -eq 'OFFLINE') {
            $btnInstallOnly.Text = 'PC / Printer Offline'
            $btnPrintNow.Text = 'Sedang Offline'
        } elseif ($inst) {
            $btnInstallOnly.Text = 'Sudah Terpasang'
            $btnPrintNow.Text = 'Langsung Print File'
        } else {
            $btnInstallOnly.Text = 'Pasang Printer ke Windows'
            $btnPrintNow.Text = 'Pasang && Langsung Print'
        }
    } else {
        $btnRemove.Enabled = $false
        $btnInstallOnly.Text = 'Pasang Printer ke Windows'
        $btnPrintNow.Text = 'Pasang && Langsung Print'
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
    if ($lvPrinters.SelectedItems.Count -gt 0 -and $lvPrinters.SelectedItems[0].Tag) {
        $pt = $lvPrinters.SelectedItems[0].Tag
        $prevKey = "$($pt.Mode)|$($pt.IP)|$($pt.Queue)|$($pt.DisplayName)"
    }

    # Gabungkan hasil scan online + printer jaringan (LPR_/IP_) yang sudah terpasang tapi sedang offline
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

    $lvPrinters.BeginUpdate()
    $lvPrinters.Items.Clear()
    $shown = 0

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

        $lvi = New-Object System.Windows.Forms.ListViewItem($it.DisplayName)
        [void]$lvi.SubItems.Add($it.RouteLabel)
        [void]$lvi.SubItems.Add($hostDisp)
        [void]$lvi.SubItems.Add($drvText)
        [void]$lvi.SubItems.Add($statusText)
        $lvi.UseItemStyleForSubItems = $false
        $lvi.Tag = $it
        if ($shown % 2 -eq 1) {
            $lvi.BackColor = $C_ROW_ALT
            foreach ($si in $lvi.SubItems) { $si.BackColor = $C_ROW_ALT }
        }
        if ($statusText -eq 'Sudah Terpasang' -or $statusText -eq 'Siap Dipakai') {
            $lvi.SubItems[4].ForeColor = $C_GREEN_TEXT
            $lvi.SubItems[4].Font = $F_BTN
        } elseif ($statusText -eq 'Terpasang (Offline)') {
            $lvi.SubItems[4].ForeColor = $C_RED_TEXT
        } elseif ($statusText -eq 'Butuh Driver' -or $statusText -eq 'SMB (Cek Izin)') {
            $lvi.SubItems[4].ForeColor = $C_AMBER_TEXT
        }

        [void]$lvPrinters.Items.Add($lvi)
        $curKey = "$($it.Mode)|$($it.IP)|$($it.Queue)|$($it.DisplayName)"
        if ($prevKey -and $curKey -eq $prevKey) {
            $lvi.Selected = $true
        }
        $shown++
    }
    $lvPrinters.EndUpdate()

    if ($shown -eq 0) {
        $lblListState.Visible = $true
        if ($combined.Count -eq 0) {
            $lblListState.Text = "Belum ada printer LAN/Wi-Fi (9100) atau PC LPD (515) ditemukan di subnet ini.`r`nPastikan tersambung ke Wi-Fi kantor, matikan VPN, atau klik '+ Tambah Manual' / centang 'Sertakan PC SMB saja'."
        } else {
            $lblListState.Text = "Tidak ada printer yang cocok dengan kata kunci '$($txtFilter.Text.Trim())'."
        }
    } else {
        $lblListState.Visible = $false
        if ($lvPrinters.SelectedItems.Count -eq 0) {
            $lvPrinters.Items[0].Selected = $true
        }
    }

    $selTag = if ($lvPrinters.SelectedItems.Count -gt 0) { $lvPrinters.SelectedItems[0].Tag } else { $null }
    Refresh-DriverDropdown -SelectedItem $selTag
    Update-ActionButtons
}

# ----------------------------------------------------------------------------
# TIMER & PENGELOLAAN SCAN ASYNC
# ----------------------------------------------------------------------------
$scanTimer = New-Object System.Windows.Forms.Timer
$scanTimer.Interval = 180

function Start-NetworkScan {
    if ($script:scanPs) { return }
    $script:activeNet = Get-ActiveNetworkInfo
    if (-not $script:activeNet) {
        $lblNetInfo.Text = 'Jaringan tidak terdeteksi (Wi-Fi / LAN belum tersambung)'
        $lblStatus.Text = 'Error: Tidak ada adapter Wi-Fi atau LAN IPv4 aktif.'
        $lblStatus.ForeColor = $C_RED_TEXT
        $lblListState.Visible = $true
        $lblListState.Text = 'Tidak ada koneksi Wi-Fi / LAN aktif. Sambungkan ke jaringan kantor lalu klik Scan Ulang (F5).'
        return
    }

    $lblNetInfo.Text = "Jaringan: $($script:activeNet.ProfileName) ($($script:activeNet.AdapterName)) | IP: $($script:activeNet.IP)/$($script:activeNet.Prefix)"
    $btnScan.Enabled = $false
    $chkSmb.Enabled  = $false
    $prgScan.Visible = $true
    $lblStatus.ForeColor = $C_TEXT
    $script:scanSync.Status = "Memulai pemindaian jaringan $($script:activeNet.IP)/$($script:activeNet.Prefix)..."
    $lblStatus.Text = $script:scanSync.Status
    if ($lvPrinters.Items.Count -eq 0) {
        $lblListState.Visible = $true
        $lblListState.Text = "Sedang memindai printer LAN/Wi-Fi & PC LPD di jaringan kantor...`r`nHarap tunggu beberapa detik."
    }

    $ps = [PowerShell]::Create()
    [void]$ps.AddScript($SCANNER_SCRIPT).AddArgument($script:activeNet.IP).AddArgument($script:activeNet.Prefix).AddArgument([bool]$chkSmb.Checked).AddArgument($script:scanSync)
    $script:scanPs = $ps
    $script:scanHandle = $ps.BeginInvoke()
    $scanTimer.Start()
}

$scanTimer.Add_Tick({
    if (-not $script:scanPs) {
        $scanTimer.Stop()
        return
    }
    if ($script:scanSync.Status) {
        $lblStatus.Text = $script:scanSync.Status
    }
    if ($script:scanHandle.IsCompleted) {
        $scanTimer.Stop()
        try {
            $out = $script:scanPs.EndInvoke($script:scanHandle)
            $script:allDiscovered = @($out | Sort-Object @{ Expression = { if ($_.Mode -eq 'LAN') { 0 } elseif ($_.Mode -eq 'LPR') { 1 } else { 2 } } }, DisplayName)
        } catch {
            $script:allDiscovered = @()
            $lblStatus.ForeColor = $C_RED_TEXT
            $lblStatus.Text = "Scan gagal: $($_.Exception.Message)"
        } finally {
            try { $script:scanPs.Dispose() } catch {}
            $script:scanPs = $null
            $script:scanHandle = $null
        }
        $prgScan.Visible = $false
        $btnScan.Enabled = $true
        $chkSmb.Enabled  = $true
        Render-PrinterList -ReloadLocal:$true
        $lanCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LAN' }).Count
        $lprCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LPR' }).Count
        $smbCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'SMB' }).Count
        $lblStatus.ForeColor = $C_GREEN_TEXT
        $lblStatus.Text = "Scan selesai: ditemukan $($script:allDiscovered.Count) printer ($lanCnt LAN/Wi-Fi, $lprCnt PC LPR 515" + $(if ($smbCnt -gt 0) { ", $smbCnt PC SMB" } else { '' }) + ').'
    }
})

# ----------------------------------------------------------------------------
# EVENT HANDLER SEMUA KONTROL INTERAKTIF
# ----------------------------------------------------------------------------
$btnScan.Add_Click({ Start-NetworkScan })
$chkSmb.Add_CheckedChanged({ Start-NetworkScan })
$txtFilter.Add_TextChanged({ Render-PrinterList })

$lvPrinters.Add_SelectedIndexChanged({
    $selTag = if ($lvPrinters.SelectedItems.Count -gt 0) { $lvPrinters.SelectedItems[0].Tag } else { $null }
    Refresh-DriverDropdown -SelectedItem $selTag
    Update-ActionButtons
})

$txtFile.Add_TextChanged({ Update-ActionButtons })

# Drag & Drop di Form dan TextBox
$onDragEnter = {
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) {
        $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy
    }
}
$onDragDrop = {
    param($s, $e)
    $files = $e.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop)
    if ($files -and $files.Count -gt 0 -and (Test-Path -LiteralPath $files[0] -PathType Leaf)) {
        $txtFile.Text = $files[0]
        $lblStatus.ForeColor = $C_TEXT
        $lblStatus.Text = "Dokumen dipilih: $([IO.Path]::GetFileName($files[0]))"
    }
}
$form.Add_DragEnter($onDragEnter)
$form.Add_DragDrop($onDragDrop)
$txtFile.Add_DragEnter($onDragEnter)
$txtFile.Add_DragDrop($onDragDrop)

$btnBrowse.Add_Click({
    $ofd = New-Object System.Windows.Forms.OpenFileDialog
    $ofd.Title = 'Pilih Dokumen yang Akan Dicetak'
    $ofd.Filter = 'Dokumen Cetak (*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.txt;*.rtf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff)|*.pdf;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.txt;*.rtf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff|Semua File (*.*)|*.*'
    if ($ofd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
        $txtFile.Text = $ofd.FileName
        $lblStatus.ForeColor = $C_TEXT
        $lblStatus.Text = "Dokumen dipilih: $([IO.Path]::GetFileName($ofd.FileName))"
    }
})

$btnClearFile.Add_Click({
    $txtFile.Text = ''
    $lblStatus.ForeColor = $C_TEXT
    $lblStatus.Text = 'Pilihan dokumen dikosongkan.'
})

$btnAddManual.Add_Click({
    $mItem = Show-ManualAddDialog -OwnerForm $form
    if ($mItem) {
        $script:allDiscovered = @($mItem) + @($script:allDiscovered)
        Render-PrinterList
        if ($lvPrinters.Items.Count -gt 0) {
            $lvPrinters.Items[0].Selected = $true
        }
        $lblStatus.ForeColor = $C_TEXT
        $lblStatus.Text = "Target manual ditambahkan ke daftar: $($mItem.DisplayName) ($($mItem.IP))."
    }
})

$btnInstallDrv.Add_Click({
    $hint = ''
    if ($lvPrinters.SelectedItems.Count -gt 0) {
        $it = $lvPrinters.SelectedItems[0].Tag
        $hint = if ($it.RemoteDriver) { $it.RemoteDriver } else { $it.DisplayName }
    }
    Show-InstallDriverDialog -OwnerForm $form -HintName $hint
    Render-PrinterList -ReloadLocal:$true
})

$btnQueue.Add_Click({
    if ($lvPrinters.SelectedItems.Count -gt 0) {
        $it = $lvPrinters.SelectedItems[0].Tag
        $inst = Match-InstalledPrinter -Item $it -InstalledList $script:installedLookup
        if ($inst) {
            Start-Process -FilePath 'rundll32.exe' -ArgumentList ('printui.dll,PrintUIEntry /o /n "' + $inst.Name + '"')
            return
        }
    }
    Start-Process -FilePath 'control.exe' -ArgumentList 'printers'
})

$btnRemove.Add_Click({
    if ($lvPrinters.SelectedItems.Count -eq 0) { return }
    $it = $lvPrinters.SelectedItems[0].Tag
    $inst = Match-InstalledPrinter -Item $it -InstalledList $script:installedLookup
    if (-not $inst) { return }

    $ask = [System.Windows.Forms.MessageBox]::Show($form, "Hapus printer '$($inst.Name)' dari laptop ini?", 'Konfirmasi Hapus Printer', 'YesNo', 'Question')
    if ($ask -ne [System.Windows.Forms.DialogResult]::Yes) { return }

    try {
        $portToClean = $inst.PortName
        Remove-Printer -Name $inst.Name -ErrorAction Stop
        if ($portToClean -match '^(LPR_|IP_)') {
            $stillUsed = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -eq $portToClean })
            if ($stillUsed.Count -eq 0) {
                Remove-PrinterPort -Name $portToClean -ErrorAction SilentlyContinue
            }
        }
        $lblStatus.ForeColor = $C_GREEN_TEXT
        $lblStatus.Text = "Printer '$($inst.Name)' berhasil dihapus."
        Render-PrinterList -ReloadLocal:$true
    } catch {
        [System.Windows.Forms.MessageBox]::Show($form, "Gagal menghapus printer: $($_.Exception.Message)", 'Error', 'OK', 'Error') | Out-Null
    }
})

$btnInstallOnly.Add_Click({
    if ($lvPrinters.SelectedItems.Count -eq 0) { return }
    $it = $lvPrinters.SelectedItems[0].Tag
    $selDrv = if ($cmbDriver.SelectedItem) { [string]$cmbDriver.SelectedItem } else { '' }
    if ($selDrv -like '(Belum ada driver*') { $selDrv = '' }

    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $lblStatus.ForeColor = $C_TEXT
    $lblStatus.Text = "Memasang printer '$($it.DisplayName)'..."
    [System.Windows.Forms.Application]::DoEvents()

    $res = Install-NetworkPrinter -Item $it -SelectedDriver $selDrv
    $form.Cursor = [System.Windows.Forms.Cursors]::Default

    if ($res.Ok) {
        $lblStatus.ForeColor = $C_GREEN_TEXT
        $lblStatus.Text = $res.Message
        Render-PrinterList -ReloadLocal:$true
        [System.Windows.Forms.MessageBox]::Show($form, "$($res.Message)`r`n`r`nSekarang Anda bisa menekan Ctrl+P dari Word, Excel, PDF, atau Chrome lalu pilih:`r`n$($res.PrinterName)", 'Printer Siap Dipakai', 'OK', 'Information') | Out-Null
    } else {
        $lblStatus.ForeColor = $C_RED_TEXT
        $lblStatus.Text = $res.Message
        [System.Windows.Forms.MessageBox]::Show($form, $res.Message, 'Gagal Memasang Printer', 'OK', 'Error') | Out-Null
    }
})

$btnPrintNow.Add_Click({
    if ($lvPrinters.SelectedItems.Count -eq 0) { return }
    $fp = $txtFile.Text.Trim()
    if (-not $fp -or -not (Test-Path -LiteralPath $fp -PathType Leaf)) {
        [System.Windows.Forms.MessageBox]::Show($form, 'Pilih file dokumen yang valid terlebih dahulu.', 'Dokumen Belum Dipilih', 'OK', 'Warning') | Out-Null
        return
    }
    $it = $lvPrinters.SelectedItems[0].Tag
    $selDrv = if ($cmbDriver.SelectedItem) { [string]$cmbDriver.SelectedItem } else { '' }
    if ($selDrv -like '(Belum ada driver*') { $selDrv = '' }

    $confirmMsg = "Kirim dokumen berikut ke printer sekarang?`r`n`r`nDokumen : $([IO.Path]::GetFileName($fp))`r`nPrinter  : $($it.DisplayName) ($($it.IP))`r`n`r`nCatatan: Cetak cepat akan mencetak seluruh halaman sesuai pengaturan kertas default printer."
    $ans = [System.Windows.Forms.MessageBox]::Show($form, $confirmMsg, 'Konfirmasi Cetak Cepat', 'YesNo', 'Question')
    if ($ans -ne [System.Windows.Forms.DialogResult]::Yes) { return }

    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $lblStatus.ForeColor = $C_TEXT
    $lblStatus.Text = "Menyiapkan printer '$($it.DisplayName)'..."
    [System.Windows.Forms.Application]::DoEvents()

    $instRes = Install-NetworkPrinter -Item $it -SelectedDriver $selDrv
    if (-not $instRes.Ok) {
        $form.Cursor = [System.Windows.Forms.Cursors]::Default
        $lblStatus.ForeColor = $C_RED_TEXT
        $lblStatus.Text = $instRes.Message
        [System.Windows.Forms.MessageBox]::Show($form, $instRes.Message, 'Gagal Menyiapkan Printer', 'OK', 'Error') | Out-Null
        return
    }

    Render-PrinterList -ReloadLocal:$true
    $lblStatus.Text = "Mengirim dokumen ke '$($instRes.PrinterName)'..."
    [System.Windows.Forms.Application]::DoEvents()

    $prtRes = Send-DocumentToPrinter -FilePath $fp -PrinterName $instRes.PrinterName
    $form.Cursor = [System.Windows.Forms.Cursors]::Default

    if ($prtRes.Ok) {
        $lblStatus.ForeColor = $C_GREEN_TEXT
        $lblStatus.Text = $prtRes.Message
        $icon = if ($prtRes.OpenedFallback) { 'Information' } else { 'Information' }
        [System.Windows.Forms.MessageBox]::Show($form, $prtRes.Message, 'Cetak Cepat', 'OK', $icon) | Out-Null
    } else {
        $lblStatus.ForeColor = $C_RED_TEXT
        $lblStatus.Text = $prtRes.Message
        [System.Windows.Forms.MessageBox]::Show($form, $prtRes.Message, 'Gagal Mencetak', 'OK', 'Error') | Out-Null
    }
})

# Shortcut Keyboard (F5 = Scan Ulang)
$form.Add_KeyDown({
    param($s, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::F5 -and $btnScan.Enabled) {
        Start-NetworkScan
        $e.Handled = $true
    }
})

# Bersihkan runspace saat form ditutup
$form.Add_FormClosing({
    $scanTimer.Stop()
    if ($script:scanPs) {
        try { $script:scanPs.BeginStop($null, $null) } catch {}
        try { $script:scanPs.Dispose() } catch {}
        $script:scanPs = $null
    }
})

$form.Add_Shown({
    $form.Activate()
    Start-NetworkScan
})

[void][System.Windows.Forms.Application]::Run($form)
