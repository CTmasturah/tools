@echo off
setlocal EnableExtensions
chcp 65001 >nul
title Fix Printer Sharing Windows 10 & 11 - Office Toolkit

:: ============================================================================
:: CEK HAK AKSES ADMINISTRATOR
:: ============================================================================
net session >nul 2>&1
if %errorlevel% NEQ 0 (
    echo.
    echo ========================================================================
    echo  [!] HARUS DIJALANKAN SEBAGAI ADMINISTRATOR
    echo ========================================================================
    echo  Klik kanan file "fix-printer-sharing-win10-11.bat" lalu pilih:
    echo  --^> Run as administrator
    echo.
    pause
    exit /b 1
)

set "DETECTED_PRT_IP="
set "DETECTED_PRT_SHARE="
set "DETECTED_PRT_USER="
set "DETECTED_PRT_DRV="

:MENU
cls
echo ========================================================================
echo    PERBAIKAN PRINTER SHARING LENGKAP (WINDOWS 10 ^& WINDOWS 11)
echo ========================================================================
echo.
echo   [1] Perbaikan PC CLIENT Printer Sharing (Win 10 ^& Win 11)
echo       - Fix 0x00000709, 0x00000bc4, 0x0000011b, 0x000006d9, 0x80070035
echo       - Profil Private, Firewall, service Spooler/SMB, ^& cek VPN/AV
echo.
echo   [2] Perbaikan PC SERVER PRINTER (PC yang Tercolok USB Printer)
echo       - Fix 0x0000011b, Named Pipes, Firewall, ^& anti idle-disconnect
echo       - Cek daftar printer yang di-share ^& peringatan nama spasi
echo.
echo   [3] Sambungkan Printer Anti-Error 0x00000012 / 0x00000709 (Local Port)
echo       - Auto-scan IP/User ^& auto-install driver bila belum terpasang
echo.
echo   [4] Reset Antrean Nyangkut (Spooler) ^& Buka 0x00000bcb (Point^&Print)
echo.
echo   [5] Diagnostik Lengkap Printer Sharing ^& Tes Port 445 / 135
echo.
echo   [6] Rollback Registry Printer ke Default Aman Windows
echo.
echo   [7] Kamus Kode Error Printer Sharing Win 10 ^& 11 (Penyebab + Solusi)
echo.
echo   [8] Scan Otomatis IP, User, ^& Printer Ready untuk Sharing (PC Share ^& LAN/Wi-Fi)
echo.
echo   [9] Install Driver Printer (Otomatis dari Server / DriverStore / INF / EXE / WinUpdate)
echo.
echo   [10] Pemecahan Masalah per Error (1219 / 0x05 / Offline / IP Berubah / Driver / LAN 9100)
echo.
echo   [11] Cek Nama Printer Server ^& Daftar PC/Laptop Tersambung di Server
echo.
echo   [0] Keluar
echo ========================================================================
set "PILIH="
set /p "PILIH=Pilih menu [0-11]: "

if "%PILIH%"=="1" goto FIX_CLIENT
if "%PILIH%"=="2" goto FIX_SERVER
if "%PILIH%"=="3" goto PAIR_LOCAL_PORT
if "%PILIH%"=="4" goto FIX_SPOOLER_PNP
if "%PILIH%"=="5" goto DIAGNOSTIK
if "%PILIH%"=="6" goto ROLLBACK
if "%PILIH%"=="7" goto KAMUS_ERROR
if "%PILIH%"=="8" goto SEARCH_PRINTERS
if "%PILIH%"=="9" goto MENU_INSTALL_DRIVER
if "%PILIH%"=="10" goto TROUBLESHOOT_BY_ERROR
if "%PILIH%"=="11" goto CEK_SERVER_PRINTER_CLIENTS
if "%PILIH%"=="0" goto KELUAR
echo.
echo [!] Pilihan tidak valid.
timeout /t 2 >nul
goto MENU

:: ============================================================================
:: [1] PERBAIKAN LENGKAP PC CLIENT PRINTER SHARING (WIN 10 & WIN 11)
:: ============================================================================
:FIX_CLIENT
cls
echo ========================================================================
echo  [1] PERBAIKAN PC CLIENT PRINTER SHARING (WIN 10 ^& WIN 11)
echo ========================================================================
echo.

echo [1/6] Mengatur profil Private, binding MSClient, Firewall ^(fix 0x000006d9^)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Where-Object {$_.NetworkCategory -ne 'DomainAuthenticated'} | Set-NetConnectionProfile -NetworkCategory Private; Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|VPN|WARP|WireGuard|Loopback' } | ForEach-Object { Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_msclient' -ErrorAction SilentlyContinue; Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_server' -ErrorAction SilentlyContinue }" 2>nul
sc config mpssvc start= auto >nul 2>&1
net start mpssvc >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul
echo       Selesai.

echo [2/6] Mengaktifkan service Print Spooler, SMB, ^& pencarian jaringan...
for %%S in (Spooler LanmanWorkstation lmhosts fdPHost FDResPub Dnscache) do (
    sc config %%S start= auto >nul 2>&1
    net start %%S >nul 2>&1
)
echo       Selesai.

echo [3/6] Menerapkan fix 0x00000709 ^& 0x00000bc4 ^(RPC over Named Pipes Win 11^)...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /t REG_DWORD /d 7 /f >nul 2>&1
echo       Selesai ^(RpcUseNamedPipeProtocol=1, RpcProtocols=7^).

echo [4/6] Menerapkan fix 0x0000011b ^& membuka akses SMB print$ Win 11 24H2...
reg add "HKLM\System\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /t REG_DWORD /d 0 /f >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force; Set-SmbClientConfiguration -RequireSecuritySignature $false -Force" 2>nul
reg add "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" /v AllowInsecureGuestAuth /t REG_DWORD /d 1 /f >nul 2>&1
echo       Selesai ^(RpcAuthnLevelPrivacyEnabled=0 ^& SMB Client 24H2 terbuka^).

echo [5/6] Me-restart Print Spooler, membersihkan antrean korup, ^& flush DNS...
call :RESET_SPOOLER_SILENT
ipconfig /flushdns >nul 2>&1
nbtstat -RR >nul 2>&1
echo       Selesai.

echo [6/6] Memeriksa pemblokir lokal ^(VPN/ProTUN, AV Pihak ke-3, Firewall Block^)...
call :CEK_PEMBLOKIR_LOKAL

echo.
echo ========================================================================
echo  [OK] PERBAIKAN CLIENT PRINTER SHARING SELESAI!
echo  Catatan penting:
echo   - Restart PC 1x bila sebelumnya muncul error Win 11 24H2 / 0x0000011b.
echo   - Jalankan juga Menu [2] di PC SERVER yang tercolok kabel USB printer.
echo   - Jika masih muncul error 012 / 0x00000012 / 0x00000709, pakai Menu [3].
echo ========================================================================
echo.
pause
goto MENU

:: ============================================================================
:: [2] PERBAIKAN LENGKAP PC SERVER PRINTER (TERCOLOK USB PRINTER)
:: ============================================================================
:FIX_SERVER
cls
echo ========================================================================
echo  [2] PERBAIKAN PC SERVER PRINTER ^(YANG MEMBAGIKAN PRINTER^)
echo ========================================================================
echo.

echo [1/5] Mengubah profil jaringan ke Private ^& membuka Firewall Printer/RPC...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Where-Object {$_.NetworkCategory -ne 'DomainAuthenticated'} | Set-NetConnectionProfile -NetworkCategory Private" 2>nul
sc config mpssvc start= auto >nul 2>&1
net start mpssvc >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule; Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object {$_.Profile -match 'Private' -or $_.Profile -match 'Domain'} | Enable-NetFirewallRule" 2>nul
echo       Selesai.

echo [2/5] Menerapkan fix 0x0000011b ^& RPC Named Pipes di PC Server...
reg add "HKLM\System\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /t REG_DWORD /d 7 /f >nul 2>&1
echo       Selesai ^(RpcAuthnLevelPrivacyEnabled=0^).

echo [3/5] Mematikan auto-disconnect idle, USB selective suspend, ^& reset Offline...
net config server /autodisconnect:-1 >nul 2>&1
powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 >nul 2>&1
powercfg /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 >nul 2>&1
powercfg /setactive SCHEME_CURRENT >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.WorkOffline -eq $true } | Set-CimInstance -Property @{ WorkOffline = $false } -ErrorAction SilentlyContinue" 2>nul
echo       Selesai ^(autodisconnect=-1, USB Selective Suspend=Disabled, WorkOffline=False^).
echo       [Tip] Di PC Server Printer, pastikan Sleep = Never agar printer tidak Offline.

echo [4/5] Me-restart Print Spooler PC Server...
call :RESET_SPOOLER_SILENT
echo       Selesai.

echo [5/5] Daftar Printer yang Dibagikan ^& Identitas PC Server:
echo.
echo --- Nama PC ^& Akun Server ---
whoami
echo.
echo --- Alamat IPv4 Server ---
ipconfig | findstr /i "IPv4"
echo.
echo --- Printer berstatus Shared di PC ini ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "$sp = @(Get-Printer -Full -ErrorAction SilentlyContinue | Where-Object { $_.Shared -eq $true }); if ($sp.Count -eq 0) { Write-Output '[!] Belum ada printer yang di-Share di PC ini! Aktifkan di Printer Properties -> Sharing.' } else { $sp | Select-Object Name, ShareName, DriverName, PrinterStatus | Format-Table -AutoSize; $badSh = @($sp | Where-Object { $_.ShareName -match '\s|[^A-Za-z0-9_-]' -or $_.ShareName.Length -gt 31 }); if ($badSh.Count -gt 0) { Write-Output '[!] TIP ^(0x0000007a/57^): Ada ShareName berspasi/simbol/>31 huruf. Rapikan lewat Menu [10] opsi [6].' }; foreach ($pr in $sp) { if ($pr.PermissionSDDL -and ($pr.PermissionSDDL -match '\(D;[^)]*;;;WD\)' -or $pr.PermissionSDDL -notmatch '\(A;[^)]*;[^)]*SW[^)]*;;;WD\)')) { Write-Output ('[!] PERINGATAN ^(0x00000005^): Izin Everyone:Print di ' + $pr.Name + ' tidak aktif -> perbaiki via Menu [10] opsi [2].') } } }"

echo.
echo [OK] Pengaturan PC Server Printer selesai.
pause
goto MENU

:: ============================================================================
:: [3] SAMBUNGKAN PRINTER VIA LOCAL PORT + DRIVER LOKAL (ANTI ERROR 012 / 709)
:: ============================================================================
:PAIR_LOCAL_PORT
cls
echo ========================================================================
echo  [3] SAMBUNGKAN PRINTER VIA LOCAL PORT ^(ANTI ERROR 0x00000012 / 709^)
echo ========================================================================
echo  Alur: Scan/Pilih IP ^& User Server -^> Cek Driver ^(Auto-Install jika
echo  belum terpasang^) -^> Buat Local Port \\SERVER\NamaShare di PC ini.
echo.

:ASK_PRT_SERVER
set "SERVER_IP="
if not "%DETECTED_PRT_IP%"=="" goto ASK_PRT_WITH_DET
set /p "SERVER_IP=IP Server Printer [Enter = Cari Otomatis, Q = Kembali]: "
if /i "%SERVER_IP%"=="Q" goto MENU
if not "%SERVER_IP%"=="" goto HAVE_PRT_SERVER
echo.
call :SCAN_SHARED_PRINTERS
echo.
goto ASK_PRT_SERVER

:ASK_PRT_WITH_DET
set /p "SERVER_IP=IP Server Printer [Enter = %DETECTED_PRT_IP%, S = Scan Ulang, Q = Kembali]: "
if /i "%SERVER_IP%"=="Q" goto MENU
if /i "%SERVER_IP%"=="S" goto RESCAN_PRT_SERVER
if "%SERVER_IP%"=="" set "SERVER_IP=%DETECTED_PRT_IP%"
goto HAVE_PRT_SERVER

:RESCAN_PRT_SERVER
set "DETECTED_PRT_IP="
set "DETECTED_PRT_SHARE="
set "DETECTED_PRT_USER="
set "DETECTED_PRT_DRV="
echo.
call :SCAN_SHARED_PRINTERS
echo.
goto ASK_PRT_SERVER

:HAVE_PRT_SERVER
echo.
echo --- Tes koneksi, user terdeteksi, ^& share printer di %SERVER_IP% ---
ping -n 2 %SERVER_IP%
set "PROBE_USER="
if /i "%SERVER_IP%"=="%DETECTED_PRT_IP%" if not "%DETECTED_PRT_USER%"=="" set "PROBE_USER=%DETECTED_PRT_USER%"
set "PRT_USER_OUT=%TEMP%\win_prt_user.txt"
if exist "%PRT_USER_OUT%" del /f /q "%PRT_USER_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:SERVER_IP; $t = Test-NetConnection -ComputerName $ip -Port 445 -WarningAction SilentlyContinue; Write-Output ('      Port 445 (SMB) -> Ping: ' + $t.PingSucceeded + ' | TcpTestSucceeded: ' + $t.TcpTestSucceeded); $hName = '-'; $wgName = '-'; $uFound = ''; try { $psi = New-Object System.Diagnostics.ProcessStartInfo; $psi.FileName = 'nbtstat.exe'; $psi.Arguments = ('-A ' + $ip); $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $pr = [System.Diagnostics.Process]::Start($psi); $to = $pr.StandardOutput.ReadToEndAsync(); $te = $pr.StandardError.ReadToEndAsync(); if ($pr.WaitForExit(1200)) { $pr.WaitForExit(); foreach ($nl in ($to.Result -split '\r?\n')) { if ($nl -match '^\s*([^\s<]+)\s+<([0-9A-Fa-f]{2})>\s+(UNIQUE|GROUP)\b') { $nm = $matches[1].Trim(); $code = $matches[2].ToUpper(); $typ = $matches[3].ToUpper(); if ($code -eq '00' -and $typ -eq 'UNIQUE' -and $hName -eq '-') { $hName = $nm } elseif ($code -eq '00' -and $typ -eq 'GROUP' -and $wgName -eq '-') { $wgName = $nm } elseif ($code -eq '03' -and $typ -eq 'UNIQUE' -and -not $uFound -and $nm -ne $hName -and $nm -notmatch '\$$') { $uFound = $nm } } } } else { try { $pr.Kill() } catch {} } } catch {}; if (-not $uFound) { try { $smb = Get-SmbConnection -ErrorAction SilentlyContinue | Where-Object { $_.ServerName -and ($_.ServerName.ToLower() -eq $ip.ToLower() -or ($hName -ne '-' -and $_.ServerName.ToLower() -eq $hName.ToLower())) } | Select-Object -First 1; if ($smb -and $smb.UserName) { $uFound = $smb.UserName } } catch {} }; if (-not $uFound) { try { $ck = @(cmdkey /list 2>$null); $curT = ''; foreach ($ln in $ck) { if ($ln -match '^\s*Target:\s*(.+)$') { $curT = $matches[1].Trim() } elseif ($ln -match '^\s*(?:User|Pengguna):\s*(.+)$') { $cu = $matches[1].Trim(); if ($curT -and ($curT.ToLower() -match ('(?:=|\\|/|^)' + [regex]::Escape($ip.ToLower()) + '(?:\b|$)') -or ($hName -ne '-' -and $curT.ToLower() -match ('(?:=|\\|/|^)' + [regex]::Escape($hName.ToLower()) + '(?:\b|$)'))) -and $cu) { $uFound = $cu; break } } } } catch {} }; $uTxt = '(belum terdeteksi / Guest)'; if ($uFound) { $uTxt = $uFound }; Write-Output ('      Identitas Server -> Host: ' + $hName + ' | Group: ' + $wgName + ' | User: ' + $uTxt); if ($uFound -and $env:PRT_USER_OUT) { [System.IO.File]::WriteAllText($env:PRT_USER_OUT, $uFound, [System.Text.Encoding]::ASCII) }; $nv = @(& net view ('\\' + $ip) 2>$null); $prShares = @(); foreach ($ln in $nv) { if ($ln -notmatch '\s{2,}Disk(?:\s|$)' -and $ln -match '^(.+?)\s{2,}Print\b') { $s = $matches[1].Trim(); if ($s -and $s -ne 'Share name') { $prShares += $s } } }; if ($prShares.Count -gt 0) { Write-Output ('      Share Printer Terlihat: ' + ($prShares -join ', ')) } else { Write-Output '      Share Printer Terlihat: (belum terlihat - masukkan Username/Password jika diminta)' }"
if exist "%PRT_USER_OUT%" (
    set /p "PROBE_USER=" <"%PRT_USER_OUT%"
    del /f /q "%PRT_USER_OUT%" >nul 2>&1
)
if not "%PROBE_USER%"=="" set "DETECTED_PRT_USER=%PROBE_USER%"

echo.
echo [Info] Kosongkan Username jika server tanpa password ^(Guest^).
set "CRED_USER="
set "CRED_PASS="
if not "%PROBE_USER%"=="" goto ASK_CRED_WITH_DET
set /p "CRED_USER=Username PC Server [opsional, Enter = Guest]: "
goto CHECK_CRED_PASS

:ASK_CRED_WITH_DET
set /p "CRED_USER=Username PC Server [Enter = %PROBE_USER%, ketik - = Guest]: "
if "%CRED_USER%"=="" set "CRED_USER=%PROBE_USER%"
if "%CRED_USER%"=="-" set "CRED_USER="

:CHECK_CRED_PASS
if "%CRED_USER%"=="" goto SKIP_PAIR_AUTH
set /p "CRED_PASS=Password PC Server (%CRED_USER%)        : "

echo.
echo Menyimpan kredensial ^& membuka sesi ke %SERVER_IP%...
cmdkey /delete:"%SERVER_IP%" >nul 2>&1
cmdkey /add:"%SERVER_IP%" /user:"%CRED_USER%" /pass:"%CRED_PASS%" >nul 2>&1
net use "\\%SERVER_IP%\IPC$" /delete /y >nul 2>&1
set "NETUSE_OUT=%TEMP%\win_netuse_err.txt"
if exist "%NETUSE_OUT%" del /f /q "%NETUSE_OUT%" >nul 2>&1
net use "\\%SERVER_IP%\IPC$" /user:"%CRED_USER%" "%CRED_PASS%" /persistent:yes >"%NETUSE_OUT%" 2>&1
if %errorlevel% EQU 0 goto NETUSE_OK
findstr /i "1219" "%NETUSE_OUT%" >nul 2>&1
if %errorlevel% EQU 0 goto FIX_INLINE_1219
echo [!] Autentikasi SMB ke %SERVER_IP% gagal:
type "%NETUSE_OUT%"
echo     [Tip] Gunakan password akun Windows asli ^(bukan PIN Windows Hello^).
echo     [Tip] Jika error 0x00000005 / Access denied, cek izin via Menu [10] opsi [2].
goto NETUSE_AFTER

:FIX_INLINE_1219
echo [!] Terdeteksi System error 1219 ^(konflik sesi SMB lama^). Membersihkan sesi lama...
net use * /delete /y >nul 2>&1
net use "\\%SERVER_IP%\IPC$" /user:"%CRED_USER%" "%CRED_PASS%" /persistent:yes >"%NETUSE_OUT%" 2>&1
if %errorlevel% EQU 0 goto NETUSE_OK
type "%NETUSE_OUT%"
goto NETUSE_AFTER

:NETUSE_OK
echo       [OK] Sesi login SMB ke %SERVER_IP% berhasil dibuka.

:NETUSE_AFTER
if exist "%NETUSE_OUT%" del /f /q "%NETUSE_OUT%" >nul 2>&1
echo --- Daftar share printer di %SERVER_IP% setelah autentikasi ---
net view "\\%SERVER_IP%" 2>nul | findstr /i "Print"

:SKIP_PAIR_AUTH
:CHECK_SHARE_PROMPT
set "SHARE_NAME="
if not "%DETECTED_PRT_SHARE%"=="" if /i "%SERVER_IP%"=="%DETECTED_PRT_IP%" goto ASK_SHARE_WITH_DET
set /p "SHARE_NAME=Nama Share Printer [misal EpsonL3210]: "
goto HAVE_SHARE_NAME

:ASK_SHARE_WITH_DET
set /p "SHARE_NAME=Nama Share Printer [Enter = %DETECTED_PRT_SHARE%]: "
if "%SHARE_NAME%"=="" set "SHARE_NAME=%DETECTED_PRT_SHARE%"

:HAVE_SHARE_NAME
if "%SHARE_NAME%"=="" (
    echo [!] Nama Share Printer wajib diisi.
    pause
    goto MENU
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$sh = ($env:SHARE_NAME + '').Trim(); if ($sh.Length -gt 31 -or $sh -match '[^A-Za-z0-9_-]') { Write-Output ('      [!] Peringatan: Nama Share [' + $sh + '] berspasi/simbol atau >31 karakter (rawan 0x0000007a/0x00000057).'); Write-Output '          Bisa dirapikan di PC Server lewat Menu [10] opsi [6].' }; if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { Write-Output '      [!] PC Client ini berarsitektur ARM64 (Snapdragon): driver x64 biasa bisa gagal (0x0000007e). Gunakan driver ARM64 atau Microsoft IPP Class Driver.' }"

set "TARGET_DRV_HINT="
if /i "%SERVER_IP%"=="%DETECTED_PRT_IP%" if not "%DETECTED_PRT_DRV%"=="" set "TARGET_DRV_HINT=%DETECTED_PRT_DRV%"
set "WIN_DRV_OUT=%TEMP%\win_prt_drv.txt"
if exist "%WIN_DRV_OUT%" del /f /q "%WIN_DRV_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:SERVER_IP; $sh = $env:SHARE_NAME; $drv = ''; try { $ps = [PowerShell]::Create(); [void]$ps.AddScript('param($h,$s) try { $p = Get-Printer -ComputerName $h -ErrorAction Stop | Where-Object { $_.ShareName -eq $s -or $_.Name -eq $s } | Select-Object -First 1; if ($p) { $p.DriverName } } catch {}').AddArgument($ip).AddArgument($sh); $ar = $ps.BeginInvoke(); if ($ar.AsyncWaitHandle.WaitOne(1500, $false)) { $out = $ps.EndInvoke($ar); if ($out -and $out.Count -gt 0 -and $out[0]) { $drv = [string]$out[0] } } else { try { $ps.BeginStop($null, $null) } catch {} }; $ps.Dispose() } catch {}; if ($drv) { Write-Output ('      [OK] Driver di Server untuk share tersebut: ' + $drv); if ($env:WIN_DRV_OUT) { [System.IO.File]::WriteAllText($env:WIN_DRV_OUT, $drv, [System.Text.Encoding]::ASCII) } }"
if exist "%WIN_DRV_OUT%" (
    set /p "TARGET_DRV_HINT=" <"%WIN_DRV_OUT%"
    del /f /q "%WIN_DRV_OUT%" >nul 2>&1
)
if not "%TARGET_DRV_HINT%"=="" set "DETECTED_PRT_DRV=%TARGET_DRV_HINT%"

:PICK_DRIVER_STEP
echo.
echo --- Daftar Driver Printer Lokal yang Terpasang di PC ini ---
set "REC_DRV_NUM="
set "REC_DRV_OUT=%TEMP%\win_rec_drv.txt"
if exist "%REC_DRV_OUT%" del /f /q "%REC_DRV_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Sort-Object Name); if ($d.Count -eq 0) { Write-Output '[!] Tidak ada driver printer ditemukan.' } else { for ($i = 0; $i -lt $d.Count; $i++) { Write-Output ('  [' + ($i + 1) + '] ' + $d[$i].Name) } }; $virtRe = '^(Microsoft Print To PDF|Microsoft XPS Document Writer.*|Microsoft Shared Fax Driver|Send to Microsoft OneNote.*|Microsoft Virtual Print.*|Microsoft 3D.*|Microsoft IPP Class Driver|Universal Print Class Driver|Microsoft enhanced Point and Print.*|Generic / Text Only|Fax)$'; $tDrv = ($env:TARGET_DRV_HINT + '').Trim(); $tSh = ($env:SHARE_NAME + '').Trim(); $bestIdx = 0; $bestScore = 0; $bestName = ''; if ($d.Count -gt 0 -and ($tDrv -or $tSh)) { $tDrvNorm = ($tDrv.ToLower() -replace '[^a-z0-9]', ''); $tShNorm = ($tSh.ToLower() -replace '[^a-z0-9]', ''); $rawHint = ($tDrv + ' ' + $tSh).ToLower(); $toks = @(); foreach ($m in [regex]::Matches($rawHint, '[a-z]*\d+[a-z0-9]*')) { $tv = $m.Value; if ($tv.Length -ge 3 -and $tv -notmatch '^(v3|v4|x64|x86|32bit|64bit)$') { $toks += [PSCustomObject]@{ T = $tv; W = 10 }; if ($tv -match '^([a-z]+\d{2,})[a-z]+$') { $toks += [PSCustomObject]@{ T = $matches[1]; W = 5 } } } }; for ($i = 0; $i -lt $d.Count; $i++) { $nm = $d[$i].Name; $sc = 0; if ($tDrv -and $nm.ToLower() -eq $tDrv.ToLower()) { $sc = 1000 } elseif ($nm -notmatch $virtRe) { $dNorm = ($nm.ToLower() -replace '[^a-z0-9]', ''); if ($tDrvNorm.Length -ge 4 -and $dNorm.Contains($tDrvNorm)) { $sc += 200 }; if ($tShNorm.Length -ge 4 -and $dNorm.Contains($tShNorm)) { $sc += 150 }; foreach ($tk in $toks) { if ($nm.ToLower() -match ('(^|[^a-z0-9])' + [regex]::Escape($tk.T) + '([^a-z0-9]|$)') -or $dNorm.Contains($tk.T)) { $sc += $tk.W } } }; if ($sc -gt $bestScore) { $bestScore = $sc; $bestIdx = $i + 1; $bestName = $nm } } }; if ($bestIdx -gt 0) { Write-Output ('      [OK] Driver cocok terpasang: [' + $bestIdx + '] ' + $bestName); if ($env:REC_DRV_OUT) { [System.IO.File]::WriteAllText($env:REC_DRV_OUT, [string]$bestIdx, [System.Text.Encoding]::ASCII) } } else { Write-Output ('      [!] Driver yang cocok untuk ' + $tSh + ' belum terpasang di PC ini.') }"
if exist "%REC_DRV_OUT%" (
    set /p "REC_DRV_NUM=" <"%REC_DRV_OUT%"
    del /f /q "%REC_DRV_OUT%" >nul 2>&1
)

if not "%REC_DRV_NUM%"=="" goto PROMPT_PICK_DRV
echo.
set "DO_INST_DRV="
set /p "DO_INST_DRV=Driver belum terpasang. Install driver sekarang? [Y = Ya (Otomatis/INF/Server), N = Pilih manual]: "
if /i "%DO_INST_DRV%"=="Y" goto RUN_INST_FROM_PAIR
goto PROMPT_PICK_DRV

:RUN_INST_FROM_PAIR
set "DRV_TARGET_HINT=%TARGET_DRV_HINT%"
if "%DRV_TARGET_HINT%"=="" set "DRV_TARGET_HINT=%SHARE_NAME%"
call :INSTALL_DRIVER_FLOW
goto PICK_DRIVER_STEP

:PROMPT_PICK_DRV
echo.
set "PICK_NUM="
if not "%REC_DRV_NUM%"=="" goto PROMPT_PICK_REC
set /p "PICK_NUM=Pilih nomor driver [I = Install Driver Baru, Q = Kembali]: "
goto CHECK_PICK_ACTION

:PROMPT_PICK_REC
set /p "PICK_NUM=Pilih nomor driver [Enter = %REC_DRV_NUM%, I = Install Driver Baru, Q = Kembali]: "
if "%PICK_NUM%"=="" set "PICK_NUM=%REC_DRV_NUM%"

:CHECK_PICK_ACTION
if /i "%PICK_NUM%"=="Q" goto MENU
if /i "%PICK_NUM%"=="I" goto RUN_INST_FROM_PAIR
if "%PICK_NUM%"=="" goto MENU

set "DRV_FILE=%TEMP%\win_printer_drv.txt"
set "DRV_NAME="
del /q "%DRV_FILE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$out = $env:DRV_FILE; $n = 0; if ([int]::TryParse($env:PICK_NUM, [ref]$n)) { $d = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Sort-Object Name); if ($n -ge 1 -and $n -le $d.Count) { [System.IO.File]::WriteAllText($out, $d[$n - 1].Name, [System.Text.Encoding]::ASCII) } }"
if exist "%DRV_FILE%" (
    set /p DRV_NAME=<"%DRV_FILE%"
    del /q "%DRV_FILE%" >nul 2>&1
)
if "%DRV_NAME%"=="" (
    echo [!] Nomor driver tidak valid. Pastikan driver printer sudah di-install di PC ini.
    pause
    goto PICK_DRIVER_STEP
)

set "PRT_PORT=\\%SERVER_IP%\%SHARE_NAME%"
set "PRT_LOCAL_NAME=%SHARE_NAME% (%SERVER_IP%)"
set "PRT_DRV=%DRV_NAME%"

echo.
echo Membuat Local Port "%PRT_PORT%" ^& memasang "%PRT_LOCAL_NAME%"...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$port = $env:PRT_PORT; $name = $env:PRT_LOCAL_NAME; $drv = $env:PRT_DRV; if (-not (Get-PrinterPort -Name $port -ErrorAction SilentlyContinue)) { Add-PrinterPort -Name $port -ErrorAction Stop }; if (Get-Printer -Name $name -ErrorAction SilentlyContinue) { Remove-Printer -Name $name -ErrorAction SilentlyContinue }; Add-Printer -Name $name -DriverName $drv -PortName $port -ErrorAction Stop"
if %errorlevel% NEQ 0 goto PAIR_FAILED

echo.
echo ========================================================================
echo  [BERHASIL] Printer "%PRT_LOCAL_NAME%" terpasang lewat Local Port!
echo  Silakan uji Test Print dari Control Panel -^> Devices and Printers.
echo ========================================================================
control printers
pause
goto MENU

:PAIR_FAILED
echo.
echo ========================================================================
echo  [GAGAL] Gagal memasang Local Port "%PRT_PORT%".
echo ========================================================================
echo  Pastikan:
echo   1. Jalankan dulu Menu [1] di Client ^& Menu [2] di PC Server.
echo   2. Nama Share Printer sama persis seperti di PC Server.
echo   3. Jika muncul Access Denied, masukkan Username ^& Password PC Server.
echo   4. Pastikan tidak ada VPN aktif ^(Proton VPN / WARP / dll.^).
pause
goto MENU

:: ============================================================================
:: [4] BERSIHKAN ANTREAN SPOOLER & OPSIONAL IZIN POINT AND PRINT (0x00000bcb)
:: ============================================================================
:FIX_SPOOLER_PNP
cls
echo ========================================================================
echo  [4] RESET ANTREAN SPOOLER ^& OPSIONAL BUKA POINT AND PRINT ^(0x00000bcb^)
echo ========================================================================
echo.
echo [1/2] Membersihkan seluruh dokumen antrean cetak yang nyangkut...
call :RESET_SPOOLER_SILENT
echo       [OK] Spooler di-restart ^& folder PRINTERS dibersihkan.

echo.
echo [2/2] Kebijakan Point and Print ^(Error 0x00000bcb / 0x0000007c^):
echo       Jika PC Client menolak unduh driver dari server tanpa hak Admin,
echo       Anda bisa membuka sementara "RestrictDriverInstallationToAdministrators = 0"
echo       lalu kembalikan lagi lewat Menu [6] setelah printer terpasang.
set "ANS_PNP="
set /p "ANS_PNP=Set RestrictDriverInstallationToAdministrators = 0 sekarang? (Y/N): "
if /i not "%ANS_PNP%"=="Y" goto END_SPOOLER_PNP
reg add "HKLM\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v RestrictDriverInstallationToAdministrators /t REG_DWORD /d 0 /f >nul 2>&1
call :RESET_SPOOLER_SILENT
echo       [OK] Point and Print dibuka sementara ^(rollback via Menu [6] setelah pasang^).

:END_SPOOLER_PNP
echo.
pause
goto MENU

:: ============================================================================
:: [5] DIAGNOSTIK LENGKAP PRINTER SHARING
:: ============================================================================
:DIAGNOSTIK
cls
echo ========================================================================
echo  [5] DIAGNOSTIK LENGKAP PRINTER SHARING ^(WIN 10 ^& WIN 11^)
echo ========================================================================
echo.
echo --- 1. Versi Windows, Arsitektur, Domain/GPO ^& Service Utama ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "$os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; Write-Output ($os.Caption + ' | Build ' + $os.BuildNumber + ' | Arch: ' + $env:PROCESSOR_ARCHITECTURE + ' | Domain: ' + $cs.PartOfDomain); if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { Write-Output '      [!] Arsitektur ARM64 terdeteksi: hindari driver x64 lama (0x0000007e), pakai ARM64 / IPP Class Driver.' }; if ($cs.PartOfDomain) { Write-Output '      [!] PC tergabung Domain (AD): Group Policy kantor dapat menimpa setting registry setelah restart.' }; Get-Service Spooler, mpssvc, LanmanWorkstation, lmhosts, fdPHost, FDResPub -EA 0 | Format-Table Name, Status, StartType -AutoSize"

echo --- 2. Pengaturan Registry Printer Sharing ^(0x0000011b / 0x00000709 / 0x00000bcb^) ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "$r1 = (Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Print' -EA 0).RpcAuthnLevelPrivacyEnabled; $r2 = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC' -EA 0).RpcUseNamedPipeProtocol; $r3 = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC' -EA 0).RpcProtocols; $r4 = (Get-ItemProperty 'HKLM:\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint' -EA 0).RestrictDriverInstallationToAdministrators; Write-Output ('RpcAuthnLevelPrivacyEnabled ^(0=Fix 11b^): ' + $r1); Write-Output ('RpcUseNamedPipeProtocol ^(1=Fix 709^):     ' + $r2); Write-Output ('RpcProtocols ^(7=Fix 709/bc4^):            ' + $r3); Write-Output ('RestrictDriverInstallToAdmin ^(0=PnP^):    ' + $r4)"

echo.
echo --- 3. Profil Jaringan ^& Pemblokir Lokal ^(VPN / AV / Firewall Block^) ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-NetConnectionProfile | Format-Table Name, InterfaceAlias, NetworkCategory -AutoSize"
call :CEK_PEMBLOKIR_LOKAL

echo.
echo --- 4. Daftar Printer, Port TCP/IP SNMP ^& Status Offline ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-Printer -EA 0 | Select-Object Name, Shared, ShareName, PortName, DriverName | Format-Table -AutoSize; $off = @(Get-CimInstance Win32_Printer -EA 0 | Where-Object { $_.WorkOffline -eq $true }); if ($off.Count -gt 0) { Write-Output ('      [!] Printer berstatus Offline: ' + (($off | Select-Object -ExpandProperty Name) -join ', ') + ' -> Menu [10] opsi [3].') }; $snmp = @(Get-CimInstance Win32_TCPIPPrinterPort -EA 0 | Where-Object { $_.SNMPEnabled -eq $true }); if ($snmp.Count -gt 0) { Write-Output ('      [!] Port TCP/IP dengan SNMP aktif ^(bisa bikin status Offline^): ' + (($snmp | Select-Object -ExpandProperty Name) -join ', ') + ' -> Menu [10] opsi [3].') }"

echo --- 5. Tes Koneksi, AP Isolation Wi-Fi ^& VLAN ke PC Server Printer ^(Opsional^) ---
set "TEST_IP="
set /p "TEST_IP=Masukkan IP / Nama PC Server Printer [Enter = lewati]: "
if "%TEST_IP%"=="" goto END_DIAG
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:TEST_IP.Trim(); $p445 = Test-NetConnection -ComputerName $ip -Port 445 -WarningAction SilentlyContinue; $p135 = Test-NetConnection -ComputerName $ip -Port 135 -WarningAction SilentlyContinue; Write-Output ('      Port 445 (SMB) -> Ping: ' + $p445.PingSucceeded + ' | TcpTestSucceeded: ' + $p445.TcpTestSucceeded); Write-Output ('      Port 135 (RPC) -> Ping: ' + $p135.PingSucceeded + ' | TcpTestSucceeded: ' + $p135.TcpTestSucceeded); $ad = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|WireGuard|WARP|VPN|Loopback' } | Select-Object -First 1; if ($ad -and $ip -match '^\d{1,3}(\.\d{1,3}){3}$') { $lip = Get-NetIPAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^169\.254\.' } | Select-Object -First 1; $gw = (Get-NetRoute -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop; if ($lip -and -not $p445.TcpTestSucceeded) { $b1 = ([ipaddress]$lip.IPAddress).GetAddressBytes(); [Array]::Reverse($b1); $u1 = [uint64][BitConverter]::ToUInt32($b1,0); $b2 = ([ipaddress]$ip).GetAddressBytes(); [Array]::Reverse($b2); $u2 = [uint64][BitConverter]::ToUInt32($b2,0); $bs = [uint64][math]::Pow(2, 32 - [int]$lip.PrefixLength); $sameNet = ([math]::Floor($u1 / $bs) -eq [math]::Floor($u2 / $bs)); $gwOk = $false; if ($gw) { $gwOk = Test-Connection -ComputerName $gw -Count 1 -Quiet -ErrorAction SilentlyContinue }; if ($sameNet -and $gwOk -and -not $p445.PingSucceeded) { Write-Output '      [DIAGNOSIS] Gateway bisa di-ping & IP satu subnet tetapi target gagal Ping/445 -> kemungkinan AP/Client Isolation Wi-Fi atau Firewall Server masih Public!' } elseif (-not $sameNet -and $gwOk) { Write-Output '      [DIAGNOSIS] IP beda subnet/VLAN & port 445 gagal -> cek firewall router/MikroTik antar-VLAN (izinkan TCP 445 & 135).' } } }"

:END_DIAG
echo.
pause
goto MENU

:: ============================================================================
:: [6] ROLLBACK REGISTRY PRINTER KE DEFAULT AMAN WINDOWS
:: ============================================================================
:ROLLBACK
cls
echo ========================================================================
echo  [6] KEMBALIKAN REGISTRY PRINTER KE DEFAULT AMAN WINDOWS
echo ========================================================================
echo  Ini akan menghapus key kebijakan printer custom yang ditambahkan script:
echo   - RpcAuthnLevelPrivacyEnabled ^(fix 0x0000011b^)
echo   - RpcUseNamedPipeProtocol ^& RpcProtocols ^(fix 0x00000709 / 0x00000bc4^)
echo   - RestrictDriverInstallationToAdministrators ^(Point and Print^)
echo.
set "KONFIRM="
set /p "KONFIRM=Yakin kembalikan registry printer ke default? (Y/N): "
if /i not "%KONFIRM%"=="Y" goto MENU

reg delete "HKLM\System\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /f >nul 2>&1
reg delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /f >nul 2>&1
reg delete "HKLM\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v RestrictDriverInstallationToAdministrators /f >nul 2>&1
call :RESET_SPOOLER_SILENT

echo.
echo [OK] Registry printer dikembalikan ke default Windows ^& Spooler di-restart.
pause
goto MENU

:: ============================================================================
:: [7] KAMUS LENGKAP KODE ERROR PRINTER SHARING WIN 10 & WIN 11
:: ============================================================================
:KAMUS_ERROR
cls
echo ========================================================================
echo  [7] KAMUS LENGKAP KODE ERROR PRINTER SHARING ^(WINDOWS 10 ^& WINDOWS 11^)
echo ========================================================================
echo.
echo  0x0000011b : Update PrintNightmare memblokir RPC di PC Server Printer.
echo               Solusi: Jalankan Menu [2] di PC SERVER ^(wajib^) ^& Menu [1] Client.
echo.
echo  0x00000709 : Khas Win 11 ^(22H2-24H2^) memaksa RPC over TCP bukan Named Pipes.
echo  0x00000bc4   Solusi: Menu [1] di Client atau pasang lewat Menu [3] Local Port.
echo.
echo  0x00000012 : Belakangnya "012" ^(No more files^): Client gagal ambil file
echo  0x80070012   driver dari Server ^(sering krn beda 32-bit vs 64-bit / print$^).
echo               Solusi: Install driver via Menu [9] lalu sambung via Menu [3].
echo.
echo  0x00000bcb : Kebijakan Point and Print menolak pasang driver tanpa Admin.
echo  0x0000007c   Solusi: Install driver lokal via Menu [9] atau buka di Menu [4].
echo.
echo  0x000006ba : RPC server unavailable: PC Server mati/sleep, Spooler server
echo               mati, atau port 135/445 diblokir Firewall/VPN/AP Isolation.
echo               Solusi: Menu [2] di PC Server ^& cek VPN/AP via Menu [10] opsi [8].
echo.
echo  0x000006d9 : Service Windows Firewall ^(mpssvc^) di-disable total.
echo               Solusi: Menu [1] otomatis menghidupkan kembali mpssvc.
echo.
echo  0x0000052e : Logon failure ^(belum simpan password Server / pakai PIN Hello^).
echo               Solusi: Isi Username/Password akun Windows asli di Menu [3].
echo.
echo  0x00000005 : Access is denied ^(izin Everyone:Print hilang / salah akun^).
echo               Solusi: Menu [10] opsi [2] di PC Server untuk buka izin Print.
echo.
echo  Error 1219 : Konflik multi-sesi SMB ^(sudah konek sebagai user lain/Guest^).
echo               Solusi: Otomatis di Menu [3] atau bersihkan via Menu [10] opsi [1].
echo.
echo  0x0000007a : Nama Share kepanjangan ^(^>31 char^), berspasi/simbol, atau konflik
echo  0x00000057   parameter driver V3/V4. Solusi: Rapikan via Menu [10] opsi [6].
echo.
echo  0x0000007e : Module DLL driver korup / konflik driver lama / PC Client ARM64.
echo  0x0000000a   Solusi: Bersihkan ^& pasang ulang driver di Menu [10] opsi [5].
echo.
echo  0x800f0247 : File .inf lama ^(Win7/8 atau 32-bit unsigned^) ditolak Win 11.
echo               Solusi: Pakai driver resmi 64-bit atau Menu [9] opsi [4] ^(WinUpdate^).
echo.
echo  0x80070035 : Network path not found ^(VPN aktif / profil Public / IP berubah^).
echo               Solusi: Menu [1], update IP via Menu [10] opsi [4], atau cek [8].
echo.
echo  Offline /  : PC Server Sleep / USB Selective Suspend / IP DHCP berubah /
echo  Cetak Acak   SNMP Port 9100 aktif / salah driver.
echo               Solusi: Menu [10] opsi [3] ^(Offline^), [4] ^(IP^), [5] ^(Driver^), [7] ^(9100^).
echo ========================================================================
pause
goto MENU

:: ============================================================================
:: SUBROUTINE HELPER
:: ============================================================================
:RESET_SPOOLER_SILENT
net stop spooler >nul 2>&1
del /f /q "%SystemRoot%\System32\spool\PRINTERS\*.*" >nul 2>&1
net start spooler >nul 2>&1
exit /b 0

:CEK_PEMBLOKIR_LOKAL
powershell -NoProfile -ExecutionPolicy Bypass -Command "$warn = 0; $avs = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows Defender' }); $fws = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName FirewallProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows' }); if ($avs.Count -gt 0 -or $fws.Count -gt 0) { $warn++; $names = @($avs + $fws | Select-Object -ExpandProperty displayName -Unique) -join ', '; Write-Output ('      [!] Terdeteksi Security/AV Pihak ke-3: ' + $names); Write-Output '          Solusi: Ubah jaringan kantor ke Trusted/Private di pengaturan AV/Firewall tersebut.' }; $blockOut = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.DefaultOutboundAction -eq 'Block' }); if ($blockOut.Count -gt 0) { $warn++; $pNames = ($blockOut | Select-Object -ExpandProperty Name) -join ', '; Write-Output ('      [!] Firewall DefaultOutboundAction=Block pada: ' + $pNames) }; $portRules = @(Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','135') -or $_.LocalPort -in @('445','135') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' }); if ($portRules.Count -gt 0) { $warn++; $rNames = ($portRules | Select-Object -ExpandProperty DisplayName -Unique) -join ', '; Write-Output ('      [!] Ada rule Firewall Block di port 445/135: ' + $rNames) }; $vpns = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and ($_.InterfaceDescription -match 'ProTUN|Proton|Tunnel|NordLynx|Mullvad|Surfshark|Cloudflare|WARP|WireGuard|TAP|TUN|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale|Hamachi|Radmin' -or $_.Name -match 'VPN|ProTUN|Tunnel|WARP|WireGuard|Tailscale|ZeroTier') }); if ($vpns.Count -gt 0) { $warn++; $vNames = ($vpns | ForEach-Object { $_.Name + ' (' + $_.InterfaceDescription + ')' }) -join '; '; Write-Output ('      [!] VPN / Tunnel Aktif Terdeteksi: ' + $vNames); Write-Output '          Solusi: Disconnect VPN atau aktifkan Allow LAN Connections di aplikasi VPN.' }; if ($warn -eq 0) { Write-Output '      [OK] Tidak ada pemblokir lokal (AV/VPN/Firewall aman).' }"
exit /b 0

:SEARCH_PRINTERS
cls
echo ========================================================================
echo  [8] SCAN OTOMATIS IP, USER, ^& PRINTER READY ^(PC SHARE ^& LAN/Wi-Fi^)
echo ========================================================================
echo  Fitur ini memeriksa identitas/kredensial SMB di PC ini lalu memindai
echo  seluruh subnet IPv4 aktif untuk menemukan IP server, nama share, user
echo  terdeteksi, driver server, serta printer LAN/Wi-Fi ^(Port 9100^).
echo.
echo --- Identitas PC Ini, Koneksi SMB ^& User Tersimpan ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "Write-Output ('      PC / User Aktif   : ' + $env:COMPUTERNAME + ' | ' + $env:USERDOMAIN + '\' + $env:USERNAME); $myIps = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notmatch '^169\.254\.' } | Select-Object -ExpandProperty IPAddress); if ($myIps.Count -gt 0) { Write-Output ('      IPv4 Lokal PC Ini : ' + ($myIps -join ', ')) }; $smbs = @(Get-SmbConnection -ErrorAction SilentlyContinue); if ($smbs.Count -gt 0) { Write-Output '      Koneksi SMB Aktif :'; foreach ($s in $smbs) { Write-Output ('        -> Server: ' + $s.ServerName + ' | Share: ' + $s.ShareName + ' | User: ' + $s.UserName) } } else { Write-Output '      Koneksi SMB Aktif : (belum ada)' }; $sess = @(Get-SmbSession -ErrorAction SilentlyContinue); if ($sess.Count -gt 0) { Write-Output '      Client Terhubung  :'; foreach ($ss in $sess) { Write-Output ('        -> Dari: ' + $ss.ClientComputerName + ' | User: ' + $ss.ClientUserName) } }; $ck = @(cmdkey /list 2>$null); $curT = ''; $creds = @(); foreach ($ln in $ck) { if ($ln -match '^\s*Target:\s*(.+)$') { $curT = $matches[1].Trim() } elseif ($ln -match '^\s*(?:User|Pengguna):\s*(.+)$') { $cu = $matches[1].Trim(); if ($curT -and $curT -notmatch 'MicrosoftAccount|SSO_|LegacyGeneric|git:|vscode|WindowsLive|Xbox|OneDrive|VirtualApp|Adobe|Google') { $cleanT = ($curT -replace '^(Domain|Generic):target=', ''); $creds += ($cleanT + ' [User: ' + $cu + ']') }; $curT = '' } }; if ($creds.Count -gt 0) { Write-Output '      User Tersimpan    :'; foreach ($c in ($creds | Select-Object -Unique)) { Write-Output ('        -> ' + $c) } } else { Write-Output '      User Tersimpan    : (tidak ada kredensial LAN tersimpan)' }"
echo.
echo --- Cek Pemblokir Lokal ^(AV/Firewall/VPN^) ---
call :CEK_PEMBLOKIR_LOKAL
echo.
call :SCAN_SHARED_PRINTERS
echo.
if "%DETECTED_PRT_IP%"=="" goto SEARCH_NO_DETECT
echo [INFO] Target printer tersimpan untuk sesi ini:
echo        - IP Server      : %DETECTED_PRT_IP%
if not "%DETECTED_PRT_SHARE%"=="" echo        - Nama Share     : %DETECTED_PRT_SHARE%
if "%DETECTED_PRT_SHARE%"=="" echo        - Nama Share     : ^(butuh login / cek Menu [3]^)
if not "%DETECTED_PRT_USER%"=="" echo        - User Terdeteksi: %DETECTED_PRT_USER%
if "%DETECTED_PRT_USER%"=="" echo        - User Terdeteksi: ^(Guest / cek whoami di PC Server^)
if not "%DETECTED_PRT_DRV%"=="" echo        - Driver Server  : %DETECTED_PRT_DRV%
if "%DETECTED_PRT_DRV%"=="" echo        - Driver Server  : ^(belum terbaca otomatis^)
echo.
set "GO_PAIR="
set /p "GO_PAIR=Mau langsung sambungkan printer lewat Menu [3]? (Y/N): "
if /i "%GO_PAIR%"=="Y" goto PAIR_LOCAL_PORT
goto MENU

:SEARCH_NO_DETECT
pause
goto MENU

:SCAN_SHARED_PRINTERS
set "DETECTED_PRT_IP="
set "DETECTED_PRT_SHARE="
set "DETECTED_PRT_USER="
set "DETECTED_PRT_DRV="
set "PRT_IP_OUT=%TEMP%\win_prt_ip.txt"
set "PRT_SHARE_OUT=%TEMP%\win_prt_share.txt"
set "PRT_USER_OUT=%TEMP%\win_prt_user.txt"
set "PRT_DRV_OUT=%TEMP%\win_prt_drv.txt"
set "SCAN_SMB_OUT=%TEMP%\win_scan_smb.txt"
set "SCAN_RAW_OUT=%TEMP%\win_scan_raw.txt"
if exist "%PRT_IP_OUT%" del /f /q "%PRT_IP_OUT%" >nul 2>&1
if exist "%PRT_SHARE_OUT%" del /f /q "%PRT_SHARE_OUT%" >nul 2>&1
if exist "%PRT_USER_OUT%" del /f /q "%PRT_USER_OUT%" >nul 2>&1
if exist "%PRT_DRV_OUT%" del /f /q "%PRT_DRV_OUT%" >nul 2>&1
if exist "%SCAN_SMB_OUT%" del /f /q "%SCAN_SMB_OUT%" >nul 2>&1
if exist "%SCAN_RAW_OUT%" del /f /q "%SCAN_RAW_OUT%" >nul 2>&1

powershell -NoProfile -ExecutionPolicy Bypass -Command "$adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|NordLynx|Mullvad|Surfshark|Cloudflare|WARP|WireGuard|TAP|TUN|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale|Hamachi|Radmin|Virtual|Hyper-V|VMware|VirtualBox|Loopback' }); $cand = @(); foreach ($ad in $adapters) { $ip = Get-NetIPAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^169\.254\.' -and $_.IPAddress -ne '127.0.0.1' } | Select-Object -First 1; if ($ip) { $rt = Get-NetRoute -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1; $prio = 10; if ($rt) { $prio = 1 } elseif ($ad.InterfaceDescription -match 'Wi-Fi|Wireless|Ethernet|Realtek|Intel|Qualcomm|MediaTek|Broadcom|Killer') { $prio = 5 }; $cand += [PSCustomObject]@{ Adapter = $ad; IP = $ip; Prio = $prio } } }; if ($cand.Count -eq 0) { $defRt = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1; if ($defRt) { $ip = Get-NetIPAddress -InterfaceIndex $defRt.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^169\.254\.' -and $_.IPAddress -ne '127.0.0.1' } | Select-Object -First 1; $ad = Get-NetAdapter -InterfaceIndex $defRt.InterfaceIndex -ErrorAction SilentlyContinue; if ($ip -and $ad) { $cand += [PSCustomObject]@{ Adapter = $ad; IP = $ip; Prio = 20 } } } }; $picked = $cand | Sort-Object Prio | Select-Object -First 1; if (-not $picked) { Write-Output '      [!] Tidak ditemukan adapter Wi-Fi/LAN IPv4 aktif untuk pemindaian.'; return }; $localIpStr = $picked.IP.IPAddress; $prefix = [int]$picked.IP.PrefixLength; if ($prefix -lt 21 -or $prefix -gt 30) { Write-Output ('      [!] Prefix subnet /' + $prefix + ' di luar rentang auto-scan (/21 s.d. /30), fallback ke /24 lokal.'); $prefix = 24 }; $ipBytes = ([System.Net.IPAddress]::Parse($localIpStr)).GetAddressBytes(); [Array]::Reverse($ipBytes); $ipInt = [uint64][System.BitConverter]::ToUInt32($ipBytes, 0); $blockSize = [uint64][math]::Pow(2, 32 - $prefix); $netInt = [uint64]([math]::Floor($ipInt / $blockSize) * $blockSize); $bcastInt = $netInt + $blockSize - 1; $firstHost = $netInt + 1; $lastHost = $bcastInt - 1; $toIp = { param($num) return ('' + (($num -shr 24) -band 255) + '.' + (($num -shr 16) -band 255) + '.' + (($num -shr 8) -band 255) + '.' + ($num -band 255)) }; $firstIpStr = & $toIp $firstHost; $lastIpStr = & $toIp $lastHost; $targets = New-Object System.Collections.Generic.List[string]; for ($n = $firstHost; $n -le $lastHost; $n++) { if ($n -eq $ipInt) { continue }; $targets.Add((& $toIp $n)) }; Write-Output ('      Adapter aktif  : ' + $picked.Adapter.Name + ' (' + $picked.Adapter.InterfaceDescription + ')'); Write-Output ('      Subnet dipindai: ' + $firstIpStr + ' s.d. ' + $lastIpStr + ' (/' + $prefix + ', ' + $targets.Count + ' host)'); Write-Output '      Memindai port 445 (Windows Share) & 9100 (Printer LAN/WiFi), harap tunggu...'; $scanPort = { param($ipList, $portNum, $outList) for ($i = 0; $i -lt $ipList.Count; $i += 64) { $end = [Math]::Min($i + 63, $ipList.Count - 1); $batch = @(); for ($j = $i; $j -le $end; $j++) { $addr = $ipList[$j]; $cli = $null; try { $cli = New-Object System.Net.Sockets.TcpClient; $iar = $cli.BeginConnect($addr, $portNum, $null, $null); $batch += [PSCustomObject]@{ IP = $addr; Client = $cli; Async = $iar } } catch { if ($cli) { try { $cli.Close() } catch {} } } }; $deadline = [DateTime]::UtcNow.AddMilliseconds(350); foreach ($item in $batch) { try { $rem = [int][Math]::Max(1, ($deadline - [DateTime]::UtcNow).TotalMilliseconds); if ($item.Async.AsyncWaitHandle.WaitOne($rem, $false)) { $item.Client.EndConnect($item.Async); if ($item.Client.Connected) { $outList.Add($item.IP) } } } catch {} finally { try { $item.Client.Close() } catch {} } } } }; $smbHosts = New-Object System.Collections.Generic.List[string]; $rawHosts = New-Object System.Collections.Generic.List[string]; & $scanPort $targets 445 $smbHosts; & $scanPort $targets 9100 $rawHosts; $utf8NoBom = New-Object System.Text.UTF8Encoding($false); if ($env:SCAN_SMB_OUT -and $smbHosts.Count -gt 0) { [System.IO.File]::WriteAllLines($env:SCAN_SMB_OUT, $smbHosts, $utf8NoBom) }; if ($env:SCAN_RAW_OUT -and $rawHosts.Count -gt 0) { [System.IO.File]::WriteAllLines($env:SCAN_RAW_OUT, $rawHosts, $utf8NoBom) }"

powershell -NoProfile -ExecutionPolicy Bypass -Command "$smbHosts = @(); if ($env:SCAN_SMB_OUT -and (Test-Path -LiteralPath $env:SCAN_SMB_OUT)) { $smbHosts = @([System.IO.File]::ReadAllLines($env:SCAN_SMB_OUT, [System.Text.Encoding]::UTF8) | Where-Object { $_ -and $_.Trim() -ne '' }) }; $getHost = { param($ip) try { $iar = [System.Net.Dns]::BeginGetHostEntry($ip, $null, $null); if ($iar.AsyncWaitHandle.WaitOne(400, $false)) { $he = [System.Net.Dns]::EndGetHostEntry($iar); if ($he -and $he.HostName) { return $he.HostName } } } catch {}; return '-' }; $runExe = { param($exe, $argStr, $ms) try { $psi = New-Object System.Diagnostics.ProcessStartInfo; $psi.FileName = $exe; $psi.Arguments = $argStr; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $p = [System.Diagnostics.Process]::Start($psi); $to = $p.StandardOutput.ReadToEndAsync(); $te = $p.StandardError.ReadToEndAsync(); if (-not $p.WaitForExit($ms)) { try { $p.Kill() } catch {}; return '' }; $p.WaitForExit(); return $to.Result } catch { return '' } }; $getRemInfo = { param($ip) $res = [PSCustomObject]@{ Map = @{}; JobUser = '' }; try { $ps = [PowerShell]::Create(); [void]$ps.AddScript('param($h) $m=@{}; $u=$null; try { Get-Printer -ComputerName $h -ErrorAction Stop | ForEach-Object { if ($_.ShareName) { $m[$_.ShareName.ToLower()] = $_.DriverName }; if ($_.Name) { $m[$_.Name.ToLower()] = $_.DriverName }; if (-not $u) { try { $j = Get-PrintJob -ComputerName $h -PrinterName $_.Name -ErrorAction SilentlyContinue | Select-Object -First 1; if ($j -and $j.UserName) { $u = $j.UserName } } catch {} } } } catch {}; [PSCustomObject]@{ Map = $m; JobUser = $u }').AddArgument($ip); $ar = $ps.BeginInvoke(); if ($ar.AsyncWaitHandle.WaitOne(1500, $false)) { $out = $ps.EndInvoke($ar); if ($out -and $out.Count -gt 0) { $res = $out[0] } } else { try { $ps.BeginStop($null, $null) } catch {} }; $ps.Dispose() } catch {}; return $res }; $savedUsers = @{}; try { $ck = @(cmdkey /list 2>$null); $curT = ''; foreach ($ln in $ck) { if ($ln -match '^\s*Target:\s*(.+)$') { $curT = $matches[1].Trim() } elseif ($ln -match '^\s*(?:User|Pengguna):\s*(.+)$') { $cu = $matches[1].Trim(); if ($curT -and $cu) { $k = ($curT -replace '^(Domain|Generic):target=', '').Trim().ToLower(); if ($k -and -not $savedUsers.ContainsKey($k)) { $savedUsers[$k] = $cu }; if ($k -match '(\d{1,3}(?:\.\d{1,3}){3})' -and -not $savedUsers.ContainsKey($matches[1])) { $savedUsers[$matches[1]] = $cu } }; $curT = '' } } } catch {}; $activeUsers = @{}; try { foreach ($sc in @(Get-SmbConnection -ErrorAction SilentlyContinue)) { if ($sc.ServerName -and $sc.UserName) { $activeUsers[$sc.ServerName.ToLower()] = $sc.UserName } } } catch {}; $bestIp = ''; $bestShare = ''; $bestUser = ''; $bestDrv = ''; $fallbackIp = ''; $fallbackUser = ''; $smbListed = 0; $needLoginCount = 0; Write-Output ''; Write-Output '--- Hasil Scan IP, User, & Windows Printer Sharing (Port 445 SMB) ---'; foreach ($ip in $smbHosts) { $hName = & $getHost $ip; $nbHost = '-'; $wgName = '-'; $nbUser = ''; $nbOut = & $runExe 'nbtstat.exe' ('-A ' + $ip) 1200; if ($nbOut) { foreach ($nl in ($nbOut -split '\r?\n')) { if ($nl -match '^\s*([^\s<]+)\s+<([0-9A-Fa-f]{2})>\s+(UNIQUE|GROUP)\b') { $nm = $matches[1].Trim(); $code = $matches[2].ToUpper(); $typ = $matches[3].ToUpper(); if ($code -eq '00' -and $typ -eq 'UNIQUE' -and $nbHost -eq '-') { $nbHost = $nm } elseif ($code -eq '00' -and $typ -eq 'GROUP' -and $wgName -eq '-') { $wgName = $nm } elseif ($code -eq '03' -and $typ -eq 'UNIQUE' -and -not $nbUser -and $nm -ne $nbHost -and $nm -notmatch '\$$') { $nbUser = $nm } } } }; $dispHost = $hName; if ($dispHost -eq '-' -and $nbHost -ne '-') { $dispHost = $nbHost }; $uList = @(); $keyCand = @($ip.ToLower()); if ($nbHost -ne '-') { $keyCand += $nbHost.ToLower() }; if ($hName -ne '-') { $keyCand += $hName.ToLower(); $keyCand += ($hName.Split('.')[0]).ToLower() }; foreach ($kc in $keyCand) { if ($activeUsers.ContainsKey($kc)) { $uList += $activeUsers[$kc] } }; foreach ($kc in $keyCand) { if ($savedUsers.ContainsKey($kc)) { $uList += $savedUsers[$kc] } }; $qOut = & $runExe 'quser.exe' ('/server:' + $ip) 900; if ($qOut) { foreach ($ql in ($qOut -split '\r?\n')) { if ($ql -match '^\s*>?([^\s]+)\s+(?:\S+\s+)?\d+\s+(Active|Disc|Aktif)\b') { $qu = $matches[1].Trim(); if ($qu -and $qu -notmatch '^(USERNAME|Error|No)$') { $uList += $qu } } } }; if ($nbUser) { $uList += $nbUser }; $remInfo = & $getRemInfo $ip; if ($remInfo.JobUser) { $uList += $remInfo.JobUser }; $uList = @($uList | Where-Object { $_ -and $_.Trim() -ne '' } | Select-Object -Unique); $firstU = ''; if ($uList.Count -gt 0) { $firstU = $uList[0] }; $uDisp = '(Guest / cek whoami di Server)'; if ($uList.Count -gt 0) { $uDisp = ($uList -join ', ') }; $nvOut = @(& net view ('\\' + $ip) 2>$null); $nvExit = $LASTEXITCODE; $shares = @(); foreach ($ln in $nvOut) { if ($ln -notmatch '\s{2,}Disk(?:\s|$)' -and $ln -match '^(.+?)\s{2,}Print\b') { $sh = $matches[1].Trim(); if ($sh -and $sh -ne 'Share name') { $shares += $sh } } }; if ($shares.Count -gt 0) { foreach ($s in $shares) { $smbListed++; $drvDisp = '(cek menu [3])'; $drvVal = ''; if ($remInfo.Map -and $remInfo.Map.ContainsKey($s.ToLower())) { $drvVal = $remInfo.Map[$s.ToLower()]; $drvDisp = $drvVal }; Write-Output ('      [READY SHARE] \\' + $ip + '\' + $s); Write-Output ('         -> Host: ' + $dispHost + ' | Group: ' + $wgName + ' | User: ' + $uDisp + ' | Driver: ' + $drvDisp); if (-not $bestIp) { $bestIp = $ip; $bestShare = $s; $bestUser = $firstU; $bestDrv = $drvVal } } } elseif ($nvExit -ne 0) { $smbListed++; $needLoginCount++; Write-Output ('      [PC AKTIF - BUTUH LOGIN] ' + $ip + ' (Port 445 Open)'); Write-Output ('         -> Host: ' + $dispHost + ' | Group: ' + $wgName + ' | User: ' + $uDisp); if (-not $fallbackIp) { $fallbackIp = $ip; $fallbackUser = $firstU } } }; if ($smbListed -eq 0) { Write-Output '      (Tidak ada PC Windows Printer Share aktif yang ditemukan di Port 445)' }; if ($needLoginCount -gt 0) { Write-Output ''; Write-Output '      [CATATAN USER] Windows tidak menyiarkan daftar akun/password PC lain di jaringan.'; Write-Output '                     Untuk PC berstatus [BUTUH LOGIN], cek username di PC Server dgn: whoami' }; $finalIp = $bestIp; $finalShare = $bestShare; $finalUser = $bestUser; $finalDrv = $bestDrv; if (-not $finalIp -and $fallbackIp) { $finalIp = $fallbackIp; $finalShare = ''; $finalUser = $fallbackUser; $finalDrv = '' }; if ($finalIp -and $env:PRT_IP_OUT) { [System.IO.File]::WriteAllText($env:PRT_IP_OUT, $finalIp, [System.Text.Encoding]::ASCII) }; if ($finalShare -and $env:PRT_SHARE_OUT) { [System.IO.File]::WriteAllText($env:PRT_SHARE_OUT, $finalShare, [System.Text.Encoding]::ASCII) }; if ($finalUser -and $env:PRT_USER_OUT) { [System.IO.File]::WriteAllText($env:PRT_USER_OUT, $finalUser, [System.Text.Encoding]::ASCII) }; if ($finalDrv -and $env:PRT_DRV_OUT) { [System.IO.File]::WriteAllText($env:PRT_DRV_OUT, $finalDrv, [System.Text.Encoding]::ASCII) }"

powershell -NoProfile -ExecutionPolicy Bypass -Command "$rawHosts = @(); if ($env:SCAN_RAW_OUT -and (Test-Path -LiteralPath $env:SCAN_RAW_OUT)) { $rawHosts = @([System.IO.File]::ReadAllLines($env:SCAN_RAW_OUT, [System.Text.Encoding]::UTF8) | Where-Object { $_ -and $_.Trim() -ne '' }) }; $getHost = { param($ip) try { $iar = [System.Net.Dns]::BeginGetHostEntry($ip, $null, $null); if ($iar.AsyncWaitHandle.WaitOne(400, $false)) { $he = [System.Net.Dns]::EndGetHostEntry($iar); if ($he -and $he.HostName) { return $he.HostName } } } catch {}; return '-' }; $getHttpTitle = { param($ip) $c = $null; try { $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($ip, 80, $null, $null); if ($ar.AsyncWaitHandle.WaitOne(450, $false)) { $c.EndConnect($ar); if ($c.Connected) { $st = $c.GetStream(); $st.ReadTimeout = 450; $st.WriteTimeout = 450; $req = [System.Text.Encoding]::ASCII.GetBytes(('GET / HTTP/1.0' + [char]13 + [char]10 + 'Host: ' + $ip + [char]13 + [char]10 + [char]13 + [char]10)); $st.Write($req, 0, $req.Length); $buf = New-Object byte[] 4096; $tot = 0; try { while ($tot -lt 4096) { $n = $st.Read($buf, $tot, 4096 - $tot); if ($n -le 0) { break }; $tot += $n } } catch {}; $html = [System.Text.Encoding]::UTF8.GetString($buf, 0, $tot); if ($html -match '(?is)<title>\s*([^<]+?)\s*</title>') { return (($matches[1] -replace '\s+', ' ').Trim()) } } } } catch {} finally { if ($c) { try { $c.Close() } catch {} } }; return '-' }; if ($rawHosts.Count -gt 0) { Write-Output ''; Write-Output '--- Printer Jaringan Langsung LAN / Wi-Fi (Port 9100) ---'; foreach ($ip in $rawHosts) { $hName = & $getHost $ip; $mTitle = & $getHttpTitle $ip; Write-Output ('      [PRINTER LAN/WiFi] ' + $ip + ' (Port 9100 Ready | Host: ' + $hName + ' | Model: ' + $mTitle + ' | User: Direct TCP/IP)') } }; $hasSmb = ($env:PRT_IP_OUT -and (Test-Path -LiteralPath $env:PRT_IP_OUT)); if (-not $hasSmb -and $rawHosts.Count -eq 0) { Write-Output ''; Write-Output '      [!] Tidak ada PC Printer Share (445) atau Printer LAN/WiFi (9100) yang merespons di subnet ini.' } elseif (-not $hasSmb -and $rawHosts.Count -gt 0) { Write-Output ''; Write-Output '      [INFO] Terdeteksi printer LAN/WiFi (Port 9100), bukan Windows PC Share.'; Write-Output '             Pasang langsung lewat Menu [10] opsi [7] (TCP/IP Port 9100 tanpa SNMP).' }"

if exist "%SCAN_SMB_OUT%" del /f /q "%SCAN_SMB_OUT%" >nul 2>&1
if exist "%SCAN_RAW_OUT%" del /f /q "%SCAN_RAW_OUT%" >nul 2>&1
if exist "%PRT_IP_OUT%" (
    set /p "DETECTED_PRT_IP=" <"%PRT_IP_OUT%"
    del /f /q "%PRT_IP_OUT%" >nul 2>&1
)
if exist "%PRT_SHARE_OUT%" (
    set /p "DETECTED_PRT_SHARE=" <"%PRT_SHARE_OUT%"
    del /f /q "%PRT_SHARE_OUT%" >nul 2>&1
)
if exist "%PRT_USER_OUT%" (
    set /p "DETECTED_PRT_USER=" <"%PRT_USER_OUT%"
    del /f /q "%PRT_USER_OUT%" >nul 2>&1
)
if exist "%PRT_DRV_OUT%" (
    set /p "DETECTED_PRT_DRV=" <"%PRT_DRV_OUT%"
    del /f /q "%PRT_DRV_OUT%" >nul 2>&1
)
exit /b 0

:: ============================================================================
:: [9] INSTALL DRIVER PRINTER OTOMATIS / SERVER / INF / EXE / WINDOWS UPDATE
:: ============================================================================
:MENU_INSTALL_DRIVER
cls
echo ========================================================================
echo  [9] INSTALL DRIVER PRINTER OTOMATIS / SERVER / INF / EXE / WINUPDATE
echo ========================================================================
echo  Gunakan menu ini sebelum Menu [3] apabila driver printer resmi belum
echo  terpasang di PC Client ini ^(mengatasi error 0x00000012 ^& 0x00000709^).
echo.
set "DEF_DRV_HINT=%DETECTED_PRT_DRV%"
if "%DEF_DRV_HINT%"=="" set "DEF_DRV_HINT=%DETECTED_PRT_SHARE%"
set "DRV_TARGET_HINT="
if not "%DEF_DRV_HINT%"=="" goto ASK_MENU9_DET
set /p "DRV_TARGET_HINT=Ketik nama/seri printer target [misal Epson L3210, Enter = Umum]: "
goto RUN_MENU9_FLOW

:ASK_MENU9_DET
set /p "DRV_TARGET_HINT=Nama/seri printer target [Enter = %DEF_DRV_HINT%]: "
if "%DRV_TARGET_HINT%"=="" set "DRV_TARGET_HINT=%DEF_DRV_HINT%"

:RUN_MENU9_FLOW
call :INSTALL_DRIVER_FLOW
goto MENU

:INSTALL_DRIVER_FLOW
:INST_DRV_ASK
cls
echo ========================================================================
echo  INSTALASI DRIVER PRINTER LOKAL ^(64-BIT / LOKAL CLIENT^)
echo ========================================================================
if not "%DRV_TARGET_HINT%"=="" echo  Printer / Driver Target : %DRV_TARGET_HINT%
if "%DRV_TARGET_HINT%"=="" echo  Printer / Driver Target : ^(Umum / semua seri^)
if not "%SERVER_IP%"=="" if not "%SHARE_NAME%"=="" echo  Share Server Aktif      : \\%SERVER_IP%\%SHARE_NAME%
echo.
echo   [1] Otomatis dari Windows DriverStore + Scan Folder Downloads/Desktop
echo   [2] Tarik Driver Otomatis dari PC Server Printer ^(\\IP\Share^)
echo   [3] Install dari File .inf / Folder Driver / Installer .exe atau .msi
echo   [4] Buka Wizard Windows Update Driver ^(PrintUIEntry /id^)
echo   [5] Pasang Class/Universal Driver Bawaan atau Cari Microsoft Catalog
echo.
echo   [0] Selesai ^& Kembali
echo ========================================================================
set "DRV_CH="
set /p "DRV_CH=Pilih metode instalasi driver [0-5]: "

if "%DRV_CH%"=="1" goto INST_DRV_AUTO
if "%DRV_CH%"=="2" goto INST_DRV_SERVER
if "%DRV_CH%"=="3" goto INST_DRV_PATH
if "%DRV_CH%"=="4" goto INST_DRV_WINUPDATE
if "%DRV_CH%"=="5" goto INST_DRV_FALLBACK
if "%DRV_CH%"=="0" exit /b 0
echo.
echo [!] Pilihan tidak valid.
timeout /t 2 >nul
goto INST_DRV_ASK

:INST_DRV_AUTO
echo.
echo --- [1] Mencari driver di Windows DriverStore, Downloads, ^& Desktop ---
set "AUTO_INF_OUT=%TEMP%\win_auto_inf.txt"
set "AUTO_DONE_OUT=%TEMP%\win_auto_done.txt"
if exist "%AUTO_INF_OUT%" del /f /q "%AUTO_INF_OUT%" >nul 2>&1
if exist "%AUTO_DONE_OUT%" del /f /q "%AUTO_DONE_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$hint = ($env:DRV_TARGET_HINT + ' ' + $env:SHARE_NAME).Trim(); $directOk = $false; if ($env:DRV_TARGET_HINT) { $dh = $env:DRV_TARGET_HINT.Trim(); try { if (Get-PrinterDriver -Name $dh -ErrorAction SilentlyContinue) { Write-Output ('      [OK] Driver sudah terpasang: ' + $dh); $directOk = $true } else { Add-PrinterDriver -Name $dh -ErrorAction Stop; Write-Output ('      [OK] Driver langsung dipasang dari DriverStore: ' + $dh); $directOk = $true } } catch {} }; if ($directOk) { if ($env:AUTO_DONE_OUT) { [System.IO.File]::WriteAllText($env:AUTO_DONE_OUT, 'OK', [System.Text.Encoding]::ASCII) }; return }; $modToks = @(); $brandToks = @(); foreach ($m in [regex]::Matches($hint.ToLower(), '[a-z]*\d+[a-z0-9]*')) { $tv = $m.Value; if ($tv.Length -ge 3 -and $tv -notmatch '^(v3|v4|x64|x86|32bit|64bit)$') { $modToks += $tv; if ($tv -match '^([a-z]+\d{2,})[a-z]+$') { $modToks += $matches[1] } } }; foreach ($br in @('epson','canon','brother','ricoh','xerox','kyocera','samsung','fuji','pantum','zebra','xprinter','hp')) { if ($hint.ToLower() -match ('\b' + $br + '\b') -or $hint.ToLower().StartsWith($br)) { $brandToks += $br } }; $modToks = @($modToks | Select-Object -Unique); $brandToks = @($brandToks | Select-Object -Unique); $infs = New-Object System.Collections.Generic.List[object]; $dirs = @((Join-Path $env:USERPROFILE 'Downloads'), (Join-Path $env:USERPROFILE 'Desktop'), (Get-Location).Path); foreach ($root in $dirs) { if (Test-Path -LiteralPath $root) { $q = New-Object System.Collections.Generic.Queue[object]; $q.Enqueue([PSCustomObject]@{ P = $root; D = 0; Src = 'USER' }); while ($q.Count -gt 0) { $cur = $q.Dequeue(); try { Get-ChildItem -LiteralPath $cur.P -Filter '*.inf' -File -ErrorAction SilentlyContinue | ForEach-Object { $infs.Add([PSCustomObject]@{ File = $_; Bonus = 5 }) } } catch {}; if ($cur.D -lt 3) { try { Get-ChildItem -LiteralPath $cur.P -Directory -ErrorAction SilentlyContinue | ForEach-Object { $q.Enqueue([PSCustomObject]@{ P = $_.FullName; D = ($cur.D + 1); Src = 'USER' }) } } catch {} } } } }; $dsRoot = 'C:\Windows\System32\DriverStore\FileRepository'; if (Test-Path -LiteralPath $dsRoot) { Get-ChildItem -LiteralPath $dsRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(prn|epson|canon|hp|brother|ricoh|xerox|kyocera|samsung|fuji|pantum|oki|lexmark|zebra|tsc|xprinter|pos)' -or $_.Name -match '^oem' } | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Filter '*.inf' -File -ErrorAction SilentlyContinue | ForEach-Object { $infs.Add([PSCustomObject]@{ File = $_; Bonus = 0 }) } } }; $bestPath = ''; $bestScore = 0; foreach ($item in $infs) { $f = $item.File; if ($f.Length -gt 8388608) { continue }; $txt = ''; try { $txt = [System.IO.File]::ReadAllText($f.FullName) } catch { continue }; if ($txt -notmatch '(?im)^\s*Class\s*=\s*Printer\b') { continue }; $sc = 0; $lowTxt = $txt.ToLower(); $lowPath = $f.FullName.ToLower(); foreach ($tk in $modToks) { if ($lowTxt.Contains($tk) -or $lowPath.Contains($tk)) { $sc += 20 } }; foreach ($br in $brandToks) { if ($lowTxt.Contains($br) -or $lowPath.Contains($br)) { $sc += 4 } }; if ($sc -gt 0) { $sc += $item.Bonus }; if ($sc -gt $bestScore) { $bestScore = $sc; $bestPath = $f.FullName } }; if ($bestPath -and ($bestScore -ge 10 -or ($modToks.Count -eq 0 -and $bestScore -ge 4))) { Write-Output ('      [OK] Ditemukan INF kandidat (skor ' + $bestScore + '): ' + $bestPath); if ($env:AUTO_INF_OUT) { [System.IO.File]::WriteAllText($env:AUTO_INF_OUT, $bestPath, [System.Text.Encoding]::ASCII) } } else { Write-Output '      [!] Belum ditemukan file .inf driver cocok di DriverStore, Downloads, atau Desktop.'; Write-Output '          Gunakan opsi [2] tarik dari Server, [3] pilih .inf/.exe manual, atau [4] Windows Update.' }"
if exist "%AUTO_DONE_OUT%" (
    del /f /q "%AUTO_DONE_OUT%" >nul 2>&1
    pause
    goto INST_DRV_ASK
)
if not exist "%AUTO_INF_OUT%" (
    pause
    goto INST_DRV_ASK
)
set "DRV_SRC="
set /p "DRV_SRC=" <"%AUTO_INF_OUT%"
del /f /q "%AUTO_INF_OUT%" >nul 2>&1
if "%DRV_SRC%"=="" goto INST_DRV_ASK
call :INSTALL_INF_TARGET
pause
goto INST_DRV_ASK

:INST_DRV_SERVER
echo.
echo --- [2] Tarik Driver Otomatis dari PC Server Printer ^(Point ^& Print^) ---
set "PULL_IP=%SERVER_IP%"
set "PULL_SH=%SHARE_NAME%"
if "%PULL_IP%"=="" set "PULL_IP=%DETECTED_PRT_IP%"
if "%PULL_SH%"=="" set "PULL_SH=%DETECTED_PRT_SHARE%"
if "%PULL_IP%"=="" goto ASK_PULL_IP
set "INP_PULL_IP="
set /p "INP_PULL_IP=IP Server Printer [Enter = %PULL_IP%]: "
if not "%INP_PULL_IP%"=="" set "PULL_IP=%INP_PULL_IP%"
goto CHK_PULL_SH

:ASK_PULL_IP
set /p "PULL_IP=Masukkan IP PC Server Printer: "
if "%PULL_IP%"=="" goto INST_DRV_ASK

:CHK_PULL_SH
if "%PULL_SH%"=="" goto ASK_PULL_SH
set "INP_PULL_SH="
set /p "INP_PULL_SH=Nama Share Printer [Enter = %PULL_SH%]: "
if not "%INP_PULL_SH%"=="" set "PULL_SH=%INP_PULL_SH%"
goto DO_PULL_SERVER

:ASK_PULL_SH
set /p "PULL_SH=Masukkan Nama Share Printer di %PULL_IP%: "
if "%PULL_SH%"=="" goto INST_DRV_ASK

:DO_PULL_SERVER
set "PULL_UNC=\\%PULL_IP%\%PULL_SH%"
echo.
echo Membuka kebijakan Point ^& Print ^& menarik driver dari "%PULL_UNC%"...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$pnp = 'HKLM:\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint'; if (-not (Test-Path $pnp)) { New-Item -Path $pnp -Force | Out-Null }; $cur = (Get-ItemProperty -Path $pnp -Name RestrictDriverInstallationToAdministrators -ErrorAction SilentlyContinue).RestrictDriverInstallationToAdministrators; if ($cur -ne 0) { Set-ItemProperty -Path $pnp -Name RestrictDriverInstallationToAdministrators -Value 0 -Type DWord; Set-ItemProperty -Path $pnp -Name NoWarningNoElevationOnInstall -Value 1 -Type DWord -ErrorAction SilentlyContinue; Set-ItemProperty -Path $pnp -Name UpdatePromptSettings -Value 2 -Type DWord -ErrorAction SilentlyContinue; Restart-Service -Name Spooler -Force -ErrorAction SilentlyContinue }; $before = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); $unc = $env:PULL_UNC; $okConn = $false; try { Add-Printer -ConnectionName $unc -ErrorAction Stop; $okConn = $true } catch { Write-Output ('      [Info] Add-Printer mencoba fallback printui: ' + $_.Exception.Message) }; if (-not $okConn) { Start-Process -FilePath 'rundll32.exe' -ArgumentList ('printui.dll,PrintUIEntry /in /n ' + [char]34 + $unc + [char]34) -Wait }; Start-Sleep -Milliseconds 700; $after = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); $added = @($after | Where-Object { $before -notcontains $_ }); if ($added.Count -gt 0) { Write-Output ('      [OK] Driver baru berhasil ditarik dari Server: ' + ($added -join ', ')) } elseif ($okConn) { Write-Output '      [OK] Koneksi share berhasil dipasang ^(driver sudah tersedia atau class driver^).' } else { Write-Output '      [!] Gagal menarik driver otomatis dari Server ^(sering karena error 0x00000012 / beda 32-bit vs 64-bit / driver V4^).'; Write-Output '          Solusi: Gunakan opsi [3] file .inf/.exe resmi atau [4] Windows Update Driver.' }"
pause
goto INST_DRV_ASK

:INST_DRV_PATH
echo.
echo --- [3] Install dari File .inf / Folder Driver / Installer .exe / .msi ---
set "DRV_SRC="
set /p "DRV_SRC=Masukkan path file (.inf/.exe/.msi) atau folder driver (bisa drag-drop): "
if "%DRV_SRC%"=="" goto INST_DRV_ASK
set "SRC_KIND_OUT=%TEMP%\win_src_kind.txt"
set "SRC_CLEAN_OUT=%TEMP%\win_clean_src.txt"
if exist "%SRC_KIND_OUT%" del /f /q "%SRC_KIND_OUT%" >nul 2>&1
if exist "%SRC_CLEAN_OUT%" del /f /q "%SRC_CLEAN_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$raw = ($env:DRV_SRC + '').Trim().Trim([char]34).Trim(); if (-not $raw -or -not (Test-Path -LiteralPath $raw)) { Write-Output ('      [!] Path tidak ditemukan: ' + $raw); if ($env:SRC_KIND_OUT) { [System.IO.File]::WriteAllText($env:SRC_KIND_OUT, 'NONE', [System.Text.Encoding]::ASCII) }; return }; if ($env:SRC_CLEAN_OUT) { [System.IO.File]::WriteAllText($env:SRC_CLEAN_OUT, $raw, (New-Object System.Text.UTF8Encoding($false))) }; $item = Get-Item -LiteralPath $raw; if (-not $item.PSIsContainer -and $item.Extension.ToLower() -eq '.exe') { Write-Output ('      Menjalankan installer EXE: ' + $item.FullName); Write-Output '      Selesaikan wizard instalasi printer ^(atau klik Cancel jika kabel USB tidak dicolok saat install driver saja^).'; $before = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); Start-Process -FilePath $item.FullName -Wait; $after = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); $added = @($after | Where-Object { $before -notcontains $_ }); if ($added.Count -gt 0) { Write-Output ('      [OK] Driver terdeteksi terpasang: ' + ($added -join ', ')) } else { Write-Output '      [Info] Installer selesai. Cek apakah driver sudah muncul di daftar lokal.' }; [System.IO.File]::WriteAllText($env:SRC_KIND_OUT, 'DONE', [System.Text.Encoding]::ASCII) } elseif (-not $item.PSIsContainer -and $item.Extension.ToLower() -eq '.msi') { Write-Output ('      Menjalankan installer MSI: ' + $item.FullName); $before = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); Start-Process -FilePath 'msiexec.exe' -ArgumentList ('/i ' + [char]34 + $item.FullName + [char]34) -Wait; $after = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); $added = @($after | Where-Object { $before -notcontains $_ }); if ($added.Count -gt 0) { Write-Output ('      [OK] Driver terdeteksi terpasang: ' + ($added -join ', ')) }; [System.IO.File]::WriteAllText($env:SRC_KIND_OUT, 'DONE', [System.Text.Encoding]::ASCII) } else { [System.IO.File]::WriteAllText($env:SRC_KIND_OUT, 'INF', [System.Text.Encoding]::ASCII) }"
set "SRC_KIND=NONE"
if exist "%SRC_KIND_OUT%" (
    set /p "SRC_KIND=" <"%SRC_KIND_OUT%"
    del /f /q "%SRC_KIND_OUT%" >nul 2>&1
)
if exist "%SRC_CLEAN_OUT%" (
    set /p "DRV_SRC=" <"%SRC_CLEAN_OUT%"
    del /f /q "%SRC_CLEAN_OUT%" >nul 2>&1
)
if /i "%SRC_KIND%"=="INF" goto CALL_PATH_INF
pause
goto INST_DRV_ASK

:CALL_PATH_INF
call :INSTALL_INF_TARGET
pause
goto INST_DRV_ASK

:INST_DRV_WINUPDATE
echo.
echo --- [4] Membuka Add Printer Driver Wizard ^(Windows Update^) ---
echo  Ikuti langkah di jendela Wizard:
echo   1. Klik Next
echo   2. Centang arsitektur x64 ^(64-bit^) -^> klik Next
echo   3. Klik tombol "Windows Update" lalu tunggu daftar driver termuat
echo   4. Pilih merek ^& seri printer ^(%DRV_TARGET_HINT%^) -^> Next -^> Finish
echo.
start /wait rundll32.exe printui.dll,PrintUIEntry /id
echo.
echo [OK] Wizard ditutup.
pause
goto INST_DRV_ASK

:INST_DRV_FALLBACK
echo.
echo --- [5] Class / Universal Driver Bawaan Windows ^& Microsoft Catalog ---
set "CLS_DRV_OUT=%TEMP%\win_cls_drv.txt"
if exist "%CLS_DRV_OUT%" del /f /q "%CLS_DRV_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$cands = @('Epson ESC/P Standard 10 V4 Class Driver', 'Microsoft IPP Class Driver', 'Generic / Text Only', 'Universal Print Class Driver'); $inst = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name); $avail = New-Object System.Collections.Generic.List[string]; for ($i = 0; $i -lt $cands.Count; $i++) { $nm = $cands[$i]; $st = $(if ($inst -contains $nm) { '[TERPASANG]' } else { '[SIAP PASANG]' }); Write-Output ('  [' + ($i + 1) + '] ' + $nm + ' ' + $st); $avail.Add($nm) }; [System.IO.File]::WriteAllLines($env:CLS_DRV_OUT, $avail, [System.Text.Encoding]::ASCII)"
echo   [C] Cari ^& download paket driver resmi di Microsoft Update Catalog
echo   [0] Batal
echo.
set "CLS_PICK="
set /p "CLS_PICK=Pilih nomor driver bawaan atau C [0-4/C]: "
if "%CLS_PICK%"=="" goto INST_DRV_ASK
if "%CLS_PICK%"=="0" goto INST_DRV_ASK
if /i "%CLS_PICK%"=="C" goto OPEN_MS_CATALOG
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = 0; if ([int]::TryParse($env:CLS_PICK, [ref]$n)) { $arr = @(Get-Content -LiteralPath $env:CLS_DRV_OUT -ErrorAction SilentlyContinue); if ($n -ge 1 -and $n -le $arr.Count) { $nm = $arr[$n - 1].Trim(); try { Add-PrinterDriver -Name $nm -ErrorAction Stop; Write-Output ('      [OK] Driver berhasil dipasang: ' + $nm) } catch { Write-Output ('      [!] Gagal pasang ' + $nm + ': ' + $_.Exception.Message) } } else { Write-Output '[!] Pilihan di luar daftar.' } } else { Write-Output '[!] Input tidak valid.' }"
if exist "%CLS_DRV_OUT%" del /f /q "%CLS_DRV_OUT%" >nul 2>&1
pause
goto INST_DRV_ASK

:OPEN_MS_CATALOG
if exist "%CLS_DRV_OUT%" del /f /q "%CLS_DRV_OUT%" >nul 2>&1
set "CAT_Q=%DRV_TARGET_HINT%"
if "%CAT_Q%"=="" set "CAT_Q=Printer Driver"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$q = [Uri]::EscapeDataString(($env:CAT_Q + '').Trim()); $u = ('https://www.catalog.update.microsoft.com/Search.aspx?q=' + $q); Write-Output ('      Membuka: ' + $u); Write-Output '      Download file .cab -> ekstrak ke folder -> install via opsi [3] (.inf).'; Start-Process $u"
pause
goto INST_DRV_ASK

:INSTALL_INF_TARGET
set "INF_MOD_OUT=%TEMP%\win_inf_models.txt"
if exist "%INF_MOD_OUT%" del /f /q "%INF_MOD_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$src = ($env:DRV_SRC + '').Trim().Trim([char]34); $dq = [char]34; $pct = [char]37; $hint = ($env:DRV_TARGET_HINT + ' ' + $env:SHARE_NAME).Trim(); $files = @(); if (Test-Path -LiteralPath $src -PathType Leaf) { if ($src.ToLower().EndsWith('.inf')) { $files = @(Get-Item -LiteralPath $src) } } elseif (Test-Path -LiteralPath $src -PathType Container) { $files = @(Get-ChildItem -LiteralPath $src -Filter '*.inf' -Recurse -File -ErrorAction SilentlyContinue) }; $prnInfs = @(); foreach ($f in $files) { if ($f.Length -gt 8388608) { continue }; try { $raw = [System.IO.File]::ReadAllText($f.FullName); if ($raw -match '(?im)^\s*Class\s*=\s*Printer\b') { $prnInfs += [PSCustomObject]@{ File = $f; Text = $raw } } } catch {} }; if ($prnInfs.Count -eq 0) { Write-Output '      [!] Tidak ada file .inf berkelas Printer (Class=Printer) di lokasi tersebut.'; return }; $seen = @{}; $allModels = New-Object System.Collections.Generic.List[object]; $rxQuoted = ('^' + $dq + '([^' + $dq + ']+)' + $dq + '\s*='); $rxTok = ('^' + $pct + '([^' + $pct + ']+)' + $pct + '\s*='); $rxSub = ($pct + '([^' + $pct + ']+)' + $pct); foreach ($pi in $prnInfs) { Write-Output ('      Mendaftarkan INF ke DriverStore: ' + $pi.File.Name); & pnputil.exe /add-driver $pi.File.FullName /install 2>&1 | ForEach-Object { if ($_ -match 'Published|Successfully|successfully|berhasil|added|installed|Total|Driver') { Write-Output ('        ' + $_) } }; $strMap = @{}; $curSec = ''; $lines = $pi.Text -split '\r?\n'; foreach ($ln in $lines) { if ($ln -match '^\s*\[([^\]]+)\]') { $curSec = $matches[1].Trim() } elseif ($curSec -match '^Strings(\.|$)' -and $ln -match '^\s*([^;=\s]+)\s*=\s*(.+)$') { $k = $matches[1].Trim().ToLower(); $v = ($matches[2] -replace ';.*$', '').Trim().Trim($dq); if ($v) { $strMap[$k] = $v } } }; $curSec = ''; foreach ($ln in $lines) { if ($ln -match '^\s*\[([^\]]+)\]') { $curSec = $matches[1].Trim(); continue }; if ($curSec -match '^(Version|Manufacturer|Strings|SourceDisks|DestinationDirs|ControlFlags|ClassInstall|Destination)') { continue }; $tr = $ln.Trim(); if ($tr -eq '' -or $tr.StartsWith(';')) { continue }; $cand = ''; if ($tr -match $rxQuoted) { $cand = $matches[1] } elseif ($tr -match $rxTok) { $cand = ($pct + $matches[1] + $pct) }; if (-not $cand) { continue }; $resolved = [regex]::Replace($cand, $rxSub, { param($m) $kk = $m.Groups[1].Value.ToLower(); if ($strMap.ContainsKey($kk)) { return $strMap[$kk] }; return $m.Value }); $resolved = $resolved.Trim().Trim($dq); if (-not $resolved -or $resolved.Contains($pct)) { continue }; if ($resolved -match '^(ClassName|Provider|Mfg|MfgName|DiskId|Std|Generic)$') { continue }; if ($resolved.Length -lt 3) { continue }; $kl = $resolved.ToLower(); if (-not $seen.ContainsKey($kl)) { $seen[$kl] = $true; $sc = 0; foreach ($mt in [regex]::Matches($hint.ToLower(), '[a-z]*\d+[a-z0-9]*')) { if ($mt.Value.Length -ge 3 -and $kl.Contains($mt.Value)) { $sc += 10 } }; $allModels.Add([PSCustomObject]@{ Model = $resolved; Inf = $pi.File.FullName; Score = $sc }) } } }; if ($allModels.Count -eq 0) { Write-Output '      [!] INF berhasil diproses pnputil, tetapi tidak ada nama model terdeteksi.'; Write-Output '          Cek daftar driver lokal lewat Menu [3] atau gunakan Menu [9] -> [4].'; return }; $sorted = @($allModels | Sort-Object @{ Expression = 'Score'; Descending = $true }, @{ Expression = 'Model'; Descending = $false }); $outLines = New-Object System.Collections.Generic.List[string]; for ($i = 0; $i -lt $sorted.Count; $i++) { if ($i -lt 40) { Write-Output ('  [' + ($i + 1) + '] ' + $sorted[$i].Model) }; $outLines.Add(($sorted[$i].Model + '|' + $sorted[$i].Inf)) }; if ($sorted.Count -gt 40) { Write-Output ('  ... dan ' + ($sorted.Count - 40) + ' model lain tersimpan (tetap bisa pilih nomornya).') }; if ($env:INF_MOD_OUT) { [System.IO.File]::WriteAllLines($env:INF_MOD_OUT, $outLines, (New-Object System.Text.UTF8Encoding($false))) }"
if not exist "%INF_MOD_OUT%" exit /b 0

set "INF_PICK=1"
set "INF_CNT=0"
for /f "usebackq delims=" %%C in ("%INF_MOD_OUT%") do set /a INF_CNT+=1
if "%INF_CNT%"=="0" goto END_INF_TARGET
if "%INF_CNT%"=="1" goto DO_ADD_INF_MODEL
echo.
set "INF_PICK="
set /p "INF_PICK=Pilih nomor model driver untuk di-install [1-%INF_CNT%, Enter = batal]: "
if "%INF_PICK%"=="" goto END_INF_TARGET

:DO_ADD_INF_MODEL
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = 0; $dq = [char]34; if (-not [int]::TryParse($env:INF_PICK, [ref]$n)) { Write-Output '[!] Nomor tidak valid.'; return }; $rows = @([System.IO.File]::ReadAllLines($env:INF_MOD_OUT, [System.Text.Encoding]::UTF8)); if ($n -lt 1 -or $n -gt $rows.Count) { Write-Output '[!] Nomor di luar jangkauan.'; return }; $parts = $rows[$n - 1].Split('|', 2); $model = $parts[0].Trim(); $inf = $parts[1].Trim(); Write-Output ('      Memasang driver: ' + $model); $ok = $false; try { Add-PrinterDriver -Name $model -InfPath $inf -ErrorAction Stop; $ok = $true } catch { try { Add-PrinterDriver -Name $model -ErrorAction Stop; $ok = $true } catch {} }; if (-not $ok) { Start-Process -FilePath 'rundll32.exe' -ArgumentList ('printui.dll,PrintUIEntry /ia /m ' + $dq + $model + $dq + ' /f ' + $dq + $inf + $dq) -Wait }; if (Get-PrinterDriver -Name $model -ErrorAction SilentlyContinue) { Write-Output ('      [OK] Driver berhasil terpasang dan siap dipakai: ' + $model) } else { Write-Output ('      [!] Driver ' + $model + ' belum muncul di Get-PrinterDriver. Pastikan arsitektur 64-bit dan cek ulang.') }"

:END_INF_TARGET
if exist "%INF_MOD_OUT%" del /f /q "%INF_MOD_OUT%" >nul 2>&1
exit /b 0

:: ============================================================================
:: [10] PEMECAHAN MASALAH SPESIFIK PER ERROR (1219 / 0x05 / OFFLINE / IP / DLL)
:: ============================================================================
:TROUBLESHOOT_BY_ERROR
cls
echo ========================================================================
echo  [10] PEMECAHAN MASALAH SPESIFIK PER ERROR ^(WIN 10 ^& WIN 11^)
echo ========================================================================
echo.
echo   [1] System error 1219       -^> Bersihkan konflik multi-sesi SMB
echo   [2] Error 0x00000005        -^> Buka izin Everyone:Print di PC Server
echo   [3] Status Printer Offline  -^> Reset WorkOffline, USB Suspend ^& SNMP
echo   [4] IP Server Berubah ^(DHCP^)-^> Update IP Local Port tanpa install ulang
echo   [5] Error 0x7e/0x0a/0x800f0247/Acak -^> Hapus driver korup ^& install ulang
echo   [6] Error 0x7a / 0x57       -^> Rapikan Nama Share ^>31 char / berspasi
echo   [7] Printer LAN/Wi-Fi 9100  -^> Pasang TCP/IP Port tanpa SNMP + Driver
echo   [8] AP Isolation Wi-Fi / VLAN / Domain GPO -^> Diagnosis blokir jaringan
echo.
echo   [0] Kembali ke Menu Utama
echo ========================================================================
set "TS_CH="
set /p "TS_CH=Pilih masalah [0-8]: "

if "%TS_CH%"=="1" goto FIX_ERR_1219
if "%TS_CH%"=="2" goto FIX_ERR_0005
if "%TS_CH%"=="3" goto FIX_ERR_OFFLINE
if "%TS_CH%"=="4" goto FIX_ERR_IP_CHANGED
if "%TS_CH%"=="5" goto FIX_ERR_DRV_CORRUPT
if "%TS_CH%"=="6" goto FIX_ERR_SHARENAME
if "%TS_CH%"=="7" goto FIX_LAN_9100
if "%TS_CH%"=="8" goto FIX_NET_ISOLATION
if "%TS_CH%"=="0" goto MENU
echo.
echo [!] Pilihan tidak valid.
timeout /t 2 >nul
goto TROUBLESHOOT_BY_ERROR

:FIX_ERR_1219
cls
echo ========================================================================
echo  [10.1] PERBAIKI SYSTEM ERROR 1219 ^(KONFLIK MULTI-SESI SMB^)
echo ========================================================================
echo.
echo --- Sesi SMB aktif saat ini ---
net use
powershell -NoProfile -ExecutionPolicy Bypass -Command "Get-SmbConnection -ErrorAction SilentlyContinue | Select-Object ServerName, ShareName, UserName | Format-Table -AutoSize"
echo.
echo Membersihkan semua sesi net use ^& tiket Kerberos lokal...
net use * /delete /y >nul 2>&1
klist purge >nul 2>&1
echo       [OK] Sesi SMB lama dibersihkan.
echo.
set "CLR_IP="
set /p "CLR_IP=Hapus juga password cmdkey utk IP Server? [Enter = lewati / isi IP]: "
if "%CLR_IP%"=="" goto ASK_TEST_1219
cmdkey /delete:"%CLR_IP%" >nul 2>&1
echo       [OK] Kredensial tersimpan untuk %CLR_IP% dihapus.

:ASK_TEST_1219
echo.
set "T1219_IP="
set /p "T1219_IP=Tes login ulang langsung ke IP Server? [Enter = selesai]: "
if "%T1219_IP%"=="" goto TROUBLESHOOT_BY_ERROR
set "T1219_USR="
set "T1219_PWD="
set /p "T1219_USR=Username Server ^(akun Windows asli, bukan PIN^): "
if "%T1219_USR%"=="" goto TROUBLESHOOT_BY_ERROR
set /p "T1219_PWD=Password Server (%T1219_USR%)                : "
cmdkey /add:"%T1219_IP%" /user:"%T1219_USR%" /pass:"%T1219_PWD%" >nul 2>&1
net use "\\%T1219_IP%\IPC$" /user:"%T1219_USR%" "%T1219_PWD%" /persistent:yes
pause
goto TROUBLESHOOT_BY_ERROR

:FIX_ERR_0005
cls
echo ========================================================================
echo  [10.2] PERBAIKI 0x00000005 ^(ACCESS DENIED / EVERYONE: PRINT^)
echo ========================================================================
echo  Jalankan opsi ini di PC SERVER PRINTER ^(yang tercolok USB printer^).
echo.
echo [1/2] Memeriksa ^& membuka izin Print untuk grup Everyone ^(SDDL WD^)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$sp = @(Get-Printer -Full -ErrorAction SilentlyContinue | Where-Object { $_.Shared -eq $true }); if ($sp.Count -eq 0) { Write-Output '      [Info] Tidak ada printer Shared di PC ini.' } else { foreach ($pr in $sp) { $sd = $pr.PermissionSDDL; if (-not $sd) { Write-Output ('      [!] SDDL tidak terbaca untuk: ' + $pr.Name); continue }; $need = ($sd -match '\(D;[^)]*;;;WD\)' -or $sd -notmatch '\(A;[^)]*;[^)]*SW[^)]*;;;WD\)'); if (-not $need) { Write-Output ('      [OK] Izin Everyone:Print sudah aktif pada: ' + $pr.Name) } else { $clean = ($sd -replace '\(D;[^)]*;;;WD\)', ''); if ($clean -notmatch '\(A;[^)]*;[^)]*SW[^)]*;;;WD\)') { $addAce = '(A;;SWRC;;;WD)'; if ($clean -notmatch '\(A;[^)]*CIIO[^)]*;;;WD\)') { $addAce = '(A;;SWRC;;;WD)(A;CIIO;GX;;;WD)' }; if ($clean -match 'S:\(') { $clean = $clean -replace 'S:\(', ($addAce + 'S:(') } else { $clean = $clean + $addAce } }; try { Set-Printer -Name $pr.Name -PermissionSDDL $clean -ErrorAction Stop; Write-Output ('      [FIXED] Izin Everyone:Print diaktifkan pada: ' + $pr.Name) } catch { Write-Output ('      [!] Gagal set SDDL ' + $pr.Name + ': ' + $_.Exception.Message) } } } }"
echo.
echo [2/2] Catatan akun login Windows ^(Client ^<-^> Server^):
echo       - Jangan login memakai PIN Windows Hello; gunakan password akun Windows.
echo       - Bila memakai akun Microsoft ^(email^), buat 1 akun lokal khusus sharing.
echo.
set "ANS_SHOPT="
set /p "ANS_SHOPT=Buka Advanced Sharing Settings Windows sekarang? (Y/N): "
if /i "%ANS_SHOPT%"=="Y" start control.exe /name Microsoft.NetworkAndSharingCenter /page Advanced
echo.
set "ANS_MKUSR="
set /p "ANS_MKUSR=Mau buat akun Windows lokal khusus printer sharing di PC ini? (Y/N): "
if /i not "%ANS_MKUSR%"=="Y" goto END_ERR_0005
set "NEW_SH_USR="
set "NEW_SH_PWD="
set /p "NEW_SH_USR=Masukkan Username baru [misal printeruser]: "
if "%NEW_SH_USR%"=="" goto END_ERR_0005
set /p "NEW_SH_PWD=Masukkan Password untuk %NEW_SH_USR%     : "
if "%NEW_SH_PWD%"=="" goto END_ERR_0005
net user "%NEW_SH_USR%" "%NEW_SH_PWD%" /add
wmic useraccount where "Name='%NEW_SH_USR%'" set PasswordExpires=false >nul 2>&1

:END_ERR_0005
pause
goto TROUBLESHOOT_BY_ERROR

:FIX_ERR_OFFLINE
cls
echo ========================================================================
echo  [10.3] PERBAIKI PRINTER STATUS OFFLINE ^(USB SUSPEND / SNMP / SPOOLER^)
echo ========================================================================
echo.
echo [1/4] Mengubah seluruh printer berstatus WorkOffline menjadi Online...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$prs = @(Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.WorkOffline -eq $true }); if ($prs.Count -eq 0) { Write-Output '      [OK] Tidak ada printer yang terkunci mode Use Printer Offline.' } else { foreach ($p in $prs) { try { Set-CimInstance -InputObject $p -Property @{ WorkOffline = $false } -ErrorAction Stop; Write-Output ('      [FIXED] Kembali Online: ' + $p.Name) } catch { Write-Output ('      [!] Gagal online ' + $p.Name + ': ' + $_.Exception.Message) } } }"
echo.
echo [2/4] Mematikan USB Selective Suspend ^(AC ^& DC^) agar port USB tidak tidur...
powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 >nul 2>&1
powercfg /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 >nul 2>&1
powercfg /setactive SCHEME_CURRENT >nul 2>&1
echo       [OK] USB Selective Suspend dinonaktifkan pada skema daya aktif.
echo.
echo [3/4] Mematikan SNMP Status Enabled pada semua Standard TCP/IP Port...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$tp = @(Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | Where-Object { $_.SNMPEnabled -eq $true }); if ($tp.Count -eq 0) { Write-Output '      [OK] Tidak ada TCP/IP Port dengan SNMP aktif.' } else { foreach ($x in $tp) { try { Set-CimInstance -InputObject $x -Property @{ SNMPEnabled = $false } -ErrorAction Stop; Write-Output ('      [FIXED] SNMP dimatikan di port: ' + $x.Name) } catch {} } }; $regRoot = 'HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors\Standard TCP/IP Port\Ports'; if (Test-Path $regRoot) { Get-ChildItem -Path $regRoot -ErrorAction SilentlyContinue | ForEach-Object { $val = (Get-ItemProperty -Path $_.PSPath -Name 'SNMP Enabled' -ErrorAction SilentlyContinue).'SNMP Enabled'; if ($val -eq 1) { Set-ItemProperty -Path $_.PSPath -Name 'SNMP Enabled' -Value 0 -Type DWord -ErrorAction SilentlyContinue } } }"
echo.
echo [4/4] Memeriksa port USB printer ^& me-restart Print Spooler...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$u = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -match '^USB' }); if ($u.Count -gt 0) { $u | Select-Object Name, PortName, PrinterStatus | Format-Table -AutoSize; Write-Output '      [Tip] Jika kabel USB pindah colokan, pastikan port di Printer Properties cocok.' }"
call :RESET_SPOOLER_SILENT
echo       [OK] Spooler di-restart. Pastikan kabel ^& daya printer menyala.
pause
goto TROUBLESHOOT_BY_ERROR

:FIX_ERR_IP_CHANGED
cls
echo ========================================================================
echo  [10.4] UPDATE IP SERVER LOCAL PORT ^(BILA IP SERVER BERUBAH KRN DHCP^)
echo ========================================================================
echo.
set "LOC_PRT_OUT=%TEMP%\win_local_prts.txt"
if exist "%LOC_PRT_OUT%" del /f /q "%LOC_PRT_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$prs = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -match '^\\\\([^\\]+)\\(.+)$' }); if ($prs.Count -eq 0) { Write-Output '      [!] Tidak ada printer dengan Local Port \\IP\Share di PC ini.'; return }; $rows = New-Object System.Collections.Generic.List[string]; for ($i = 0; $i -lt $prs.Count; $i++) { $p = $prs[$i]; if ($p.PortName -match '^\\\\([^\\]+)\\(.+)$') { $h = $matches[1]; $sh = $matches[2]; $ok = $false; $c = $null; try { $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($h, 445, $null, $null); if ($ar.AsyncWaitHandle.WaitOne(350, $false)) { $c.EndConnect($ar); $ok = $c.Connected } } catch {} finally { if ($c) { try { $c.Close() } catch {} } }; $st = $(if ($ok) { 'AKTIF' } else { 'MATI / IP BERUBAH' }); Write-Output ('  [' + ($i + 1) + '] ' + $p.Name + ' -> ' + $p.PortName + ' [' + $st + ']'); $rows.Add(($p.Name + '|' + $p.PortName + '|' + $h + '|' + $sh)) } }; [System.IO.File]::WriteAllLines($env:LOC_PRT_OUT, $rows, (New-Object System.Text.UTF8Encoding($false)))"
if not exist "%LOC_PRT_OUT%" (
    pause
    goto TROUBLESHOOT_BY_ERROR
)
echo.
set "MIG_NUM="
set /p "MIG_NUM=Pilih nomor printer yang IP-nya berubah [Enter = batal]: "
if "%MIG_NUM%"=="" goto END_IP_CHANGED

:ASK_MIG_NEWIP
set "MIG_NEWIP="
if not "%DETECTED_PRT_IP%"=="" goto ASK_MIG_WITH_DET
set /p "MIG_NEWIP=IP Server Baru [Enter = Scan Otomatis, Q = Batal]: "
if /i "%MIG_NEWIP%"=="Q" goto END_IP_CHANGED
if not "%MIG_NEWIP%"=="" goto DO_MIG_PORT
echo.
call :SCAN_SHARED_PRINTERS
echo.
goto ASK_MIG_NEWIP

:ASK_MIG_WITH_DET
set /p "MIG_NEWIP=IP Server Baru [Enter = %DETECTED_PRT_IP%, S = Scan Ulang, Q = Batal]: "
if /i "%MIG_NEWIP%"=="Q" goto END_IP_CHANGED
if /i "%MIG_NEWIP%"=="S" (
    set "DETECTED_PRT_IP="
    echo.
    call :SCAN_SHARED_PRINTERS
    echo.
    goto ASK_MIG_NEWIP
)
if "%MIG_NEWIP%"=="" set "MIG_NEWIP=%DETECTED_PRT_IP%"

:DO_MIG_PORT
if "%MIG_NEWIP%"=="" goto END_IP_CHANGED
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = 0; $newIp = $env:MIG_NEWIP.Trim(); if (-not [int]::TryParse($env:MIG_NUM, [ref]$n)) { Write-Output '[!] Nomor tidak valid.'; return }; $rows = @([System.IO.File]::ReadAllLines($env:LOC_PRT_OUT, [System.Text.Encoding]::UTF8)); if ($n -lt 1 -or $n -gt $rows.Count) { Write-Output '[!] Nomor di luar jangkauan.'; return }; $flds = $rows[$n - 1].Split('|', 4); $pName = $flds[0]; $oldPort = $flds[1]; $sh = $flds[3]; $newPort = ('\\' + $newIp + '\' + $sh); Write-Output ('      Memindahkan [' + $pName + ']: ' + $oldPort + ' -> ' + $newPort); try { if (-not (Get-PrinterPort -Name $newPort -ErrorAction SilentlyContinue)) { Add-PrinterPort -Name $newPort -ErrorAction Stop }; Set-Printer -Name $pName -PortName $newPort -ErrorAction Stop; Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $pName -and $_.WorkOffline -eq $true } | Set-CimInstance -Property @{ WorkOffline = $false } -ErrorAction SilentlyContinue; Write-Output '      [OK] Port berhasil diperbarui tanpa install ulang driver!'; if ($oldPort -ne $newPort) { $still = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.PortName -eq $oldPort }); if ($still.Count -eq 0) { Remove-PrinterPort -Name $oldPort -ErrorAction SilentlyContinue } }; Write-Output '      [Tip] Agar IP tidak berubah lagi besok, atur IP Static / DHCP Reservation di PC Server/router.' } catch { Write-Output ('      [!] Gagal memindahkan port: ' + $_.Exception.Message) }"
pause

:END_IP_CHANGED
if exist "%LOC_PRT_OUT%" del /f /q "%LOC_PRT_OUT%" >nul 2>&1
goto TROUBLESHOOT_BY_ERROR

:FIX_ERR_DRV_CORRUPT
cls
echo ========================================================================
echo  [10.5] PERBAIKI 0x0000007e / 0x0a / 0x800f0247 / HASIL CETAK ACAK
echo ========================================================================
powershell -NoProfile -ExecutionPolicy Bypass -Command "Write-Output ('  Arsitektur Windows PC ini: ' + $env:PROCESSOR_ARCHITECTURE + ' (' + (Get-CimInstance Win32_OperatingSystem).OSArchitecture + ')'); if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { Write-Output '  [!] ARM64: Hindari driver x64 biasa (0x0000007e). Pakai driver ARM64 / Microsoft IPP Class Driver.' }"
echo   - Error 0x800f0247 : File .inf lama/32-bit/unsigned ditolak Win 11 64-bit
echo                        -^> Gunakan driver resmi 64-bit atau Menu [9] opsi [4].
echo   - Installer .exe     : Bila berhenti minta colok kabel USB, klik Cancel/Skip.
echo.
set "BAD_DRV_OUT=%TEMP%\win_bad_drvs.txt"
if exist "%BAD_DRV_OUT%" del /f /q "%BAD_DRV_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$skip = '^(Microsoft Print To PDF|Microsoft XPS Document Writer.*|Microsoft Shared Fax Driver|Send to Microsoft OneNote.*|Microsoft Virtual Print.*|Microsoft 3D.*|Microsoft IPP Class Driver|Universal Print Class Driver|Microsoft enhanced Point and Print.*|Generic / Text Only)$'; $d = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch $skip } | Sort-Object Name); if ($d.Count -eq 0) { Write-Output '  [Info] Tidak ada driver vendor pihak ke-3 yang terpasang saat ini.' } else { $rows = New-Object System.Collections.Generic.List[string]; for ($i = 0; $i -lt $d.Count; $i++) { Write-Output ('  [' + ($i + 1) + '] ' + $d[$i].Name + ' (' + $d[$i].PrinterEnvironment + ')'); $rows.Add($d[$i].Name) }; [System.IO.File]::WriteAllLines($env:BAD_DRV_OUT, $rows, (New-Object System.Text.UTF8Encoding($false))) }"
echo.
echo   [P] Buka Print Server Properties ^(tab Drivers^) untuk hapus paket driver penuh
echo   [I] Langsung install / pasang ulang driver baru ^(Menu [9]^)
echo   [Enter] Kembali
echo.
set "DRV_ACT="
set /p "DRV_ACT=Pilih nomor driver untuk dihapus, atau P / I: "
if "%DRV_ACT%"=="" goto END_DRV_CORRUPT
if /i "%DRV_ACT%"=="P" (
    rundll32.exe printui.dll,PrintUIEntry /s /t2
    goto END_DRV_CORRUPT
)
if /i "%DRV_ACT%"=="I" (
    if exist "%BAD_DRV_OUT%" del /f /q "%BAD_DRV_OUT%" >nul 2>&1
    call :INSTALL_DRIVER_FLOW
    goto TROUBLESHOOT_BY_ERROR
)
if not exist "%BAD_DRV_OUT%" goto END_DRV_CORRUPT

set "SEL_BAD_DRV="
set "SEL_BAD_FILE=%TEMP%\win_sel_bad_drv.txt"
if exist "%SEL_BAD_FILE%" del /f /q "%SEL_BAD_FILE%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = 0; if ([int]::TryParse($env:DRV_ACT, [ref]$n)) { $rows = @([System.IO.File]::ReadAllLines($env:BAD_DRV_OUT, [System.Text.Encoding]::UTF8)); if ($n -ge 1 -and $n -le $rows.Count) { [System.IO.File]::WriteAllText($env:SEL_BAD_FILE, $rows[$n - 1], (New-Object System.Text.UTF8Encoding($false))) } }"
if exist "%SEL_BAD_FILE%" (
    set /p "SEL_BAD_DRV=" <"%SEL_BAD_FILE%"
    del /f /q "%SEL_BAD_FILE%" >nul 2>&1
)
if "%SEL_BAD_DRV%"=="" (
    echo [!] Pilihan driver tidak valid.
    pause
    goto END_DRV_CORRUPT
)

echo.
echo Driver dipilih: "%SEL_BAD_DRV%"
set "REM_PRTS="
set /p "REM_PRTS=Hapus printer yang masih memakai driver ini lalu bersihkan driver? (Y/N): "
if /i not "%REM_PRTS%"=="Y" goto END_DRV_CORRUPT
call :RESET_SPOOLER_SILENT
powershell -NoProfile -ExecutionPolicy Bypass -Command "$dn = $env:SEL_BAD_DRV; @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.DriverName -eq $dn }) | ForEach-Object { Write-Output ('      Melepas printer: ' + $_.Name); Remove-Printer -Name $_.Name -ErrorAction SilentlyContinue }; try { Remove-PrinterDriver -Name $dn -ErrorAction Stop; Write-Output ('      [OK] Driver dihapus: ' + $dn) } catch { Write-Output ('      [!] Sebagian file terkunci Spooler: restart PC atau hapus via tombol [P] Print Server Properties.') }"
echo.
set "REINST_NOW="
set /p "REINST_NOW=Install ulang driver pengganti sekarang? (Y/N): "
if /i "%REINST_NOW%"=="Y" (
    if exist "%BAD_DRV_OUT%" del /f /q "%BAD_DRV_OUT%" >nul 2>&1
    set "DRV_TARGET_HINT=%SEL_BAD_DRV%"
    call :INSTALL_DRIVER_FLOW
    goto TROUBLESHOOT_BY_ERROR
)

:END_DRV_CORRUPT
if exist "%BAD_DRV_OUT%" del /f /q "%BAD_DRV_OUT%" >nul 2>&1
goto TROUBLESHOOT_BY_ERROR

:FIX_ERR_SHARENAME
cls
echo ========================================================================
echo  [10.6] RAPIKAN NAMA SHARE PRINTER ^(FIX 0x0000007a / 0x00000057^)
echo ========================================================================
echo  Jalankan di PC SERVER PRINTER. Nama share ideal: ^<=24 huruf tanpa spasi/simbol.
echo.
set "SH_LIST_OUT=%TEMP%\win_share_prts.txt"
if exist "%SH_LIST_OUT%" del /f /q "%SH_LIST_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$sp = @(Get-Printer -ErrorAction SilentlyContinue | Where-Object { $_.Shared -eq $true }); if ($sp.Count -eq 0) { Write-Output '  [!] Belum ada printer Shared di PC ini.'; return }; $rows = New-Object System.Collections.Generic.List[string]; for ($i = 0; $i -lt $sp.Count; $i++) { $p = $sp[$i]; $bad = $(if ($p.ShareName.Length -gt 31 -or $p.ShareName -match '[^A-Za-z0-9_-]') { '[PERLU RAPIKAN]' } else { '[OK]' }); Write-Output ('  [' + ($i + 1) + '] ' + $p.Name + ' -> ShareName: ' + $p.ShareName + ' ' + $bad); $rows.Add(($p.Name + '|' + $p.ShareName)) }; [System.IO.File]::WriteAllLines($env:SH_LIST_OUT, $rows, (New-Object System.Text.UTF8Encoding($false)))"
if not exist "%SH_LIST_OUT%" (
    pause
    goto TROUBLESHOOT_BY_ERROR
)
echo.
set "SH_NUM="
set /p "SH_NUM=Pilih nomor printer [Enter = batal]: "
if "%SH_NUM%"=="" goto END_SH_NAME
set "SH_SUG_OUT=%TEMP%\win_sh_sug.txt"
if exist "%SH_SUG_OUT%" del /f /q "%SH_SUG_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = 0; if ([int]::TryParse($env:SH_NUM, [ref]$n)) { $rows = @([System.IO.File]::ReadAllLines($env:SH_LIST_OUT, [System.Text.Encoding]::UTF8)); if ($n -ge 1 -and $n -le $rows.Count) { $oldSh = $rows[$n - 1].Split('|', 2)[1]; $sug = ($oldSh -replace '[^A-Za-z0-9_-]', ''); if (-not $sug) { $sug = 'PrinterShare' }; if ($sug.Length -gt 24) { $sug = $sug.Substring(0, 24) }; [System.IO.File]::WriteAllText($env:SH_SUG_OUT, $sug, [System.Text.Encoding]::ASCII) } }"
set "SUG_SH="
if exist "%SH_SUG_OUT%" (
    set /p "SUG_SH=" <"%SH_SUG_OUT%"
    del /f /q "%SH_SUG_OUT%" >nul 2>&1
)
if "%SUG_SH%"=="" (
    echo [!] Nomor tidak valid.
    pause
    goto END_SH_NAME
)
set "NEW_SH="
set /p "NEW_SH=Nama Share baru tanpa spasi [Enter = %SUG_SH%]: "
if "%NEW_SH%"=="" set "NEW_SH=%SUG_SH%"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = [int]$env:SH_NUM; $newSh = ($env:NEW_SH + '').Trim(); $rows = @([System.IO.File]::ReadAllLines($env:SH_LIST_OUT, [System.Text.Encoding]::UTF8)); $pName = $rows[$n - 1].Split('|', 2)[0]; try { Set-Printer -Name $pName -ShareName $newSh -ErrorAction Stop; Write-Output ('      [OK] ShareName diubah menjadi: ' + $newSh) } catch { Write-Output ('      [!] Gagal ubah ShareName: ' + $_.Exception.Message) }"
pause

:END_SH_NAME
if exist "%SH_LIST_OUT%" del /f /q "%SH_LIST_OUT%" >nul 2>&1
goto TROUBLESHOOT_BY_ERROR

:FIX_LAN_9100
cls
echo ========================================================================
echo  [10.7] PASANG PRINTER LAN / Wi-Fi LANGSUNG ^(PORT 9100 TANPA SNMP^)
echo ========================================================================
echo.
:ASK_LAN9100_IP
set "LAN_IP="
if not "%DETECTED_PRT_IP%"=="" goto ASK_LAN9100_DET
set /p "LAN_IP=Masukkan IP Printer LAN/Wi-Fi [Enter = Scan Otomatis, Q = Batal]: "
if /i "%LAN_IP%"=="Q" goto TROUBLESHOOT_BY_ERROR
if not "%LAN_IP%"=="" goto HAVE_LAN9100_IP
echo.
call :SCAN_SHARED_PRINTERS
echo.
goto ASK_LAN9100_IP

:ASK_LAN9100_DET
set /p "LAN_IP=IP Printer LAN/Wi-Fi [Enter = %DETECTED_PRT_IP%, S = Scan Ulang, Q = Batal]: "
if /i "%LAN_IP%"=="Q" goto TROUBLESHOOT_BY_ERROR
if /i "%LAN_IP%"=="S" (
    set "DETECTED_PRT_IP="
    echo.
    call :SCAN_SHARED_PRINTERS
    echo.
    goto ASK_LAN9100_IP
)
if "%LAN_IP%"=="" set "LAN_IP=%DETECTED_PRT_IP%"

:HAVE_LAN9100_IP
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:LAN_IP.Trim(); $ok = $false; $c = $null; try { $c = New-Object System.Net.Sockets.TcpClient; $ar = $c.BeginConnect($ip, 9100, $null, $null); if ($ar.AsyncWaitHandle.WaitOne(1000, $false)) { $c.EndConnect($ar); $ok = $c.Connected } } catch {} finally { if ($c) { try { $c.Close() } catch {} } }; Write-Output ('      Tes Port 9100 -> ' + $(if ($ok) { 'TERBUKA (Printer siap dihubungkan!)' } else { 'TIDAK MERESPONS (Pastikan IP benar & printer nyala)' }))"
set "LAN_PRT_NAME="
set /p "LAN_PRT_NAME=Nama printer di Windows [Enter = Printer LAN %LAN_IP%]: "
if "%LAN_PRT_NAME%"=="" set "LAN_PRT_NAME=Printer LAN %LAN_IP%"

:PICK_LAN_DRV
echo.
echo --- Pilih Driver Lokal untuk "%LAN_PRT_NAME%" ---
powershell -NoProfile -ExecutionPolicy Bypass -Command "$d = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Sort-Object Name); for ($i = 0; $i -lt $d.Count; $i++) { Write-Output ('  [' + ($i + 1) + '] ' + $d[$i].Name) }"
echo.
set "LAN_DRV_PICK="
set /p "LAN_DRV_PICK=Pilih nomor driver [I = Install Driver Baru, Q = Batal]: "
if /i "%LAN_DRV_PICK%"=="Q" goto TROUBLESHOOT_BY_ERROR
if "%LAN_DRV_PICK%"=="" goto TROUBLESHOOT_BY_ERROR
if /i "%LAN_DRV_PICK%"=="I" (
    set "DRV_TARGET_HINT=%LAN_PRT_NAME%"
    call :INSTALL_DRIVER_FLOW
    goto PICK_LAN_DRV
)
set "LAN_DRV_OUT=%TEMP%\win_lan_drv.txt"
set "LAN_DRV_NAME="
if exist "%LAN_DRV_OUT%" del /f /q "%LAN_DRV_OUT%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$n = 0; if ([int]::TryParse($env:LAN_DRV_PICK, [ref]$n)) { $d = @(Get-PrinterDriver -ErrorAction SilentlyContinue | Sort-Object Name); if ($n -ge 1 -and $n -le $d.Count) { [System.IO.File]::WriteAllText($env:LAN_DRV_OUT, $d[$n - 1].Name, [System.Text.Encoding]::ASCII) } }"
if exist "%LAN_DRV_OUT%" (
    set /p "LAN_DRV_NAME=" <"%LAN_DRV_OUT%"
    del /f /q "%LAN_DRV_OUT%" >nul 2>&1
)
if "%LAN_DRV_NAME%"=="" (
    echo [!] Nomor driver tidak valid.
    pause
    goto PICK_LAN_DRV
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:LAN_IP.Trim(); $pName = $env:LAN_PRT_NAME.Trim(); $drv = $env:LAN_DRV_NAME.Trim(); $portName = ('IP_' + $ip); try { if (-not (Get-PrinterPort -Name $portName -ErrorAction SilentlyContinue)) { Add-PrinterPort -Name $portName -PrinterHostAddress $ip -PortNumber 9100 -ErrorAction Stop }; $tp = Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $portName }; if ($tp -and $tp.SNMPEnabled) { Set-CimInstance -InputObject $tp -Property @{ SNMPEnabled = $false } -ErrorAction SilentlyContinue }; if (Get-Printer -Name $pName -ErrorAction SilentlyContinue) { Remove-Printer -Name $pName -ErrorAction SilentlyContinue }; Add-Printer -Name $pName -DriverName $drv -PortName $portName -ErrorAction Stop; Write-Output ('      [OK] Printer [' + $pName + '] terpasang di port ' + $portName + ' (SNMP=Off).') } catch { Write-Output ('      [!] Gagal pasang printer 9100: ' + $_.Exception.Message) }"
control printers
pause
goto TROUBLESHOOT_BY_ERROR

:FIX_NET_ISOLATION
cls
echo ========================================================================
echo  [10.8] DIAGNOSIS AP ISOLATION Wi-Fi, FIREWALL VLAN, DOMAIN GPO ^& AV
echo ========================================================================
echo.
call :CEK_PEMBLOKIR_LOKAL
echo.
set "ISO_IP="
if not "%DETECTED_PRT_IP%"=="" set /p "ISO_IP=Masukkan IP PC Server [Enter = %DETECTED_PRT_IP%]: "
if "%ISO_IP%"=="" set "ISO_IP=%DETECTED_PRT_IP%"
if "%ISO_IP%"=="" set /p "ISO_IP=Masukkan IP PC Server: "
if "%ISO_IP%"=="" goto TROUBLESHOOT_BY_ERROR
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ip = $env:ISO_IP.Trim(); $cs = Get-CimInstance Win32_ComputerSystem; Write-Output ('      Status Domain (AD) : ' + $cs.PartOfDomain + $(if ($cs.PartOfDomain) { ' (' + $cs.Domain + ') -> GPO bisa menimpa setting setelah restart' } else { ' (Workgroup)' })); $ad = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|WireGuard|WARP|VPN|Loopback' } | Select-Object -First 1; if (-not $ad) { Write-Output '      [!] Tidak ada adapter Wi-Fi/LAN aktif.'; return }; $lip = Get-NetIPAddress -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^169\.254\.' } | Select-Object -First 1; $gw = (Get-NetRoute -InterfaceIndex $ad.ifIndex -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop; $gwOk = $false; if ($gw) { $gwOk = Test-Connection -ComputerName $gw -Count 1 -Quiet -ErrorAction SilentlyContinue }; $p445 = Test-NetConnection -ComputerName $ip -Port 445 -WarningAction SilentlyContinue; $p135 = Test-NetConnection -ComputerName $ip -Port 135 -WarningAction SilentlyContinue; Write-Output ('      Adapter Lokal      : ' + $ad.Name + ' (' + $lip.IPAddress + '/' + $lip.PrefixLength + ') | Gateway: ' + $gw + ' (Ping=' + $gwOk + ')'); Write-Output ('      Target Server      : ' + $ip + ' | Ping=' + $p445.PingSucceeded + ' | Port445=' + $p445.TcpTestSucceeded + ' | Port135=' + $p135.TcpTestSucceeded); if ($ip -match '^\d{1,3}(\.\d{1,3}){3}$' -and $lip) { $b1 = ([ipaddress]$lip.IPAddress).GetAddressBytes(); [Array]::Reverse($b1); $u1 = [uint64][BitConverter]::ToUInt32($b1,0); $b2 = ([ipaddress]$ip).GetAddressBytes(); [Array]::Reverse($b2); $u2 = [uint64][BitConverter]::ToUInt32($b2,0); $bs = [uint64][math]::Pow(2, 32 - [int]$lip.PrefixLength); $same = ([math]::Floor($u1 / $bs) -eq [math]::Floor($u2 / $bs)); Write-Output ('      Relasi Subnet      : ' + $(if ($same) { 'SAMA SUBNET' } else { 'BEDA SUBNET / VLAN' })); if ($same -and $gwOk -and -not $p445.TcpTestSucceeded -and -not $p445.PingSucceeded) { Write-Output '      [KESIMPULAN] Gateway tembus & satu subnet, tapi target tidak bisa di-ping/445.'; Write-Output '                   1) Cek router/AP Wi-Fi kantor: matikan AP/Client Isolation.'; Write-Output '                   2) Di PC Server, pastikan sudah jalankan Menu [2] & Firewall Private.' } elseif (-not $same -and $gwOk -and -not $p445.TcpTestSucceeded) { Write-Output '      [KESIMPULAN] Berbeda VLAN/subnet dan Port 445 gagal.'; Write-Output '                   Minta admin jaringan izinkan TCP 445 & 135 antar-VLAN di router/MikroTik.' } elseif ($p445.TcpTestSucceeded) { Write-Output '      [KESIMPULAN] Jalur jaringan & Port 445 TERBUKA. Lanjut pakai Menu [3].' } }"
pause
goto TROUBLESHOOT_BY_ERROR

:: ============================================================================
:: [11] CEK NAMA PRINTER SERVER & DAFTAR PC/LAPTOP YANG TERSAMBUNG KE SERVER
:: ============================================================================
:CEK_SERVER_PRINTER_CLIENTS
cls
echo ========================================================================
echo  [11] CEK NAMA PRINTER SERVER ^& DAFTAR PC/LAPTOP TERSAMBUNG DI SERVER
echo ========================================================================
echo  Jalankan menu ini di PC SERVER PRINTER ^(yang tercolok kabel printer^).
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$getHost = { param($ip) if (-not $ip) { return '-' }; try { $iar = [System.Net.Dns]::BeginGetHostEntry($ip, $null, $null); if ($iar.AsyncWaitHandle.WaitOne(350, $false)) { $he = [System.Net.Dns]::EndGetHostEntry($iar); if ($he -and $he.HostName) { return $he.HostName } } } catch {}; return '-' }; Write-Output '--- 1. Identitas PC Server ---'; $ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notmatch '^169\.254\.' } | Select-Object -ExpandProperty IPAddress -Unique); $primaryIp = $(if ($ips.Count -gt 0) { $ips[0] } else { $env:COMPUTERNAME }); Write-Output ('  Nama PC (ComputerName) : ' + $env:COMPUTERNAME); Write-Output ('  Akun Aktif             : ' + $env:USERDOMAIN + '\' + $env:USERNAME); Write-Output ('  Alamat IPv4 Server     : ' + $(if ($ips.Count -gt 0) { $ips -join ', ' } else { '(tidak terdeteksi)' })); Write-Output ''; Write-Output '--- 2. Daftar Nama Printer di Server ---'; $allPrt = @(Get-Printer -Full -ErrorAction SilentlyContinue); $sharedPrt = @($allPrt | Where-Object { $_.Shared -eq $true }); if ($sharedPrt.Count -eq 0) { Write-Output '  [!] Belum ada printer yang di-Share di PC ini.'; Write-Output '      - Jika ini PC Server: aktifkan Sharing di Printer Properties -> tab Sharing.'; Write-Output '      - Jika ini PC Client/Laptop: gunakan Menu [8] untuk scan printer Server di jaringan.' } else { $sharedPrt | Select-Object Name, ShareName, DriverName, PortName, PrinterStatus, JobCount, @{ Name = 'Alamat_Share'; Expression = { '\\' + $primaryIp + '\' + $_.ShareName } } | Format-Table -AutoSize }; $virtRe = '^(Microsoft Print To PDF|Microsoft XPS Document Writer.*|Microsoft Shared Fax Driver|Send to Microsoft OneNote.*|Microsoft Virtual Print.*|Microsoft 3D.*|Fax|OneNote.*)$'; $unsharedPrt = @($allPrt | Where-Object { -not $_.Shared -and $_.Name -notmatch $virtRe }); if ($unsharedPrt.Count -gt 0) { Write-Output '  [Info] Printer lokal lain yang BELUM di-share:'; $unsharedPrt | Select-Object Name, DriverName, PortName, PrinterStatus | Format-Table -AutoSize }; Write-Output '--- 3. Daftar PC / Laptop yang Sedang Tersambung ke Server ---'; $uniqClients = New-Object System.Collections.Generic.List[string]; $pipeOpens = @(); try { $pipeOpens = @(Get-SmbOpenFile -ErrorAction Stop | Where-Object { $_.Path -match 'spoolss|PIPE' }) } catch {}; $smbSess = @(); try { $smbSess = @(Get-SmbSession -ErrorAction Stop) } catch {}; if ($smbSess.Count -gt 0) { Write-Output '  [A] Sesi SMB Aktif (Share / Printer):'; $smbRows = @(); foreach ($ss in $smbSess) { $cIp = [string]$ss.ClientComputerName; if ($cIp) { $uniqClients.Add($cIp) }; $hNm = & $getHost $cIp; $hasPipe = $(if (@($pipeOpens | Where-Object { $_.SessionId -eq $ss.SessionId }).Count -gt 0) { 'Ya (spoolss)' } else { '-' }); $smbRows += [PSCustomObject]@{ Client_IP_Host = $cIp; Hostname = $hNm; User_Login = $ss.ClientUserName; Buka_File = $ss.NumOpens; Pipe_Printer = $hasPipe; Dialect = $ss.Dialect } }; $smbRows | Sort-Object Client_IP_Host, User_Login -Unique | Format-Table -AutoSize } else { Write-Output '  [A] Sesi SMB Aktif: (belum ada client yang membuka sesi SMB saat ini)' }; $tcpConns = @(Get-NetTCPConnection -LocalPort 445,135 -State Established -ErrorAction SilentlyContinue | Where-Object { $_.RemoteAddress -and $_.RemoteAddress -notin @('127.0.0.1','::1','0.0.0.0','::') }); if ($tcpConns.Count -gt 0) { Write-Output '  [B] Koneksi TCP Aktif ke Port 445 (SMB) / 135 (RPC):'; $tcpRows = @(); foreach ($tc in $tcpConns) { $rIp = [string]$tc.RemoteAddress; if ($rIp) { $uniqClients.Add($rIp) }; $tcpRows += [PSCustomObject]@{ Remote_IP = $rIp; Hostname = (& $getHost $rIp); Port_Server = $tc.LocalPort } }; $tcpRows | Sort-Object Remote_IP, Port_Server -Unique | Format-Table -AutoSize } else { Write-Output '  [B] Koneksi TCP Port 445/135: (tidak ada koneksi aktif saat ini)' }; $uniqSorted = @($uniqClients | Where-Object { $_ -and $_.Trim() -ne '' } | Select-Object -Unique); if ($uniqSorted.Count -gt 0) { Write-Output ('  Total Client Unik Tersambung Saat Ini: ' + $uniqSorted.Count + ' (' + ($uniqSorted -join ', ') + ')') } else { Write-Output '  Total Client Unik Tersambung Saat Ini: 0 (client belum konek atau sesi idle sudah terputus).' }; Write-Output ''; Write-Output '--- 4. Antrean Cetak Aktif & Riwayat Client Terakhir ---'; $activeJobs = @(); foreach ($sp in $sharedPrt) { try { $jobs = @(Get-PrintJob -PrinterName $sp.Name -ErrorAction SilentlyContinue); foreach ($jb in $jobs) { $activeJobs += [PSCustomObject]@{ Printer = $jb.PrinterName; User = $jb.UserName; Dokumen = $jb.DocumentName; Status = $jb.JobStatus } } } catch {} }; if ($activeJobs.Count -gt 0) { Write-Output '  Antrean cetak aktif saat ini:'; $activeJobs | Format-Table -AutoSize } else { Write-Output '  Antrean cetak aktif: (kosong)' }; try { $evts = @(Get-WinEvent -LogName 'Microsoft-Windows-PrintService/Operational' -FilterXPath '*[System[EventID=307]]' -MaxEvents 10 -ErrorAction Stop); if ($evts.Count -gt 0) { Write-Output '  10 Riwayat Cetak Terakhir (Event ID 307):'; $hist = @(); foreach ($ev in $evts) { if ($ev.Properties.Count -ge 5) { $hist += [PSCustomObject]@{ Waktu = $ev.TimeCreated.ToString('dd/MM HH:mm:ss'); Client = [string]$ev.Properties[3].Value; User = [string]$ev.Properties[2].Value; Printer = [string]$ev.Properties[4].Value; Dokumen = [string]$ev.Properties[1].Value } } }; if ($hist.Count -gt 0) { $hist | Format-Table -AutoSize } } else { Write-Output '  Riwayat cetak Event 307: (belum ada log cetak tercatat)' } } catch { Write-Output '  Riwayat cetak Event 307: (log PrintService/Operational belum aktif di Windows ini)' }"
echo.
set "REF_SRV="
set /p "REF_SRV=Tekan [R] untuk Refresh ulang, atau [Enter] untuk kembali ke Menu Utama: "
if /i "%REF_SRV%"=="R" goto CEK_SERVER_PRINTER_CLIENTS
goto MENU

:KELUAR
endlocal
exit /b 0
