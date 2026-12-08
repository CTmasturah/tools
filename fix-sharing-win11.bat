@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Fix File Sharing Windows 11 - Office Toolkit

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
echo       - Deteksi otomatis IP, Nama PC, ^& folder sharing server di jaringan lokal
echo.
echo   [2] Sambungkan Folder Sharing Permanen ke This PC (Drive Z:)
echo       - Pakai IP terdeteksi otomatis atau scan ulang jika belum tahu IP
echo       - Tes ping, bersihkan kredensial lama, simpan login, ^& Map Drive
echo.
echo   [3] Pengaturan di PC Server (Anti Auto-Disconnect ^& Cek Sesi)
echo       - Jalankan ini di PC yang MEMBAGIKAN folder
echo.
echo   [4] Cek Status ^& Diagnostik Koneksi Jaringan / SMB
echo.
echo   [5] Kembalikan Pengaturan SMB Default Win 11 (Rollback)
echo.
echo   [0] Keluar
echo ========================================================================
set "PILIH="
set /p "PILIH=Pilih menu [0-5]: "

if "%PILIH%"=="1" goto FIX_WIN11_CLIENT
if "%PILIH%"=="2" goto MAP_DRIVE
if "%PILIH%"=="3" goto FIX_SERVER
if "%PILIH%"=="4" goto DIAGNOSTIK
if "%PILIH%"=="5" goto ROLLBACK
if "%PILIH%"=="0" goto KELUAR
echo.
echo [!] Pilihan tidak valid.
timeout /t 2 >nul
goto MENU

:: ============================================================================
:: [1] PERBAIKAN LENGKAP WINDOWS 11 CLIENT + DETEKSI SERVER OTOMATIS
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

echo [3/6] Mengizinkan File ^& Printer Sharing + Network Discovery di Firewall (Private)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private'} | Enable-NetFirewallRule" 2>nul
echo       Selesai (Firewall ^& Antivirus tetap aktif melindungi PC).

echo [4/6] Membuka blokir bawaan Windows 11 24H2 (Insecure Guest ^& SMB Signing)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force; Set-SmbClientConfiguration -RequireSecuritySignature $false -Force" 2>nul
reg add "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" /v AllowInsecureGuestAuth /t REG_DWORD /d 1 /f >nul 2>&1
echo       Selesai (SMB Client ^& Registry AllowInsecureGuestAuth = 1).

echo [5/6] Membersihkan cache DNS ^& sesi sharing lama yang macet...
ipconfig /flushdns >nul 2>&1
echo       Selesai.

echo [6/6] Mendeteksi otomatis IP PC Server file sharing di jaringan lokal...
call :SCAN_SMB_SERVERS

echo.
echo ========================================================================
echo  [OK] KONFIGURASI WINDOWS 11 SELESAI!
if not "%DETECTED_IP%"=="" (
    echo  Server terdeteksi otomatis: %DETECTED_IP%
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
:: SUBROUTINE: DETEKSI OTOMATIS SERVER FILE SHARING (SMB PORT 445)
:: ============================================================================
:SCAN_SMB_SERVERS
set "DETECTED_IP="
set "SCAN_OUT=%TEMP%\last_detected_smb_ip.txt"
del /q "%SCAN_OUT%" >nul 2>&1

powershell -NoProfile -ExecutionPolicy Bypass -Command "$out = $env:SCAN_OUT; $rt = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1; $localIp = $null; if ($rt) { $localIp = (Get-NetIPAddress -InterfaceIndex $rt.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress }; if (-not $localIp) { $localIp = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress }; if (-not $localIp) { Write-Output '      [!] IP lokal tidak ditemukan. Pastikan Wi-Fi / kabel LAN tersambung.'; exit 0 }; $ownIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | ForEach-Object { $_.IPAddress }); $parts = $localIp.Split('.'); $prefix = $parts[0] + '.' + $parts[1] + '.' + $parts[2]; Write-Output ('      Memindai jaringan ' + $prefix + '.1 s/d .254 (port 445)...'); $tasks = foreach ($n in 1..254) { $ip = $prefix + '.' + $n; if ($ownIps -contains $ip) { continue }; $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($ip, 445, $null, $null); [PSCustomObject]@{ IP = $ip; Client = $c; Ar = $ar } }; Start-Sleep -Milliseconds 500; $found = @(); foreach ($t in $tasks) { try { if ($t.Ar.IsCompleted -and $t.Client.Connected) { $t.Client.EndConnect($t.Ar); $found += $t.IP } } catch {} finally { $t.Client.Close() } }; if ($found.Count -eq 0) { Write-Output '      [!] Belum ada server sharing (port 445) terdeteksi di subnet ini.'; Write-Output '          Cek apakah server menyala atau Wi-Fi berada di Guest/VLAN terpisah.' } else { $found[0] | Set-Content -Path $out -Encoding Ascii; $idx = 1; foreach ($f in $found) { $hostName = $f; try { $hostName = ([System.Net.Dns]::GetHostEntry($f).HostName).Split('.')[0] } catch {}; $shares = @(); try { $nv = & net view ('\\' + $f) 2>$null; foreach ($line in $nv) { if ($line -match '^(.+?)\s{2,}Disk\b') { $shares += $Matches[1].Trim() } } } catch {}; $shareTxt = if ($shares.Count -gt 0) { $shares -join ', ' } else { '(butuh login untuk lihat folder)' }; Write-Output ('      [' + $idx + '] ' + $f + ' | Nama PC: ' + $hostName + ' | Folder: ' + $shareTxt); $idx++ } }"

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
echo [!] IP / Nama PC Server belum diisi dan tidak ada server terdeteksi.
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
    echo   4. Jika server/NAS sangat lama (SMB 1.0), aktifkan SMB 1.0 Client
    echo      lewat "optionalfeatures" lalu restart PC.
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
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private'} | Enable-NetFirewallRule" 2>nul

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
:: [4] DIAGNOSTIK CEPAT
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

echo --- 3. Alamat IPv4 Laptop/PC ini ---
ipconfig | findstr /i "IPv4 Subnet Default"

echo.
echo --- 4. Folder Sharing yang Sedang Tersambung (net use) ---
net use

echo.
echo --- 5. Kredensial Tersimpan (cmdkey /list) ---
cmdkey /list | findstr /i "Target User"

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

:KELUAR
endlocal
exit /b 0
