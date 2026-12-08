@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Fix File Sharing Windows 11 - Universal Office Toolkit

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
echo   [1] Perbaikan Lengkap PC/Laptop Client Win 11 (Buka Semua Blokir)
echo       - Ubah profil Wi-Fi/LAN ke Private
echo       - Aktifkan Network Discovery ^& File Sharing di Firewall (Aman)
echo       - Aktifkan service pencarian jaringan (fdPHost, FDResPub)
echo       - Buka blokir Guest Logon ^& SMB Signing (khusus Win 11 24H2)
echo       - Deteksi pemblokir lokal (AV/VPN/Firewall) + scan IP server (445/21)
echo.
echo   [2] Sambungkan Folder Sharing Permanen ke This PC (Drive Z:)
echo       - Pakai IP terdeteksi otomatis atau scan ulang jika belum tahu IP
echo       - Tes ping, bersihkan kredensial lama, simpan login, ^& Map Drive
echo.
echo   [3] Pengaturan di PC Server (Anti Auto-Disconnect ^& Cek Sesi)
echo       - Jalankan ini di PC yang MEMBAGIKAN folder
echo.
echo   [4] Cek Status ^& Diagnostik Lengkap (IP, SMB, Firewall, AV/VPN)
echo.
echo   [5] Kembalikan Pengaturan SMB Default Win 11 (Rollback)
echo.
echo   [6] Solusi Error WSAEACCES / Awalnya Bisa Lalu Terblokir Lagi
echo       - Cek Antivirus/Firewall Outbound/VPN + reset sesi ^& tes langsung IP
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
:: [1] PERBAIKAN LENGKAP WINDOWS 11 CLIENT + CEK BLOCKER + SCAN SERVER
:: ============================================================================
:FIX_WIN11_CLIENT
cls
echo ========================================================================
echo  [1] MENJALANKAN PERBAIKAN LENGKAP WINDOWS 11 FILE SHARING...
echo ========================================================================
echo.

echo [1/6] Mengubah profil jaringan aktif (Wi-Fi/LAN) menjadi Private...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Where-Object {$_.NetworkCategory -ne 'DomainAuthenticated'} | Set-NetConnectionProfile -NetworkCategory Private" 2>nul
echo       Selesai.

echo [2/6] Mengaktifkan service pencarian jaringan Windows 11...
for %%S in (fdPHost FDResPub SSDPSRV upnphost LanmanWorkstation) do (
    sc config %%S start= auto >nul 2>&1
    net start %%S >nul 2>&1
)
echo       Selesai (fdPHost, FDResPub, SSDPSRV, upnphost, LanmanWorkstation).

echo [3/6] Mengizinkan File ^& Printer Sharing + Network Discovery di Firewall...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul
echo       Selesai (Firewall ^& Antivirus tetap aktif melindungi PC).

echo [4/6] Membuka blokir bawaan Windows 11 24H2 (Insecure Guest ^& SMB Signing)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force; Set-SmbClientConfiguration -RequireSecuritySignature $false -Force" 2>nul
reg add "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" /v AllowInsecureGuestAuth /t REG_DWORD /d 1 /f >nul 2>&1
ipconfig /flushdns >nul 2>&1
echo       Selesai (SMB Client, AllowInsecureGuestAuth = 1, ^& Flush DNS).

echo [5/6] Memeriksa potensi pemblokir lokal (AV pihak 3, Firewall Block, VPN)...
call :CEK_PEMBLOKIR_LOKAL

echo [6/6] Mendeteksi otomatis IP PC Server sharing di jaringan lokal...
call :SCAN_SMB_SERVERS

echo.
echo ========================================================================
echo  [OK] KONFIGURASI WINDOWS 11 SELESAI!
if not "%DETECTED_IP%"=="" (
    echo  Server SMB terdeteksi otomatis: %DETECTED_IP%
)
echo  Catatan: Disarankan RESTART PC 1x agar aturan Windows 11 24H2 aktif
echo  penuh jika sebelumnya muncul error "block unauthenticated guest access".
echo ========================================================================
echo.
set "LANJUT_MAP="
set /p "LANJUT_MAP=Mau langsung sambungkan folder sharing sekarang? (Y/N): "
if /i "%LANJUT_MAP%"=="Y" goto MAP_DRIVE
pause
goto MENU

:: ============================================================================
:: SUBROUTINE: DETEKSI PEMBLOKIR LOKAL (AV PIHAK KETIGA, RULE BLOCK, VPN)
:: ============================================================================
:CEK_PEMBLOKIR_LOKAL
powershell -NoProfile -ExecutionPolicy Bypass -Command "$warn = 0; $avs = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows Defender' }); $fws = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName FirewallProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows' }); if ($avs.Count -gt 0 -or $fws.Count -gt 0) { $warn++; $names = @($avs + $fws | Select-Object -ExpandProperty displayName -Unique) -join ', '; Write-Output ('      [!] Terdeteksi Security/AV Pihak ke-3: ' + $names); Write-Output '          Solusi: Ubah jaringan kantor ke Trusted/Private di pengaturan AV/Firewall tersebut.' }; $blockOut = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.DefaultOutboundAction -eq 'Block' }); if ($blockOut.Count -gt 0) { $warn++; $pNames = ($blockOut | Select-Object -ExpandProperty Name) -join ', '; Write-Output ('      [!] Firewall DefaultOutboundAction=Block aktif pada profil: ' + $pNames); Write-Output '          Solusi: Gunakan Opsi [6] untuk mengizinkan trafik keluar pada profil Private.' }; $portRules = @(Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','21') -or $_.LocalPort -in @('445','21') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' }); if ($portRules.Count -gt 0) { $warn++; $rNames = ($portRules | Select-Object -ExpandProperty DisplayName -Unique) -join ', '; Write-Output ('      [!] Ada rule Firewall Block di port 445/21: ' + $rNames); Write-Output '          Solusi: Gunakan Opsi [6] untuk menonaktifkan rule pemblokir port 445/21.' }; $vpns = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and ($_.InterfaceDescription -match 'TAP|TUN|WireGuard|WARP|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale' -or $_.Name -match 'VPN|WARP|WireGuard|Tailscale|ZeroTier') }); if ($vpns.Count -gt 0) { $warn++; $vNames = ($vpns | Select-Object -ExpandProperty Name) -join ', '; Write-Output ('      [!] VPN Aktif Terdeteksi: ' + $vNames); Write-Output '          Solusi: Matikan VPN sementara atau aktifkan Local LAN Access di VPN.' }; if ($warn -eq 0) { Write-Output '      [OK] Tidak ada pemblokir lokal (hanya Windows Defender ^& Outbound Allow).' }"
exit /b 0

:: ============================================================================
:: SUBROUTINE: DETEKSI OTOMATIS SERVER FILE SHARING (SMB 445 + FALLBACK FTP 21)
:: ============================================================================
:SCAN_SMB_SERVERS
set "DETECTED_IP="
set "SCAN_OUT=%TEMP%\last_detected_smb_ip.txt"
del /q "%SCAN_OUT%" >nul 2>&1

powershell -NoProfile -ExecutionPolicy Bypass -Command "$out = $env:SCAN_OUT; $rt = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1; $ipObj = $null; if ($rt) { $ipObj = Get-NetIPAddress -InterfaceIndex $rt.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 }; if (-not $ipObj) { $ipObj = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1 }; if (-not $ipObj) { Write-Output '      [!] IP lokal tidak ditemukan. Pastikan Wi-Fi / kabel LAN tersambung.'; exit 0 }; $localIp = $ipObj.IPAddress; $plen = [int]$ipObj.PrefixLength; $ownIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | ForEach-Object { $_.IPAddress }); $parts = $localIp.Split('.'); $prefix = $parts[0] + '.' + $parts[1] + '.' + $parts[2]; $first = 1; $last = 254; if ($plen -gt 24 -and $plen -le 30) { $bs = [int][Math]::Pow(2, 32 - $plen); $hv = [int]$parts[3]; $nb = [int]([Math]::Floor($hv / $bs) * $bs); $first = $nb + 1; $last = $nb + $bs - 2 } elseif ($plen -lt 24) { Write-Output ('      [Info] Subnet /' + $plen + ' lebar - memindai blok aktif ' + $prefix + '.' + $first + ' s/d .' + $last + '...') }; Write-Output ('      Memindai jaringan ' + $prefix + '.' + $first + ' s/d .' + $last + ' (port 445)...'); $blocked = 0; $tasks = @(); foreach ($n in $first..$last) { $ip = $prefix + '.' + $n; if ($ownIps -contains $ip) { continue }; $c = $null; try { $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($ip, 445, $null, $null); $tasks += [PSCustomObject]@{ IP = $ip; Client = $c; Ar = $ar } } catch { $blocked++; if ($c) { try { $c.Close() } catch {} } } }; Start-Sleep -Milliseconds 800; $found = @(); foreach ($t in $tasks) { try { if ($t.Ar.IsCompleted -and $t.Client.Connected) { $t.Client.EndConnect($t.Ar); $found += $t.IP } } catch {} finally { $t.Client.Close() } }; if ($blocked -gt 0) { Write-Output ('      [Info] ' + $blocked + ' alamat ditolak izin socket lokal (WSAEACCES) - jalankan Opsi [6] jika perlu.') }; if ($found.Count -gt 0) { $found[0] | Set-Content -Path $out -Encoding Ascii; $idx = 1; foreach ($f in $found) { $hostName = $f; try { $hostName = ([System.Net.Dns]::GetHostEntry($f).HostName).Split('.')[0] } catch {}; $shares = @(); try { $nv = & net view ('\\' + $f) 2>$null; foreach ($line in $nv) { if ($line -match '^(.+?)\s{2,}Disk\b') { $shares += $Matches[1].Trim() } } } catch {}; $shareTxt = if ($shares.Count -gt 0) { $shares -join ', ' } else { '(butuh login untuk lihat folder)' }; Write-Output ('      [' + $idx + '] ' + $f + ' | Nama PC: ' + $hostName + ' | Folder: ' + $shareTxt); $idx++ } } else { Write-Output '      [!] Belum ada server sharing (port 445) terdeteksi di blok IP ini.'; Write-Output '      Mengecek server FTP (port 21) pada blok yang sama...'; $ftpTasks = @(); foreach ($n in $first..$last) { $ip = $prefix + '.' + $n; if ($ownIps -contains $ip) { continue }; $c = $null; try { $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($ip, 21, $null, $null); $ftpTasks += [PSCustomObject]@{ IP = $ip; Client = $c; Ar = $ar } } catch { if ($c) { try { $c.Close() } catch {} } } }; Start-Sleep -Milliseconds 800; $ftpFound = @(); foreach ($t in $ftpTasks) { try { if ($t.Ar.IsCompleted -and $t.Client.Connected) { $t.Client.EndConnect($t.Ar); $ftpFound += $t.IP } } catch {} finally { $t.Client.Close() } }; if ($ftpFound.Count -gt 0) { foreach ($ff in $ftpFound) { Write-Output ('      [FTP] Ditemukan di port 21: ftp://' + $ff) } } else { Write-Output '          Tidak ada server port 445 maupun 21 di blok ini (kemungkinan beda VLAN atau AP Isolation Wi-Fi).' }; $nbrs = @(Get-NetNeighbor -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { ($_.State -eq 'Reachable' -or $_.State -eq 'Stale') -and $_.IPAddress -like ($prefix + '.*') -and ($ownIps -notcontains $_.IPAddress) } | Select-Object -ExpandProperty IPAddress -Unique); if ($nbrs.Count -gt 0) { Write-Output ('      [Info] Perangkat aktif/tetangga di ' + $prefix + '.x: ' + (($nbrs | Select-Object -First 12) -join ', ')) } }"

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
echo  Contoh IP Server   : 192.168.1.10  (atau nama PC: SERVER-KANTOR)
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
echo     atau jalankan Opsi [6] untuk menguji koneksi langsung ke IP tersebut.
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
if %errorlevel% NEQ 0 (
    echo.
    echo [!] PERINGATAN: Ping ke %SERVER_IP% gagal (Request timed out).
    echo     Pastikan laptop di Wi-Fi internal kantor (bukan Wi-Fi Guest)
    echo     dan IP Server benar. Tetap mencoba menyambungkan...
)

echo.
echo [2/4] Menghapus mapping drive lama ^& kredensial lama yang nyangkut...
net use %DRIVE_LETTER% /delete /y >nul 2>&1
net use "%SHARE_PATH%" /delete /y >nul 2>&1
cmdkey /delete:%SERVER_IP% >nul 2>&1

if not "%CRED_USER%"=="" (
    echo [3/4] Menyimpan kredensial permanen di Credential Manager...
    cmdkey /add:"%SERVER_IP%" /user:"%CRED_USER%" /pass:"%CRED_PASS%" >nul 2>&1
    echo [4/4] Menyambungkan %DRIVE_LETTER% ke "%SHARE_PATH%"...
    net use %DRIVE_LETTER% "%SHARE_PATH%" /user:"%CRED_USER%" "%CRED_PASS%" /persistent:yes
) else (
    echo [3/4] Mode Guest (tanpa password) dipilih...
    echo [4/4] Menyambungkan %DRIVE_LETTER% ke "%SHARE_PATH%"...
    net use %DRIVE_LETTER% "%SHARE_PATH%" /persistent:yes
)

if %errorlevel% EQU 0 (
    echo.
    echo ========================================================================
    echo  [BERHASIL] %SHARE_PATH% tersambung permanen di Drive %DRIVE_LETTER%
    echo ========================================================================
    explorer "%DRIVE_LETTER%\"
) else (
    echo.
    echo ========================================================================
    echo  [GAGAL] Belum bisa tersambung ke %SHARE_PATH%
    echo ========================================================================
    echo  Cek hal berikut:
    echo   1. Jika baru menjalankan Menu [1], RESTART PC dulu lalu coba lagi.
    echo   2. Pastikan Username ^& Password adalah akun Windows PC SERVER (bukan PIN).
    echo   3. Pastikan folder di PC Server sudah di-share (Sharing ^& Security).
    echo   4. Jika awalnya bisa lalu diblokir, jalankan Opsi [6].
)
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

echo --- 2. Konfigurasi SMB Client Windows 11 ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-SmbClientConfiguration | Select-Object EnableInsecureGuestLogons, RequireSecuritySignature, EnableSecuritySignature | Format-List"

echo --- 3. Alamat IPv4 ^& Subnet PC ini ---
ipconfig | findstr /i "IPv4 Subnet Default"

echo.
echo --- 4. Folder Sharing yang Sedang Tersambung (net use) ---
net use

echo.
echo --- 5. Kredensial Tersimpan (cmdkey /list) ---
cmdkey /list | findstr /i "Target User"

echo.
echo --- 6. Profil Firewall Windows (DefaultInbound / DefaultOutbound) ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallProfile | Format-Table Name, Enabled, DefaultInboundAction, DefaultOutboundAction -AutoSize"

echo --- 7. Adapter Jaringan / VPN Aktif ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetAdapter | Where-Object {$_.Status -eq 'Up'} | Format-Table Name, InterfaceDescription, LinkSpeed -AutoSize"

echo --- 8. Pemblokir Lokal (AV Pihak ke-3 / Block Rule / VPN) ---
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
:: [6] PEMECAHAN MASALAH KHUSUS WSAEACCES / AWALNYA BISA LALU TERBLOKIR
:: ============================================================================
:FIX_WSAEACCES
cls
echo ========================================================================
echo  [6] PEMECAHAN MASALAH WSAEACCES / SHARING AWALNYA BISA LALU TERBLOKIR
echo ========================================================================
echo.
echo [1/4] Memeriksa pemblokir lokal pada Windows 11 ini...
call :CEK_PEMBLOKIR_LOKAL

echo.
echo [2/4] Membersihkan sesi SMB macet ^& memastikan rule SMB-Out/In aktif...
net use * /delete /y >nul 2>&1
ipconfig /flushdns >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul
echo       Selesai (sesi dibersihkan ^& SMB Firewall Private/Domain dibuka).

echo.
echo [3/4] Memeriksa aturan Firewall Outbound yang memblokir port 445/21...
set "FW_HAS_BLOCK="
set "FW_FLAG_FILE=%TEMP%\win11_fw_block_flags.txt"
del /q "%FW_FLAG_FILE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f = $env:FW_FLAG_FILE; $outBlk = @(Get-NetFirewallProfile -Name Private -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.DefaultOutboundAction -eq 'Block' }); $ruleBlk = @(Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','21') -or $_.LocalPort -in @('445','21') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' }); if ($outBlk.Count -gt 0 -or $ruleBlk.Count -gt 0) { 'BLOCKED' | Set-Content -Path $f -Encoding Ascii }"
if exist "%FW_FLAG_FILE%" (
    set /p FW_HAS_BLOCK=<"%FW_FLAG_FILE%"
    del /q "%FW_FLAG_FILE%" >nul 2>&1
)
if not "%FW_HAS_BLOCK%"=="" goto PROMPT_UNBLOCK_FW
echo       Tidak ditemukan rule Firewall Windows pemblokir port 445/21.
goto STEP4_TEST_TARGET

:PROMPT_UNBLOCK_FW
echo [!] Ditemukan aturan Firewall Windows yang memblokir koneksi port 445/21
echo     atau DefaultOutboundAction = Block pada profil Private.
set "CONFIRM_FW="
set /p "CONFIRM_FW=Izinkan Script membuka blokir Outbound Private/Port 445-21 ini? (Y/N): "
if /i not "%CONFIRM_FW%"=="Y" goto STEP4_TEST_TARGET
powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-NetFirewallProfile -Profile Private -DefaultOutboundAction Allow -ErrorAction SilentlyContinue; Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','21') -or $_.LocalPort -in @('445','21') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' } | Disable-NetFirewallRule -ErrorAction SilentlyContinue" 2>nul
echo       [OK] Aturan blokir Outbound Private / port 445-21 sudah dibuka.

:STEP4_TEST_TARGET
echo.
echo [4/4] Uji langsung koneksi ke IP PC Server (untuk beda lokal vs router)...
set "TEST_IP="
set /p "TEST_IP=Masukkan IP Server untuk dites [Enter = lewati]: "
if "%TEST_IP%"=="" goto END_WSAEACCES

echo.
echo --- Menguji Ping ^& Port 445 (SMB) / 21 (FTP) ke %TEST_IP% ---
ping -n 2 %TEST_IP%
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:TEST_IP; $smb = Test-NetConnection -ComputerName $ip -Port 445 -WarningAction SilentlyContinue; $ftp = Test-NetConnection -ComputerName $ip -Port 21 -WarningAction SilentlyContinue; Write-Output ('      SMB (445) -> Ping: ' + $smb.PingSucceeded + ' | TcpTestSucceeded: ' + $smb.TcpTestSucceeded); Write-Output ('      FTP (21)  -> Ping: ' + $ftp.PingSucceeded + ' | TcpTestSucceeded: ' + $ftp.TcpTestSucceeded)"

echo.
echo Panduan membaca hasil:
echo  - TcpTestSucceeded=True  : Koneksi ke %TEST_IP% TERBUKA (bisa langsung Opsi [2]).
echo  - TcpTestSucceeded=False : Jika lokal sudah bersih, artinya diblokir oleh
echo                             Router/VLAN/AP Isolation Wi-Fi atau PC Server.

:END_WSAEACCES
echo.
pause
goto MENU

:KELUAR
endlocal
exit /b 0
