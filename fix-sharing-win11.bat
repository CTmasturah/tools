@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Fix File Sharing Windows 11 - All-in-One Office Toolkit

:: ============================================================================
:: CEK HAK AKSES ADMINISTRATOR
:: ============================================================================
net session >nul 2>&1
if %errorlevel% NEQ 0 (
    echo.
    echo ========================================================================
    echo  [!] HARUS DIJALANKAN SEBAGAI ADMINISTRATOR
    echo ========================================================================
    echo  Klik kanan file "fix-sharing-win11.bat" lalu pilih:
    echo  --^> Run as administrator
    echo.
    pause
    exit /b 1
)

set "DETECTED_IP="

:MENU
cls
echo ========================================================================
echo   PERBAIKAN FILE SHARING KHUSUS WINDOWS 11 (TERMASUK WIN 11 24H2)
echo ========================================================================
echo.
echo   [1] Perbaikan Lengkap PC/Laptop Client Win 11 (Tinggal Jalankan!)
echo       - Ubah profil Wi-Fi/LAN ke Private
echo       - Aktifkan binding Client Microsoft Networks ^& NetBIOS adapter
echo       - Nyalakan service pencarian, SMB, DNS, ^& sinkronisasi jam (w32time)
echo       - Buka Firewall File Sharing ^& Network Discovery (Private/Domain)
echo       - Buka blokir Win 11 24H2 (Guest Logon/SMB Signing) ^& reset cache
echo       - Deteksi otomatis pemblokir (VPN/AV/DNS Publik) ^& scan IP server
echo.
echo   [2] Sambungkan Folder Sharing Permanen ke This PC (Drive Z:)
echo       - Pakai IP terdeteksi otomatis atau scan ulang jika belum tahu IP
echo       - Tes ping, bersihkan kredensial lama, simpan login, ^& Map Drive
echo.
echo   [3] Pengaturan di PC Server (Anti Auto-Disconnect ^& Cek Sesi)
echo       - Jalankan ini di PC yang MEMBAGIKAN folder
echo.
echo   [4] Cek Status ^& Diagnostik Lengkap (IP, Binding, SMB, Firewall, VPN)
echo.
echo   [5] Kembalikan Pengaturan SMB Default Win 11 (Rollback)
echo.
echo   [6] Solusi Lanjutan (WSAEACCES / Terblokir Lagi / Reset DNS / SMB 1.0)
echo       - Bersihkan sesi macet, buka rule Block, reset DNS DHCP, ^& SMB 1.0
echo.
echo   [0] Keluar
echo ========================================================================
set "PILIH="
set /p "PILIH=Pilih menu [0-6]: "

if "%PILIH%"=="1" goto FIX_WIN11_CLIENT
if "%PILIH%"=="2" goto MAP_DRIVE
if "%PILIH%"=="3" goto FIX_SERVER
if "%PILIH%"=="4" goto DIAGNOSTIK
if "%PILIH%"=="5" goto ROLLBACK
if "%PILIH%"=="6" goto FIX_WSAEACCES
if "%PILIH%"=="0" goto KELUAR
echo.
echo [!] Pilihan tidak valid.
timeout /t 2 >nul
goto MENU

:: ============================================================================
:: [1] PERBAIKAN LENGKAP WINDOWS 11 CLIENT (NON-VPN + 24H2 + BINDING + SCAN)
:: ============================================================================
:FIX_WIN11_CLIENT
cls
echo ========================================================================
echo  [1] MENJALANKAN PERBAIKAN LENGKAP WINDOWS 11 FILE SHARING...
echo ========================================================================
echo.

echo [1/7] Mengubah profil jaringan aktif (Wi-Fi/LAN) menjadi Private...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Where-Object {$_.NetworkCategory -ne 'DomainAuthenticated'} | Set-NetConnectionProfile -NetworkCategory Private" 2>nul
echo       Selesai.

echo [2/7] Mengaktifkan binding Client for Microsoft Networks ^& NetBIOS...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'TAP|TUN|Tunnel|ProTUN|Proton|WireGuard|WARP|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale|Hamachi|Radmin|Virtual|Hyper-V|VMware|VirtualBox' } | ForEach-Object { Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_msclient' -ErrorAction SilentlyContinue; Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_server' -ErrorAction SilentlyContinue }; Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' -ErrorAction SilentlyContinue | Where-Object { $_.TcpipNetbiosOptions -eq 2 } | Invoke-CimMethod -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = [uint32]1 } -ErrorAction SilentlyContinue | Out-Null" 2>nul
echo       Selesai (ms_msclient, ms_server, ^& NetBIOS over TCP/IP aktif).

echo [3/7] Mengaktifkan service pencarian jaringan, SMB, ^& sinkronisasi jam...
for %%S in (fdPHost FDResPub SSDPSRV upnphost LanmanWorkstation lmhosts Dnscache w32time) do (
    sc config %%S start= auto >nul 2>&1
    net start %%S >nul 2>&1
)
w32tm /resync /nowait >nul 2>&1
echo       Selesai (service berjalan otomatis ^& waktu Windows disinkronkan).

echo [4/7] Mengizinkan File ^& Printer Sharing + Network Discovery di Firewall...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul
echo       Selesai (Firewall ^& Antivirus tetap aktif melindungi PC).

echo [5/7] Membuka blokir Win 11 24H2 (Guest/SMB Signing) ^& flush DNS/NetBIOS...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force; Set-SmbClientConfiguration -RequireSecuritySignature $false -Force" 2>nul
reg add "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" /v AllowInsecureGuestAuth /t REG_DWORD /d 1 /f >nul 2>&1
ipconfig /flushdns >nul 2>&1
nbtstat -RR >nul 2>&1
echo       Selesai (SMB Client, AllowInsecureGuestAuth = 1, DNS ^& NetBIOS bersih).

echo [6/7] Memeriksa pemblokir lokal (VPN/ProTUN, AV Pihak 3, DNS Publik, Block)...
call :CEK_PEMBLOKIR_LOKAL

echo [7/7] Mendeteksi otomatis IP PC Server sharing di jaringan lokal...
call :SCAN_SMB_SERVERS

echo.
echo ========================================================================
echo  [OK] KONFIGURASI WINDOWS 11 SELESAI!
if not "%DETECTED_IP%"=="" (
    echo  Server SMB terdeteksi otomatis: %DETECTED_IP%
)
echo  Catatan:
echo   - Jika baru membuka blokir Win 11 24H2 pertama kali, RESTART PC 1x.
echo   - Jika di atas muncul peringatan VPN/DNS Publik/Rule Block, atasi dulu
echo     (matikan VPN atau jalankan Opsi [6] untuk solusi lanjutan).
echo ========================================================================
echo.
set "LANJUT_MAP="
set /p "LANJUT_MAP=Mau langsung sambungkan folder sharing sekarang? (Y/N): "
if /i "%LANJUT_MAP%"=="Y" goto MAP_DRIVE
pause
goto MENU

:: ============================================================================
:: SUBROUTINE: DETEKSI PEMBLOKIR LOKAL (AV, FIREWALL, VPN/PROTUN, DNS PUBLIK)
:: ============================================================================
:CEK_PEMBLOKIR_LOKAL
powershell -NoProfile -ExecutionPolicy Bypass -Command "$warn = 0; $avs = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows Defender' }); $fws = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName FirewallProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows' }); if ($avs.Count -gt 0 -or $fws.Count -gt 0) { $warn++; $names = @($avs + $fws | Select-Object -ExpandProperty displayName -Unique) -join ', '; Write-Output ('      [!] Terdeteksi Security/AV Pihak ke-3: ' + $names); Write-Output '          Solusi: Ubah jaringan kantor ke Trusted/Private di pengaturan AV/Firewall tersebut.' }; $blockOut = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.DefaultOutboundAction -eq 'Block' }); if ($blockOut.Count -gt 0) { $warn++; $pNames = ($blockOut | Select-Object -ExpandProperty Name) -join ', '; Write-Output ('      [!] Firewall DefaultOutboundAction=Block aktif pada profil: ' + $pNames); Write-Output '          Solusi: Jalankan Opsi [6] untuk membuka trafik keluar Private.' }; $portRules = @(Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','21') -or $_.LocalPort -in @('445','21') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' }); if ($portRules.Count -gt 0) { $warn++; $rNames = ($portRules | Select-Object -ExpandProperty DisplayName -Unique) -join ', '; Write-Output ('      [!] Ada rule Firewall Block di port 445/21: ' + $rNames); Write-Output '          Solusi: Jalankan Opsi [6] untuk menonaktifkan rule pemblokir port 445/21.' }; $vpns = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and ($_.InterfaceDescription -match 'ProTUN|Proton|Tunnel|NordLynx|Mullvad|Surfshark|Cloudflare|WARP|WireGuard|TAP|TUN|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale|Hamachi|Radmin' -or $_.Name -match 'VPN|ProTUN|Tunnel|WARP|WireGuard|Tailscale|ZeroTier') }); if ($vpns.Count -gt 0) { $warn++; $vNames = ($vpns | ForEach-Object { $_.Name + ' (' + $_.InterfaceDescription + ')' }) -join '; '; Write-Output ('      [!] VPN / Tunnel Aktif Terdeteksi: ' + $vNames); Write-Output '          Solusi: Disconnect VPN atau aktifkan Allow LAN Connections di aplikasi VPN.' }; $pubDns = @(); Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|VPN|WARP|WireGuard' } | ForEach-Object { $dnsList = (Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses; if ($dnsList | Where-Object { $_ -in @('8.8.8.8','8.8.4.4','1.1.1.1','1.0.0.1','9.9.9.9') }) { $pubDns += ($_.Name + ': ' + ($dnsList -join ',')) } }; if ($pubDns.Count -gt 0) { $warn++; Write-Output ('      [!] Adapter memakai DNS Publik manual (' + ($pubDns -join '; ') + ')'); Write-Output '          Efek: Akses \\NAMA-PC kadang gagal (0x80070035). Solusi: Reset DNS ke DHCP di Opsi [6] atau pakai IP.' }; if ($warn -eq 0) { Write-Output '      [OK] Tidak ada pemblokir lokal (AV/VPN/Firewall/DNS aman).' }"
exit /b 0

:: ============================================================================
:: SUBROUTINE: DETEKSI OTOMATIS SERVER FILE SHARING (SMB 445 + FALLBACK FTP 21)
:: ============================================================================
:SCAN_SMB_SERVERS
set "DETECTED_IP="
set "SCAN_OUT=%TEMP%\last_detected_smb_ip.txt"
del /q "%SCAN_OUT%" >nul 2>&1

powershell -NoProfile -ExecutionPolicy Bypass -Command "$out = $env:SCAN_OUT; $rt = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1; $ipObj = $null; if ($rt) { $ipObj = Get-NetIPAddress -InterfaceIndex $rt.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 }; if (-not $ipObj) { $ipObj = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 }; if (-not $ipObj) { Write-Output '      [!] IP lokal tidak ditemukan. Pastikan Wi-Fi / kabel LAN tersambung.'; exit 0 }; $localIp = $ipObj.IPAddress; $plen = [int]$ipObj.PrefixLength; $ownIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | ForEach-Object { $_.IPAddress }); $parts = $localIp.Split('.'); $p01 = $parts[0] + '.' + $parts[1]; $oct3 = [int]$parts[2]; $targets = @(); if ($plen -gt 24 -and $plen -le 30) { $bs = [int][Math]::Pow(2, 32 - $plen); $nb = [int]([Math]::Floor([int]$parts[3] / $bs) * $bs); $f4 = $nb + 1; $l4 = $nb + $bs - 2; foreach ($n in $f4..$l4) { $ip = $p01 + '.' + $oct3 + '.' + $n; if ($ownIps -notcontains $ip) { $targets += $ip } } } elseif ($plen -ge 21 -and $plen -lt 24) { $nb3 = [int][Math]::Pow(2, 24 - $plen); $base3 = [int]([Math]::Floor($oct3 / $nb3) * $nb3); $end3 = $base3 + $nb3 - 1; foreach ($b in $base3..$end3) { $s4 = if ($b -eq $base3) { 1 } else { 0 }; $e4 = if ($b -eq $end3) { 254 } else { 255 }; foreach ($n in $s4..$e4) { $ip = $p01 + '.' + $b + '.' + $n; if ($ownIps -notcontains $ip) { $targets += $ip } } } } else { $blks = @($oct3); if ($oct3 -ne 0 -and $plen -lt 21) { $blks = @(0, $oct3) }; foreach ($b in $blks) { foreach ($n in 1..254) { $ip = $p01 + '.' + $b + '.' + $n; if ($ownIps -notcontains $ip) { $targets += $ip } } } }; $rangeLabel = if ($targets.Count -gt 0) { $targets[0] + ' s/d ' + $targets[$targets.Count - 1] } else { '-' }; Write-Output ('      Memindai subnet ' + $rangeLabel + ' (/' + $plen + ', ' + $targets.Count + ' IP) pada port 445...'); $scanPort = { param($ipList, $port) $hits = @(); $blk = 0; for ($i = 0; $i -lt $ipList.Count; $i += 64) { $endIdx = [Math]::Min($i + 63, $ipList.Count - 1); $batch = @(); for ($j = $i; $j -le $endIdx; $j++) { $ip = $ipList[$j]; $c = $null; try { $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($ip, $port, $null, $null); $batch += [PSCustomObject]@{ IP = $ip; Client = $c; Ar = $ar } } catch { $blk++; if ($c) { try { $c.Close() } catch {} } } }; Start-Sleep -Milliseconds 350; foreach ($t in $batch) { try { if ($t.Ar.IsCompleted -and $t.Client.Connected) { $t.Client.EndConnect($t.Ar); $hits += $t.IP } } catch {} finally { $t.Client.Close() } } }; [PSCustomObject]@{ Hits = $hits; Blocked = $blk } }; $smbRes = & $scanPort $targets 445; $found = @($smbRes.Hits); if ($smbRes.Blocked -gt 0) { Write-Output ('      [Info] ' + $smbRes.Blocked + ' alamat ditolak socket lokal (WSAEACCES).') }; if ($found.Count -gt 0) { $found[0] | Set-Content -Path $out -Encoding Ascii; $idx = 1; foreach ($f in $found) { $hostName = $f; try { $hostName = ([System.Net.Dns]::GetHostEntry($f).HostName).Split('.')[0] } catch {}; $shares = @(); try { $nv = & net view ('\\' + $f) 2>$null; foreach ($line in $nv) { if ($line -match '^(.+?)\s{2,}Disk\b') { $shares += $Matches[1].Trim() } } } catch {}; $shareTxt = if ($shares.Count -gt 0) { $shares -join ', ' } else { '(butuh login untuk lihat folder)' }; Write-Output ('      [' + $idx + '] ' + $f + ' | Nama PC: ' + $hostName + ' | Folder: ' + $shareTxt); $idx++ } } else { Write-Output '      [!] Belum ada server sharing (port 445) terdeteksi di seluruh subnet ini.'; Write-Output '      Mengecek server FTP (port 21) pada subnet yang sama...'; $ftpRes = & $scanPort $targets 21; $ftpFound = @($ftpRes.Hits); if ($ftpFound.Count -gt 0) { foreach ($ff in $ftpFound) { Write-Output ('      [FTP] Ditemukan di port 21: ftp://' + $ff) } } else { Write-Output '          Tidak ada server port 445 maupun 21 terdeteksi (cek Firewall server / VPN / VLAN).' } }; $nbrs = @(Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { ($_.State -eq 'Reachable' -or $_.State -eq 'Stale') -and $_.IPAddress -like ($p01 + '.*') -and ($ownIps -notcontains $_.IPAddress) } | Select-Object -ExpandProperty IPAddress -Unique); if ($nbrs.Count -gt 0) { Write-Output ('      [Info] Perangkat aktif di ' + $p01 + '.x: ' + (($nbrs | Select-Object -First 14) -join ', ')) }"

if exist "%SCAN_OUT%" (
    set /p DETECTED_IP=<"%SCAN_OUT%"
    del /q "%SCAN_OUT%" >nul 2>&1
)
if not "%DETECTED_IP%"=="" exit /b 0
net view 2>nul | findstr /b "\\" >nul 2>&1
if %errorlevel% EQU 0 (
    echo       Daftar NetBIOS terlihat ^(net view^):
    net view 2>nul | findstr /b "\\"
)
exit /b 0

:: ============================================================================
:: [2] SAMBUNGKAN & SIMPAN PERMANEN FOLDER SHARING (MAP DRIVE)
:: ============================================================================
:MAP_DRIVE
cls
echo ========================================================================
echo  [2] SAMBUNGKAN FOLDER SHARING PERMANEN KE THIS PC
echo ========================================================================
echo  Contoh IP Server   : 10.100.0.10  (atau nama PC: bpn1212-spp20)
echo  Contoh Nama Folder : DataKantor
echo  Contoh Huruf Drive : Z:
echo.

:ASK_SERVER_IP
set "SERVER_IP="
if not "%DETECTED_IP%"=="" goto ASK_WITH_DETECTED
set /p "SERVER_IP=IP / Nama PC Server [Enter = Deteksi Otomatis] : "
if not "%SERVER_IP%"=="" goto HAVE_SERVER_IP
echo.
call :SCAN_SMB_SERVERS
echo.
if "%DETECTED_IP%"=="" goto NO_SERVER_IP

:ASK_WITH_DETECTED
echo [Info] IP Server terdeteksi otomatis: %DETECTED_IP%
set "SERVER_IP="
set /p "SERVER_IP=IP / Nama PC Server [Enter = %DETECTED_IP%, ketik S = Scan Ulang] : "
if /i "%SERVER_IP%"=="S" (
    echo.
    call :SCAN_SMB_SERVERS
    echo.
    goto ASK_SERVER_IP
)
if "%SERVER_IP%"=="" set "SERVER_IP=%DETECTED_IP%"
goto HAVE_SERVER_IP

:NO_SERVER_IP
echo [!] Tidak ada server SMB terdeteksi otomatis.
echo     Jika Anda sudah tahu IP server di VLAN lain, ketik IP-nya secara manual
echo     atau jalankan Opsi [6] untuk menguji koneksi langsung ke IP/Nama PC.
pause
goto MENU

:HAVE_SERVER_IP

set "SHARE_NAME="
set "DRIVE_LETTER=Z:"
set "CRED_USER="
set "CRED_PASS="

set /p "SHARE_NAME=Masukkan Nama Folder Sharing : "
if "%SHARE_NAME%"=="" (
    echo [!] Nama Folder Sharing wajib diisi.
    pause
    goto MENU
)

set /p "DRIVE_LETTER=Huruf Drive [Enter = Z:]     : "
if "%DRIVE_LETTER%"=="" set "DRIVE_LETTER=Z:"

echo.
echo [Info] Kosongkan Username jika folder sharing TANPA password (Guest).
echo        Jika pakai akun PC server, isi username (misal: %SERVER_IP%\admin).
set /p "CRED_USER=Username PC Server (opsional): "
if not "%CRED_USER%"=="" (
    set /p "CRED_PASS=Password PC Server           : "
)

set "SHARE_PATH=\\%SERVER_IP%\%SHARE_NAME%"
echo.
echo [1/4] Tes koneksi ping ke %SERVER_IP%...
ping -n 2 %SERVER_IP%
if %errorlevel% EQU 0 goto AFTER_PING_WARN
echo.
echo [!] PERINGATAN: Ping ke %SERVER_IP% gagal ^(Request timed out / tidak dikenal^).
echo     Pastikan tidak ada VPN aktif, laptop di Wi-Fi internal kantor,
echo     dan IP/Nama PC Server benar. Tetap mencoba menyambungkan...
:AFTER_PING_WARN

echo.
echo [2/4] Menghapus mapping drive lama ^& kredensial lama yang nyangkut...
net use %DRIVE_LETTER% /delete /y >nul 2>&1
net use "%SHARE_PATH%" /delete /y >nul 2>&1
cmdkey /delete:%SERVER_IP% >nul 2>&1

if "%CRED_USER%"=="" goto DO_NET_USE_GUEST
echo [3/4] Menyimpan kredensial permanen di Credential Manager...
cmdkey /add:"%SERVER_IP%" /user:"%CRED_USER%" /pass:"%CRED_PASS%" >nul 2>&1
echo [4/4] Menyambungkan %DRIVE_LETTER% ke "%SHARE_PATH%"...
net use %DRIVE_LETTER% "%SHARE_PATH%" /user:"%CRED_USER%" "%CRED_PASS%" /persistent:yes
goto CHECK_NET_USE_RES

:DO_NET_USE_GUEST
echo [3/4] Mode Guest ^(tanpa password^) dipilih...
echo [4/4] Menyambungkan %DRIVE_LETTER% ke "%SHARE_PATH%"...
net use %DRIVE_LETTER% "%SHARE_PATH%" /persistent:yes

:CHECK_NET_USE_RES
if %errorlevel% NEQ 0 goto MAP_FAILED
echo.
echo ========================================================================
echo  [BERHASIL] %SHARE_PATH% tersambung permanen di Drive %DRIVE_LETTER%
echo ========================================================================
explorer "%DRIVE_LETTER%\"
goto END_MAP_DRIVE

:MAP_FAILED
echo.
echo ========================================================================
echo  [GAGAL] Belum bisa tersambung ke %SHARE_PATH%
echo ========================================================================
echo  Cek hal berikut:
echo   1. Jika baru menjalankan Menu [1], RESTART PC dulu lalu coba lagi.
echo   2. Pastikan Username ^& Password adalah akun Windows PC SERVER ^(bukan PIN^).
echo   3. Pastikan folder di PC Server sudah di-share ^(Sharing ^& Security^).
echo   4. Jika gagal nama PC/SMB 1.0/WSAEACCES, jalankan Opsi [6].

:END_MAP_DRIVE
echo.
pause
goto MENU

:: ============================================================================
:: [3] PENGATURAN SISI PC SERVER (ANTI AUTO-DISCONNECT)
:: ============================================================================
:FIX_SERVER
cls
echo ========================================================================
echo  [3] PENGATURAN PC SERVER (YANG MEMBAGIKAN FOLDER)
echo ========================================================================
echo.

echo [1/4] Mengubah profil jaringan ke Private...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Where-Object {$_.NetworkCategory -ne 'DomainAuthenticated'} | Set-NetConnectionProfile -NetworkCategory Private" 2>nul

echo [2/4] Mengizinkan File ^& Printer Sharing + Network Discovery di Firewall...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul

echo [3/4] Mematikan auto-disconnect sesi idle (agar client tidak sering putus)...
net config server /autodisconnect:-1 >nul 2>&1

echo [4/4] Informasi IP ^& Sesi Client Aktif saat ini:
echo.
echo --- Nama PC ^& User (untuk login dari Client) ---
whoami
echo.
echo --- Daftar IP PC Server ---
ipconfig | findstr /i "IPv4"
echo.
echo --- Perangkat Client yang Sedang Tersambung (maks 20 pada Win 11 biasa) ---
net session
echo.
echo [OK] Pengaturan PC Server selesai.
pause
goto MENU

:: ============================================================================
:: [4] DIAGNOSTIK LENGKAP
:: ============================================================================
:DIAGNOSTIK
cls
echo ========================================================================
echo  [4] DIAGNOSTIK JARINGAN ^& FILE SHARING WINDOWS 11
echo ========================================================================
echo.
echo --- 1. Profil Jaringan Aktif (Harus Private / DomainAuthenticated) ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Format-Table Name, InterfaceAlias, NetworkCategory -AutoSize"

echo --- 2. Binding Adapter (MSClient / FileSharing) ^& NetBIOS ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetAdapter | Where-Object {$_.Status -eq 'Up'} | ForEach-Object { $mc = (Get-NetAdapterBinding -Name $_.Name -ComponentID 'ms_msclient' -EA 0).Enabled; $ms = (Get-NetAdapterBinding -Name $_.Name -ComponentID 'ms_server' -EA 0).Enabled; $dns = (Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -EA 0).ServerAddresses -join ','; [PSCustomObject]@{ Name=$_.Name; MSClient=$mc; FileShare=$ms; DNS=$dns } } | Format-Table -AutoSize"

echo --- 3. Konfigurasi SMB Client Windows 11 ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-SmbClientConfiguration | Select-Object EnableInsecureGuestLogons, RequireSecuritySignature, EnableSecuritySignature | Format-List"

echo --- 4. Alamat IPv4 ^& Subnet PC ini ---
ipconfig | findstr /i "IPv4 Subnet Default"

echo.
echo --- 5. Folder Sharing yang Sedang Tersambung (net use) ^& Kredensial ---
net use
cmdkey /list | findstr /i "Target User"

echo.
echo --- 6. Profil Firewall Windows (DefaultInbound / DefaultOutbound) ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallProfile | Format-Table Name, Enabled, DefaultInboundAction, DefaultOutboundAction -AutoSize"

echo --- 7. Pemblokir Lokal (AV Pihak ke-3 / Rule Block / VPN / DNS Publik) ---
call :CEK_PEMBLOKIR_LOKAL

echo.
pause
goto MENU

:: ============================================================================
:: [5] ROLLBACK KE DEFAULT KEAMANAN WINDOWS 11
:: ============================================================================
:ROLLBACK
cls
echo ========================================================================
echo  [5] KEMBALIKAN PENGATURAN SMB KE DEFAULT WINDOWS 11
echo ========================================================================
echo  Ini akan mengembalikan:
echo   - EnableInsecureGuestLogons = False
echo   - RequireSecuritySignature  = True
echo   - Registry AllowInsecureGuestAuth dihapus
echo.
set "KONFIRM="
set /p "KONFIRM=Yakin kembalikan ke default? (Y/N): "
if /i not "%KONFIRM%"=="Y" goto MENU

powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-SmbClientConfiguration -EnableInsecureGuestLogons $false -Force; Set-SmbClientConfiguration -RequireSecuritySignature $true -Force" 2>nul
reg delete "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" /v AllowInsecureGuestAuth /f >nul 2>&1
echo.
echo [OK] Pengaturan SMB sudah dikembalikan ke default aman Windows 11.
pause
goto MENU

:: ============================================================================
:: [6] SOLUSI LANJUTAN (WSAEACCES / TERBLOKIR LAGI / DNS DHCP / SMB 1.0)
:: ============================================================================
:FIX_WSAEACCES
cls
echo ========================================================================
echo  [6] SOLUSI LANJUTAN FILE SHARING WINDOWS 11 MEMBANDEL
echo ========================================================================
echo.
echo [1/6] Memeriksa pemblokir lokal (AV/Firewall/VPN/DNS)...
call :CEK_PEMBLOKIR_LOKAL

echo.
echo [2/6] Membersihkan sesi SMB nyangkut, flush DNS, ^& refresh NetBIOS...
net use * /delete /y >nul 2>&1
ipconfig /flushdns >nul 2>&1
nbtstat -RR >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul
echo       Selesai (sesi dibersihkan ^& SMB Firewall Private/Domain aktif).

echo.
echo [3/6] Memeriksa aturan Firewall Outbound yang memblokir port 445/21...
set "FW_HAS_BLOCK="
set "FW_FLAG_FILE=%TEMP%\win11_fw_block_flags.txt"
del /q "%FW_FLAG_FILE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f = $env:FW_FLAG_FILE; $outBlk = @(Get-NetFirewallProfile -Name Private -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.DefaultOutboundAction -eq 'Block' }); $ruleBlk = @(Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','21') -or $_.LocalPort -in @('445','21') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' }); if ($outBlk.Count -gt 0 -or $ruleBlk.Count -gt 0) { 'BLOCKED' | Set-Content -Path $f -Encoding Ascii }"
if exist "%FW_FLAG_FILE%" (
    set /p FW_HAS_BLOCK=<"%FW_FLAG_FILE%"
    del /q "%FW_FLAG_FILE%" >nul 2>&1
)
if not "%FW_HAS_BLOCK%"=="" goto PROMPT_UNBLOCK_FW
echo       Tidak ada rule Firewall Windows pemblokir port 445/21.
goto CHECK_DNS_FIX

:PROMPT_UNBLOCK_FW
echo [!] Ditemukan aturan Firewall Windows yang memblokir port 445/21
echo     atau DefaultOutboundAction = Block pada profil Private.
set "CONFIRM_FW="
set /p "CONFIRM_FW=Izinkan Script membuka blokir Outbound Private/Port 445-21 ini? (Y/N): "
if /i not "%CONFIRM_FW%"=="Y" goto CHECK_DNS_FIX
powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-NetFirewallProfile -Profile Private -DefaultOutboundAction Allow -ErrorAction SilentlyContinue; Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','21') -or $_.LocalPort -in @('445','21') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' } | Disable-NetFirewallRule -ErrorAction SilentlyContinue" 2>nul
echo       [OK] Aturan blokir Outbound Private / port 445-21 sudah dibuka.

:CHECK_DNS_FIX
echo.
echo [4/6] Memeriksa pengaturan DNS Publik manual (penyebab gagal \\NAMA-PC)...
set "PUBDNS_FLAG="
set "PUBDNS_FILE=%TEMP%\win11_pubdns_flag.txt"
del /q "%PUBDNS_FILE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f = $env:PUBDNS_FILE; $hit = $false; Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|VPN|WARP|WireGuard' } | ForEach-Object { $d = (Get-DnsClientServerAddress -InterfaceIndex $_.ifIndex -AddressFamily IPv4 -EA 0).ServerAddresses; if ($d | Where-Object { $_ -in @('8.8.8.8','8.8.4.4','1.1.1.1','1.0.0.1','9.9.9.9') }) { $hit = $true } }; if ($hit) { 'PUBDNS' | Set-Content -Path $f -Encoding Ascii }"
if exist "%PUBDNS_FILE%" (
    set /p PUBDNS_FLAG=<"%PUBDNS_FILE%"
    del /q "%PUBDNS_FILE%" >nul 2>&1
)
if not "%PUBDNS_FLAG%"=="" goto HAVE_PUBDNS
echo       DNS adapter sudah normal ^(bukan DNS publik manual^).
goto CHECK_SMB1

:HAVE_PUBDNS
echo [!] Terdeteksi DNS Publik manual (8.8.8.8 / 1.1.1.1) pada Wi-Fi/LAN.
echo     DNS publik sering membuat akses pakai nama (\\NAMA-PC) gagal.
set "CONFIRM_DNS="
set /p "CONFIRM_DNS=Reset DNS ke Otomatis (DHCP kantor) sekarang? (Y/N): "
if /i not "%CONFIRM_DNS%"=="Y" goto CHECK_SMB1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|VPN|WARP|WireGuard' } | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses -ErrorAction SilentlyContinue }" 2>nul
ipconfig /flushdns >nul 2>&1
echo       [OK] DNS dikembalikan ke Otomatis (DHCP kantor).

:CHECK_SMB1
echo.
echo [5/6] Memeriksa fitur SMB 1.0/CIFS Client (untuk Server/NAS lama)...
set "SMB1_DISABLED="
set "SMB1_FILE=%TEMP%\win11_smb1_flag.txt"
del /q "%SMB1_FILE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f = $env:SMB1_FILE; $ft = Get-WindowsOptionalFeature -Online -FeatureName 'SMB1Protocol-Client' -ErrorAction SilentlyContinue; if ($ft -and $ft.State -ne 'Enabled') { 'DISABLED' | Set-Content -Path $f -Encoding Ascii }" 2>nul
if exist "%SMB1_FILE%" (
    set /p SMB1_DISABLED=<"%SMB1_FILE%"
    del /q "%SMB1_FILE%" >nul 2>&1
)
if not "%SMB1_DISABLED%"=="" goto HAVE_SMB1_DISABLED
echo       SMB 1.0/CIFS Client sudah aktif ^(atau tidak tersedia^).
goto STEP6_TEST_TARGET

:HAVE_SMB1_DISABLED
echo [i] SMB 1.0 Client saat ini nonaktif (normal untuk Win 11 modern).
echo     Hanya perlu diaktifkan jika PC server/NAS tujuan memakai Windows 7 / lama.
set "CONFIRM_SMB1="
set /p "CONFIRM_SMB1=Aktifkan SMB 1.0/CIFS Client sekarang? (Y/N): "
if /i not "%CONFIRM_SMB1%"=="Y" goto STEP6_TEST_TARGET
powershell -NoProfile -ExecutionPolicy Bypass -Command "Enable-WindowsOptionalFeature -Online -FeatureName 'SMB1Protocol-Client' -All -NoRestart -ErrorAction SilentlyContinue | Out-Null"
echo       [OK] SMB 1.0 Client diaktifkan (wajib RESTART PC agar efeknya berjalan).

:STEP6_TEST_TARGET
echo.
echo [6/6] Uji langsung koneksi ke IP atau Nama PC Server (contoh: bpn1212-spp20)...
set "TEST_IP="
set /p "TEST_IP=Masukkan IP / Nama PC Server [Enter = lewati]: "
if "%TEST_IP%"=="" goto END_WSAEACCES

echo.
echo --- Menguji Ping ^& Port 445 (SMB) / 21 (FTP) ke %TEST_IP% ---
ping -n 2 %TEST_IP%
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:TEST_IP; $smb = Test-NetConnection -ComputerName $ip -Port 445 -WarningAction SilentlyContinue; $ftp = Test-NetConnection -ComputerName $ip -Port 21 -WarningAction SilentlyContinue; Write-Output ('      SMB (445) -> Ping: ' + $smb.PingSucceeded + ' | TcpTestSucceeded: ' + $smb.TcpTestSucceeded); Write-Output ('      FTP (21)  -> Ping: ' + $ftp.PingSucceeded + ' | TcpTestSucceeded: ' + $ftp.TcpTestSucceeded)"

echo.
echo Panduan membaca hasil:
echo  - TcpTestSucceeded=True  : Koneksi ke %TEST_IP% TERBUKA (bisa langsung Opsi [2]).
echo  - TcpTestSucceeded=False : Jika pemblokir lokal sudah bersih, cek apakah nama
echo                             PC gagal diterjemahkan DNS (coba pakai IP langsung)
echo                             atau diblokir oleh Firewall Server / Router kantor.

:END_WSAEACCES
echo.
pause
goto MENU

:KELUAR
endlocal
exit /b 0
