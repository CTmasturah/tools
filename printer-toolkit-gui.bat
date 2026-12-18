@echo off
setlocal EnableExtensions
set "QP_SELF=%~f0"
set "QP_DROP=%~1"

:: Jika dipanggil dengan --cli, langsung masuk ke Mode CLI 11 Menu
if /i "%~1"=="--cli" goto CLI_ENTRY

:: Auto-elevate ke Administrator agar bisa pasang port/printer & jalankan perbaikan tanpa klik kanan
net session >nul 2>&1
if %errorlevel% NEQ 0 (
    powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$s=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($env:QP_SELF)); $d=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes([string]$env:QP_DROP)); $cmd = '$env:QP_SELF=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('''+$s+''')); $env:QP_DROP=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('''+$d+''')); $r=[IO.File]::ReadAllText($env:QP_SELF,[Text.Encoding]::UTF8); $m=''###___PS_''+''START___###''; $i=$r.IndexOf($m); if($i -ge 0){ & ([ScriptBlock]::Create($r.Substring($i+$m.Length))) }'; $enc=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)); try { Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-STA','-WindowStyle','Hidden','-EncodedCommand',$enc) -Verb RunAs } catch {}"
    exit /b 0
)

:: Jalankan GUI WPF All-in-One (jendela CMD langsung tertutup)
start "" /b powershell -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -Command "$r=[IO.File]::ReadAllText($env:QP_SELF,[Text.Encoding]::UTF8); $m='###___PS_'+'START___###'; $i=$r.IndexOf($m); if($i -ge 0){ & ([ScriptBlock]::Create($r.Substring($i+$m.Length))) }"
exit /b 0

:CLI_ENTRY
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
    echo  Klik kanan file "printer-toolkit-gui.bat" lalu pilih:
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
net stop spooler /y >nul 2>&1
del /f /q "%SystemRoot%\System32\spool\PRINTERS\*.*" >nul 2>&1
net start spooler >nul 2>&1
sc query lpdsvc >nul 2>&1
if %errorlevel% EQU 0 net start lpdsvc >nul 2>&1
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

exit /b 0

###___PS_START___###
$ErrorActionPreference = 'SilentlyContinue'

# ============================================================================
# PRINTER TOOLKIT LAN v2.5 - ALL-IN-ONE WPF GUI + CYBER SPLASH + EMBEDDED CLI
# ============================================================================
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

if (-not ('ToolkitPrinterRow' -as [type])) {
    Add-Type -TypeDefinition @"
public class ToolkitPrinterRow {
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
public class ToolkitErrorRow {
    public string Code     { get; set; }
    public string Cause    { get; set; }
    public string Solution { get; set; }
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
            if ($tv -match '^([a-z]+\d{2,})[a-z]+$') { $toks += [PSCustomObject]@{ T = $matches[1]; W = 6 } }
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
                if ($low -match ('(^|[^a-z0-9])' + [regex]::Escape($tk.T) + '([^a-z0-9]|$)') -or $dNorm.Contains($tk.T)) { $sc += $tk.W }
            }
            if ($sc -gt 0) {
                foreach ($br in $brands) { if ($low.Contains($br)) { $sc += 5 } }
            }
        }
        if ($sc -gt $bestScore) { $bestScore = $sc; $best = $nm }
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
        return [PSCustomObject]@{ Ok = $false; PrinterName = $Item.InstalledName; Message = "Printer '$($Item.InstalledName)' sedang Offline (PC/printer target belum menyala atau Port 515 mati)." }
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
            return [PSCustomObject]@{ Ok = $false; PrinterName = ''; Message = "Gagal sambung SMB '$unc': $($_.Exception.Message). Jalankan tombol 'Aktifkan LPD Port 515' atau 'Perbaiki PC Server' di tab 2 pada PC tujuan." }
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
# SCRIPTBLOCK SCANNER BACKGROUND (TAB 1 & SPLASH)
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
# SCRIPTBLOCK PERBAIKAN & DIAGNOSTIK BACKGROUND (TAB 2 & TAB 3)
# ----------------------------------------------------------------------------
$REPAIR_WORKER = {
    param([string]$ActionName, [string]$Param1)
    $ErrorActionPreference = 'SilentlyContinue'
    $sb = New-Object System.Text.StringBuilder
    function Log([string]$msg) { [void]$sb.AppendLine($msg) }

    function Restart-SpoolerSafe {
        $lpdExisted = ($null -ne (Get-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue))
        Stop-Service -Name 'Spooler' -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 400
        Remove-Item -Path "$env:SystemRoot\System32\spool\PRINTERS\*" -Force -ErrorAction SilentlyContinue
        Start-Service -Name 'Spooler' -ErrorAction SilentlyContinue
        if ($lpdExisted) {
            Start-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue
            $lpdSt = (Get-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue).Status
            Log "      [OK] Spooler di-restart & LPD Service (Port 515) otomatis dinyalakan ulang (Status: $lpdSt)."
        } else {
            Log "      [OK] Spooler di-restart & folder antrean PRINTERS dibersihkan."
        }
    }

    function Check-Blockers {
        $warn = 0
        $avs = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows Defender' })
        $fws = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName FirewallProduct -ErrorAction SilentlyContinue | Where-Object { $_.displayName -and $_.displayName -notmatch 'Windows' })
        if ($avs.Count -gt 0 -or $fws.Count -gt 0) {
            $warn++
            $names = @($avs + $fws | Select-Object -ExpandProperty displayName -Unique) -join ', '
            Log "      [!] Terdeteksi Security/AV Pihak ke-3: $names"
            Log "          Solusi: Set jaringan kantor ke Trusted/Private di pengaturan AV tersebut."
        }
        $blockOut = @(Get-NetFirewallProfile -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.DefaultOutboundAction -eq 'Block' })
        if ($blockOut.Count -gt 0) {
            $warn++
            Log ("      [!] Firewall DefaultOutboundAction=Block pada: " + (($blockOut | Select-Object -ExpandProperty Name) -join ', '))
        }
        $portRules = @(Get-NetFirewallPortFilter -ErrorAction SilentlyContinue | Where-Object { $_.RemotePort -in @('445','135','515') -or $_.LocalPort -in @('445','135','515') } | Get-NetFirewallRule -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Block' })
        if ($portRules.Count -gt 0) {
            $warn++
            Log ("      [!] Ada rule Firewall Block di port 445/515/135: " + (($portRules | Select-Object -ExpandProperty DisplayName -Unique) -join ', '))
        }
        $vpns = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and ($_.InterfaceDescription -match 'ProTUN|Proton|Tunnel|NordLynx|Mullvad|Surfshark|Cloudflare|WARP|WireGuard|TAP|TUN|Forti|Cisco|AnyConnect|OpenVPN|VPN|ZeroTier|Tailscale|Hamachi|Radmin' -or $_.Name -match 'VPN|ProTUN|Tunnel|WARP|WireGuard|Tailscale|ZeroTier') })
        if ($vpns.Count -gt 0) {
            $warn++
            $vNames = ($vpns | ForEach-Object { $_.Name + ' (' + $_.InterfaceDescription + ')' }) -join '; '
            Log "      [!] VPN / Tunnel Aktif Terdeteksi: $vNames"
            Log "          Solusi: Disconnect VPN atau aktifkan Allow LAN Connections."
        }
        if ($warn -eq 0) { Log "      [OK] Tidak ada pemblokir lokal (AV/VPN/Firewall aman)." }
    }

    $ts = (Get-Date).ToString('HH:mm:ss')
    Log "=========================================================================="
    Log " [$ts] MENJALANKAN: $ActionName"
    Log "=========================================================================="

    switch ($ActionName) {
        'FIX_CLIENT' {
            Log "[1/6] Mengatur profil jaringan ke Private, binding MSClient/MSServer, & Firewall..."
            Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -ne 'DomainAuthenticated' } | Set-NetConnectionProfile -NetworkCategory Private
            Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.Virtual -eq $false -and $_.InterfaceDescription -notmatch 'ProTUN|Proton|Tunnel|VPN|WARP|WireGuard|Loopback' } | ForEach-Object {
                Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_msclient' -ErrorAction SilentlyContinue
                Enable-NetAdapterBinding -Name $_.Name -ComponentID 'ms_server' -ErrorAction SilentlyContinue
            }
            & sc.exe config mpssvc start= auto | Out-Null
            Start-Service mpssvc -ErrorAction SilentlyContinue
            Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object { $_.Profile -match 'Private|Domain' } | Enable-NetFirewallRule
            Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object { $_.Profile -match 'Private|Domain' } | Enable-NetFirewallRule
            Log "      [OK] Profil Private & Firewall Printer/Discovery aktif."

            Log "[2/6] Mengaktifkan service Spooler, SMB, & Network Discovery..."
            foreach ($sv in @('Spooler','LanmanWorkstation','lmhosts','fdPHost','FDResPub','Dnscache')) {
                & sc.exe config $sv start= auto | Out-Null
                Start-Service $sv -ErrorAction SilentlyContinue
            }
            Log "      [OK] Seluruh service utama aktif."

            Log "[3/6] Menerapkan fix 0x00000709 & 0x00000bc4 (RPC Named Pipes Win 11)..."
            & reg.exe add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f | Out-Null
            & reg.exe add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /t REG_DWORD /d 7 /f | Out-Null
            Log "      [OK] RpcUseNamedPipeProtocol=1, RpcProtocols=7."

            Log "[4/6] Menerapkan fix 0x0000011b & membuka SMB Client Win 11 24H2..."
            & reg.exe add "HKLM\System\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /t REG_DWORD /d 0 /f | Out-Null
            Set-SmbClientConfiguration -EnableInsecureGuestLogons $true -Force
            Set-SmbClientConfiguration -RequireSecuritySignature $false -Force
            & reg.exe add "HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters" /v AllowInsecureGuestAuth /t REG_DWORD /d 1 /f | Out-Null
            Log "      [OK] RpcAuthnLevelPrivacyEnabled=0 & SMB Client terbuka."

            Log "[5/6] Me-restart Spooler (menjaga LPD 515 tetap hidup) & flush DNS..."
            Restart-SpoolerSafe
            & ipconfig.exe /flushdns | Out-Null
            & nbtstat.exe -RR | Out-Null

            Log "[6/6] Memeriksa pemblokir lokal (VPN / AV / Firewall)..."
            Check-Blockers
            Log ""
            Log "[SELESAI] Perbaikan PC Client selesai. Restart PC 1x jika sebelumnya muncul error 24H2 / 0x0000011b."
        }

        'FIX_SERVER' {
            Log "[1/5] Mengatur profil Private & membuka Firewall Printer/RPC/LPD 515..."
            Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -ne 'DomainAuthenticated' } | Set-NetConnectionProfile -NetworkCategory Private
            & sc.exe config mpssvc start= auto | Out-Null
            Start-Service mpssvc -ErrorAction SilentlyContinue
            Get-NetFirewallRule -Group '@FirewallAPI.dll,-28502' | Where-Object { $_.Profile -match 'Private|Domain' } | Enable-NetFirewallRule
            Get-NetFirewallRule -Group '@FirewallAPI.dll,-32752' | Where-Object { $_.Profile -match 'Private|Domain' } | Enable-NetFirewallRule
            if (-not (Get-NetFirewallRule -DisplayName 'Printer Toolkit - LPD Port 515' -ErrorAction SilentlyContinue)) {
                New-NetFirewallRule -DisplayName 'Printer Toolkit - LPD Port 515' -Direction Inbound -Protocol TCP -LocalPort 515 -Action Allow -Profile Private,Domain | Out-Null
            }
            Log "      [OK] Firewall Sharing & TCP 515 terbuka."

            Log "[2/5] Menerapkan fix 0x0000011b & RPC Named Pipes di PC Server..."
            & reg.exe add "HKLM\System\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /t REG_DWORD /d 0 /f | Out-Null
            & reg.exe add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /t REG_DWORD /d 1 /f | Out-Null
            & reg.exe add "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /t REG_DWORD /d 7 /f | Out-Null
            Log "      [OK] Registry server diterapkan."

            Log "[3/5] Mematikan auto-disconnect idle, USB Selective Suspend, & reset Offline..."
            & net.exe config server /autodisconnect:-1 | Out-Null
            & powercfg.exe /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
            & powercfg.exe /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
            & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
            Get-CimInstance Win32_Printer | Where-Object { $_.WorkOffline -eq $true } | Set-CimInstance -Property @{ WorkOffline = $false }
            Log "      [OK] autodisconnect=-1, USB Selective Suspend=Disabled, WorkOffline=False."

            Log "[4/5] Me-restart Spooler & menyalakan LPD Service jika terpasang..."
            Restart-SpoolerSafe

            Log "[5/5] Daftar Printer Shared di PC Server ini:"
            $sp = @(Get-Printer -Full | Where-Object { $_.Shared -eq $true })
            if ($sp.Count -eq 0) {
                Log "      [!] Belum ada printer yang di-Share di PC ini (aktifkan di Printer Properties -> Sharing)."
            } else {
                foreach ($pr in $sp) {
                    Log "      - $($pr.Name)  |  Share: $($pr.ShareName)  |  Port: $($pr.PortName)  |  Status: $($pr.PrinterStatus)"
                    if ($pr.ShareName -match '\s|[^A-Za-z0-9_-]' -or $pr.ShareName.Length -gt 31) {
                        Log "        [Info] ShareName berspasi/simbol/>31 huruf."
                    }
                    if ($pr.PermissionSDDL -and ($pr.PermissionSDDL -match '\(D;[^)]*;;;WD\)' -or $pr.PermissionSDDL -notmatch '\(A;[^)]*;[^)]*SW[^)]*;;;WD\)')) {
                        Log "        [!] Izin Everyone:Print belum aktif -> klik tombol 'Buka Izin Everyone:Print'."
                    }
                }
            }
            Log ""
            Log "[SELESAI] Perbaikan PC Server selesai."
        }

        'RESET_SPOOLER_LPD' {
            Log "Membersihkan semua dokumen antrean cetak nyangkut & mereset Spooler..."
            Restart-SpoolerSafe
            $lpd = Get-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue
            if ($lpd) {
                Log "Status akhir: Spooler=$((Get-Service Spooler).Status)  |  LPDSVC (Port 515)=$($lpd.Status)"
            } else {
                Log "Status akhir: Spooler=$((Get-Service Spooler).Status)  |  LPDSVC=Belum terpasang di PC ini"
            }
            Log "[SELESAI] Antrean Spooler bersih."
        }

        'ENABLE_LPD_515' {
            Log "[1/3] Memeriksa layanan Windows LPD Print Service (LPDSVC / Port 515)..."
            $svc = Get-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue
            if (-not $svc) {
                Log "      [Info] Fitur LPD Print Service belum terpasang. Mengaktifkan fitur Windows 'Printing-Foundation-LPDPrintService'..."
                try {
                    Enable-WindowsOptionalFeature -Online -FeatureName 'Printing-Foundation-LPDPrintService' -All -NoRestart -ErrorAction Stop | Out-Null
                    Log "      [OK] Fitur Windows LPD Print Service berhasil diaktifkan."
                } catch {
                    Log "      [!] Gagal mengaktifkan otomatis: $($_.Exception.Message)"
                    Log "          Coba aktifkan manual di: Turn Windows features on or off -> Print and Document Services -> LPD Print Service."
                }
                $svc = Get-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue
            }
            Log "[2/3] Mengatur LPDSVC menjadi Automatic & menyalakannya..."
            if ($svc) {
                & sc.exe config LPDSVC start= auto | Out-Null
                Start-Service -Name 'Spooler' -ErrorAction SilentlyContinue
                Start-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 400
                $stNow = (Get-Service -Name 'LPDSVC').Status
                Log "      [OK] LPDSVC Status: $stNow (Startup: Automatic)"
            } else {
                Log "      [!] Service LPDSVC belum tersedia (mungkin perlu restart Windows setelah aktivasi fitur)."
            }
            Log "[3/3] Membuka Firewall Inbound TCP Port 515..."
            $rule = Get-NetFirewallRule -DisplayName 'Printer Toolkit - LPD Port 515' -ErrorAction SilentlyContinue
            if (-not $rule) {
                New-NetFirewallRule -DisplayName 'Printer Toolkit - LPD Port 515' -Direction Inbound -Protocol TCP -LocalPort 515 -Action Allow -Profile Private,Domain | Out-Null
            } else {
                Enable-NetFirewallRule -DisplayName 'Printer Toolkit - LPD Port 515' | Out-Null
            }
            $listen = @(Get-NetTCPConnection -LocalPort 515 -State Listen -ErrorAction SilentlyContinue)
            if ($listen.Count -gt 0) {
                Log "      [OK] Port TCP 515 aktif dan mendengarkan (LISTENING)!"
                Log "      PC ini sekarang bisa diakses cetak dari laptop lain tanpa error 0x0000011b."
            } else {
                Log "      [!] Port 515 belum terlihat LISTENING. Pastikan service LPDSVC berstatus Running."
            }
        }

        'FIX_OFFLINE_BIDI' {
            Log "[1/4] Mengubah semua printer berstatus WorkOffline menjadi Online..."
            $offs = @(Get-CimInstance Win32_Printer | Where-Object { $_.WorkOffline -eq $true })
            if ($offs.Count -eq 0) { Log "      [OK] Tidak ada printer yang terkunci mode Offline." }
            foreach ($p in $offs) {
                Set-CimInstance -InputObject $p -Property @{ WorkOffline = $false }
                Log "      [FIXED] Kembali Online: $($p.Name)"
            }

            Log "[2/4] Mematikan SNMP Status Enabled pada semua Standard TCP/IP Port..."
            $snmps = @(Get-CimInstance Win32_TCPIPPrinterPort | Where-Object { $_.SNMPEnabled -eq $true })
            if ($snmps.Count -eq 0) { Log "      [OK] Tidak ada port TCP/IP dengan SNMP aktif." }
            foreach ($tp in $snmps) {
                Set-CimInstance -InputObject $tp -Property @{ SNMPEnabled = $false }
                Log "      [FIXED] SNMP dimatikan di port: $($tp.Name)"
            }

            Log "[3/4] Mematikan Bidirectional Support (EnableBIDI) pada printer port jaringan (LPR/TCP)..."
            $tcpNames = @(Get-CimInstance Win32_TCPIPPrinterPort | Select-Object -ExpandProperty Name)
            $bidis = @(Get-CimInstance Win32_Printer | Where-Object { $_.EnableBIDI -eq $true -and ($tcpNames -contains $_.PortName -or $_.PortName -match '^(LPR_|IP_)') })
            if ($bidis.Count -eq 0) { Log "      [OK] Tidak ada printer jaringan dengan EnableBIDI aktif." }
            foreach ($bp in $bidis) {
                Set-CimInstance -InputObject $bp -Property @{ EnableBIDI = $false }
                Log "      [FIXED] EnableBIDI dimatikan pada: $($bp.Name) (fix Canon/Epson 'Collecting printer status.')"
            }

            Log "[4/4] Mematikan USB Selective Suspend & restart Spooler..."
            & powercfg.exe /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
            & powercfg.exe /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 | Out-Null
            & powercfg.exe /setactive SCHEME_CURRENT | Out-Null
            Restart-SpoolerSafe
            Log "[SELESAI] Perbaikan Printer Offline, SNMP, & BiDi selesai."
        }

        'OPEN_PNP' {
            Log "Membuka kebijakan Point and Print (RestrictDriverInstallationToAdministrators = 0)..."
            & reg.exe add "HKLM\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v RestrictDriverInstallationToAdministrators /t REG_DWORD /d 0 /f | Out-Null
            Restart-SpoolerSafe
            Log "[OK] Point and Print dibuka sementara (fix 0x00000bcb / 0x0000007c). Bisa di-rollback setelah driver terpasang."
        }

        'FIX_1219' {
            Log "Membersihkan semua sesi SMB (net use *) & tiket Kerberos (klist purge)..."
            $before = (& net.exe use 2>&1) -join "`r`n"
            & net.exe use * /delete /y | Out-Null
            & klist.exe purge | Out-Null
            Log "[OK] Seluruh sesi SMB konflik (Error 1219) dibersihkan."
        }

        'FIX_EVERYONE_0005' {
            Log "Memeriksa & membuka izin Everyone:Print (SDDL WD) untuk semua printer Shared di PC ini..."
            $sp = @(Get-Printer -Full | Where-Object { $_.Shared -eq $true })
            if ($sp.Count -eq 0) {
                Log "      [Info] Tidak ada printer berstatus Shared di PC ini."
            } else {
                foreach ($pr in $sp) {
                    $sd = $pr.PermissionSDDL
                    if (-not $sd) { Log "      [!] SDDL tidak terbaca untuk: $($pr.Name)"; continue }
                    $need = ($sd -match '\(D;[^)]*;;;WD\)' -or $sd -notmatch '\(A;[^)]*;[^)]*SW[^)]*;;;WD\)')
                    if (-not $need) {
                        Log "      [OK] Izin Everyone:Print sudah aktif pada: $($pr.Name)"
                    } else {
                        $clean = ($sd -replace '\(D;[^)]*;;;WD\)', '')
                        if ($clean -notmatch '\(A;[^)]*;[^)]*SW[^)]*;;;WD\)') {
                            $addAce = '(A;;SWRC;;;WD)'
                            if ($clean -notmatch '\(A;[^)]*CIIO[^)]*;;;WD\)') { $addAce = '(A;;SWRC;;;WD)(A;CIIO;GX;;;WD)' }
                            if ($clean -match 'S:\(') { $clean = $clean -replace 'S:\(', ($addAce + 'S:(') } else { $clean = $clean + $addAce }
                        }
                        try {
                            Set-Printer -Name $pr.Name -PermissionSDDL $clean -ErrorAction Stop
                            Log "      [FIXED] Izin Everyone:Print diaktifkan pada: $($pr.Name)"
                        } catch {
                            Log "      [!] Gagal ubah SDDL $($pr.Name): $($_.Exception.Message)"
                        }
                    }
                }
            }
            Log "[SELESAI] Pemeriksaan izin 0x00000005 selesai."
        }

        'ROLLBACK_REG' {
            Log "Menghapus 4 key kebijakan registry printer custom..."
            & reg.exe delete "HKLM\System\CurrentControlSet\Control\Print" /v RpcAuthnLevelPrivacyEnabled /f | Out-Null
            & reg.exe delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcUseNamedPipeProtocol /f | Out-Null
            & reg.exe delete "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC" /v RpcProtocols /f | Out-Null
            & reg.exe delete "HKLM\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint" /v RestrictDriverInstallationToAdministrators /f | Out-Null
            Restart-SpoolerSafe
            Log "[OK] Registry printer dikembalikan ke default aman Windows."
        }

        'CHECK_SERVER_CLIENTS' {
            $ips = @(Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notmatch '^169\.254\.' } | Select-Object -ExpandProperty IPAddress -Unique)
            Log "--- 1. Identitas PC Ini ---"
            Log "  Nama PC : $env:COMPUTERNAME"
            Log "  Akun    : $env:USERDOMAIN\$env:USERNAME"
            Log ("  IPv4    : " + $(if ($ips.Count -gt 0) { $ips -join ', ' } else { '(tidak terdeteksi)' }))
            $lpdSvc = Get-Service -Name 'LPDSVC' -ErrorAction SilentlyContinue
            Log ("  LPD 515 : " + $(if ($lpdSvc) { "$($lpdSvc.Status) ($($lpdSvc.StartType))" } else { 'Belum terpasang' }))
            Log ""
            Log "--- 2. Printer yang Di-Share di PC Ini ---"
            $shared = @(Get-Printer -Full | Where-Object { $_.Shared -eq $true })
            if ($shared.Count -eq 0) {
                Log "  (Belum ada printer berstatus Shared di PC ini)"
            } else {
                foreach ($s in $shared) {
                    Log "  - $($s.Name) | Share: $($s.ShareName) | Port: $($s.PortName) | Status: $($s.PrinterStatus) | Jobs: $($s.JobCount)"
                }
            }
            Log ""
            Log "--- 3. Client Tersambung (SMB & TCP 445/515/135) ---"
            $smbSess = @(Get-SmbSession -ErrorAction SilentlyContinue)
            if ($smbSess.Count -gt 0) {
                foreach ($ss in $smbSess) {
                    Log "  [SMB] $($ss.ClientComputerName) | User: $($ss.ClientUserName) | Opens: $($ss.NumOpens) | Dialect: $($ss.Dialect)"
                }
            } else { Log "  [SMB] (belum ada sesi SMB aktif)" }
            $tcpC = @(Get-NetTCPConnection -LocalPort 445,515,135 -State Established -ErrorAction SilentlyContinue | Where-Object { $_.RemoteAddress -notin @('127.0.0.1','::1','0.0.0.0','::') })
            if ($tcpC.Count -gt 0) {
                foreach ($tc in $tcpC) { Log "  [TCP] Client $($tc.RemoteAddress) -> Port $($tc.LocalPort)" }
            } else { Log "  [TCP] (tidak ada koneksi aktif ke port 445/515/135)" }
            Log ""
            Log "--- 4. Antrean Aktif & 10 Riwayat Cetak Terakhir (Event 307) ---"
            $anyJ = $false
            foreach ($s in $shared) {
                foreach ($jb in @(Get-PrintJob -PrinterName $s.Name -ErrorAction SilentlyContinue)) {
                    $anyJ = $true
                    Log "  [Antrean] $($jb.PrinterName) #$($jb.Id) | $($jb.UserName) | $($jb.DocumentName) | $($jb.JobStatus)"
                }
            }
            if (-not $anyJ) { Log "  Antrean aktif: (kosong)" }
            try {
                $evts = @(Get-WinEvent -LogName 'Microsoft-Windows-PrintService/Operational' -FilterXPath '*[System[EventID=307]]' -MaxEvents 10 -ErrorAction Stop)
                foreach ($ev in $evts) {
                    if ($ev.Properties.Count -ge 5) {
                        Log ("  [Log " + $ev.TimeCreated.ToString('dd/MM HH:mm') + "] Client: " + $ev.Properties[3].Value + " | User: " + $ev.Properties[2].Value + " | Printer: " + $ev.Properties[4].Value + " | Dok: " + $ev.Properties[1].Value)
                    }
                }
            } catch { Log "  Riwayat Event 307: (log PrintService/Operational belum aktif di Windows ini)" }
        }

        'DIAGNOSTIK' {
            $os = Get-CimInstance Win32_OperatingSystem
            $cs = Get-CimInstance Win32_ComputerSystem
            Log "--- 1. Sistem & Service Utama ---"
            Log "  OS       : $($os.Caption) | Build $($os.BuildNumber) | Arch: $env:PROCESSOR_ARCHITECTURE | Domain: $($cs.PartOfDomain)"
            if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { Log "  [!] ARM64 terdeteksi: gunakan driver ARM64 / Microsoft IPP Class Driver." }
            foreach ($sn in @('Spooler','LPDSVC','mpssvc','LanmanWorkstation','lmhosts','fdPHost','FDResPub')) {
                $sv = Get-Service -Name $sn -ErrorAction SilentlyContinue
                if ($sv) { Log ("  Service  : {0,-18} -> {1,-10} ({2})" -f $sv.Name, $sv.Status, $sv.StartType) }
                else     { Log ("  Service  : {0,-18} -> Tidak terpasang" -f $sn) }
            }
            Log ""
            Log "--- 2. Registry Printer Sharing ---"
            $r1 = (Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Print' -EA 0).RpcAuthnLevelPrivacyEnabled
            $r2 = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC' -EA 0).RpcUseNamedPipeProtocol
            $r3 = (Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers\RPC' -EA 0).RpcProtocols
            $r4 = (Get-ItemProperty 'HKLM:\Software\Policies\Microsoft\Windows NT\Printers\PointAndPrint' -EA 0).RestrictDriverInstallationToAdministrators
            Log "  RpcAuthnLevelPrivacyEnabled (0=Fix 11b) : $r1"
            Log "  RpcUseNamedPipeProtocol     (1=Fix 709) : $r2"
            Log "  RpcProtocols                (7=Fix bc4) : $r3"
            Log "  RestrictDriverInstallToAdmin (0=PnP)    : $r4"
            Log ""
            Log "--- 3. Profil Jaringan & Pemblokir Lokal ---"
            foreach ($np in @(Get-NetConnectionProfile)) {
                Log "  Profil : $($np.Name) ($($np.InterfaceAlias)) -> $($np.NetworkCategory)"
            }
            Check-Blockers
            Log ""
            Log "--- 4. Printer Lokal, Status Offline, SNMP, & EnableBIDI ---"
            $tcpNames = @(Get-CimInstance Win32_TCPIPPrinterPort | Select-Object -ExpandProperty Name)
            foreach ($p in @(Get-CimInstance Win32_Printer)) {
                $flags = @()
                if ($p.WorkOffline) { $flags += 'OFFLINE!' }
                if ($p.EnableBIDI -and ($tcpNames -contains $p.PortName -or $p.PortName -match '^(LPR_|IP_)')) { $flags += 'BiDi=ON(rawan hang Canon/Epson)' }
                $fStr = if ($flags.Count -gt 0) { '  [' + ($flags -join ', ') + ']' } else { '' }
                Log "  - $($p.Name) | Port: $($p.PortName) | Shared: $($p.Shared)$fStr"
            }
            $snmps = @(Get-CimInstance Win32_TCPIPPrinterPort | Where-Object { $_.SNMPEnabled -eq $true })
            if ($snmps.Count -gt 0) { Log ("  [!] Port TCP/IP dengan SNMP aktif: " + (($snmps | Select-Object -ExpandProperty Name) -join ', ')) }

            if ($Param1 -and $Param1.Trim() -ne '') {
                $tip = $Param1.Trim()
                Log ""
                Log "--- 5. Tes Koneksi ke Target: $tip ---"
                foreach ($pt in @(
                    @{ P=515;  N='LPD/LPR (Anti-0x11b)' },
                    @{ P=9100; N='RAW Printer LAN' },
                    @{ P=631;  N='IPP / AirPrint' },
                    @{ P=445;  N='Windows SMB Share' },
                    @{ P=135;  N='Windows RPC' }
                )) {
                    $c = New-Object System.Net.Sockets.TcpClient
                    $ok = $false
                    try {
                        $ar = $c.BeginConnect($tip, $pt.P, $null, $null)
                        if ($ar.AsyncWaitHandle.WaitOne(1000, $false)) { $c.EndConnect($ar); $ok = $c.Connected }
                    } catch {} finally { $c.Close() }
                    Log ("  Port {0,-4} ({1,-20}) -> {2}" -f $pt.P, $pt.N, $(if ($ok) { 'TERBUKA' } else { 'Tutup / Tidak Merespons' }))
                }
                $pingOk = Test-Connection -ComputerName $tip -Count 1 -Quiet -ErrorAction SilentlyContinue
                Log "  Ping ICMP                          -> $(if ($pingOk) { 'BERHASIL' } else { 'Gagal (bisa karena Firewall ICMP blokir)' })"
                $rPrts = @(Get-Printer -ComputerName $tip -ErrorAction SilentlyContinue | Where-Object { $_.Shared -eq $true })
                if ($rPrts.Count -gt 0) {
                    Log "  Printer Shared di ${tip}:"
                    foreach ($rp in $rPrts) {
                        Log "    -> $($rp.ShareName) | Driver: $($rp.DriverName) | Status: $($rp.PrinterStatus) | Antrean(Jobs): $($rp.JobCount)"
                    }
                }
            }
        }
    }
    return $sb.ToString()
}

# ----------------------------------------------------------------------------
# XAML: SPLASH / LOADING SCREEN (CYBER TERMINAL STYLE)
# ----------------------------------------------------------------------------
$SPLASH_XAML = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Printer Toolkit LAN - Loading"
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
            <Canvas IsHitTestVisible="False">
                <Ellipse Canvas.Left="74" Canvas.Top="48" Width="3" Height="3" Fill="#CBD5E1" Opacity="0.75"/>
                <Ellipse Canvas.Left="248" Canvas.Top="36" Width="2.5" Height="2.5" Fill="#94A3B8" Opacity="0.7"/>
                <Ellipse Canvas.Left="332" Canvas.Top="68" Width="3" Height="3" Fill="#E2E8F0" Opacity="0.8"/>
                <Ellipse Canvas.Left="418" Canvas.Top="94" Width="7" Height="7" Stroke="#CBD5E1" StrokeThickness="1.3" Opacity="0.85"/>
                <Ellipse Canvas.Left="68" Canvas.Top="310" Width="7" Height="7" Stroke="#CBD5E1" StrokeThickness="1.3" Opacity="0.8"/>
                <Ellipse Canvas.Left="124" Canvas.Top="275" Width="2.5" Height="2.5" Fill="#94A3B8" Opacity="0.6"/>
                <Ellipse Canvas.Left="310" Canvas.Top="322" Width="3" Height="3" Fill="#38BDF8" Opacity="0.7"/>
                <Ellipse Canvas.Left="540" Canvas.Top="52" Width="2.5" Height="2.5" Fill="#94A3B8" Opacity="0.6"/>

                <Ellipse Canvas.Left="465" Canvas.Top="36" Width="290" Height="290" Stroke="#17344D" StrokeThickness="2" Opacity="0.65"/>
                <Ellipse Canvas.Left="510" Canvas.Top="81" Width="200" Height="200" Stroke="#1D4160" StrokeThickness="1.8" StrokeDashArray="6 4" Opacity="0.65"/>
                <Ellipse Canvas.Left="555" Canvas.Top="126" Width="110" Height="110" Stroke="#245175" StrokeThickness="1.5" Opacity="0.65"/>
                <Path Data="M 445,181 L 745,181 M 610,20 L 610,340 M 495,68 L 725,295" Stroke="#163047" StrokeThickness="1.2" Opacity="0.55"/>
                <Path Data="M 580,148 L 640,148 L 640,166 L 580,166 Z M 568,166 L 652,166 L 652,202 L 638,202 L 638,214 L 582,214 L 582,202 L 568,202 Z M 588,188 L 632,188 L 632,208 L 588,208 Z"
                      Stroke="#2B618C" StrokeThickness="2" Fill="#0F263B" Opacity="0.55"/>
                <Ellipse Canvas.Left="610" Canvas.Top="95" Width="9" Height="9" Fill="#22D3EE" Opacity="0.45"/>
                <Ellipse Canvas.Left="508" Canvas.Top="192" Width="7" Height="7" Fill="#EF4444" Opacity="0.5"/>
                <Ellipse Canvas.Left="682" Canvas.Top="234" Width="8" Height="8" Fill="#84CC16" Opacity="0.45"/>
            </Canvas>

            <Grid Margin="28,24,28,20">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" LastChildFill="False">
                    <TextBlock Text="PRINTER TOOLKIT LAN  //  ALL-IN-ONE OFFICE UTILITY"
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

                <Grid Grid.Row="1" Margin="0,12,0,4">
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock FontFamily="Consolas" FontSize="12.5" FontWeight="Bold" Foreground="#5FA2E8"
                                   LineHeight="15" Margin="8,0,0,10" x:Name="TxtAsciiTop"/>

                        <StackPanel Orientation="Horizontal" Margin="138,0,0,14">
                            <TextBlock x:Name="TxtReticle" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold"
                                       Foreground="#22D3EE" LineHeight="15" VerticalAlignment="Center" Margin="0,0,22,0"
                                       TextAlignment="Center"/>
                            <TextBlock x:Name="TxtAsciiRed" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold"
                                       Foreground="#F43F5E" LineHeight="15" Margin="0,0,8,0"/>
                            <TextBlock x:Name="TxtAsciiBlue" FontFamily="Consolas" FontSize="12.5" FontWeight="Bold"
                                       Foreground="#5FA2E8" LineHeight="15"/>
                        </StackPanel>

                        <StackPanel Margin="154,2,0,0">
                            <TextBlock Text="All-in-One LAN Print &amp; Sharing Repair Toolkit"
                                       FontFamily="Consolas" FontSize="13.5" FontWeight="Bold" Foreground="#A3E635"/>
                            <TextBlock Text="Cetak jaringan tanpa USB + Perbaikan Client, Server &amp; LPD 515"
                                       FontFamily="Consolas" FontSize="11.5" Foreground="#84CC16" Margin="0,2,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Grid>

                <Border Grid.Row="2" Background="#07121D" BorderBrush="#183148" BorderThickness="1" CornerRadius="8" Padding="14,10" Margin="0,6,0,10">
                    <StackPanel>
                        <TextBlock x:Name="TxtBootHeader" FontFamily="Consolas" FontSize="11.5" Foreground="#EAB308"
                                   Text="       =[ printer-toolkit-gui v2.5  |  GUI + CLI 11 Menu Win 10/11     ]"/>
                        <TextBlock x:Name="TxtBootNet" FontFamily="Consolas" FontSize="11.5" Foreground="#CBD5E1" Margin="0,3,0,0"
                                   Text="+ -- --=[ network: mendeteksi jaringan lokal...                        ]"/>
                        <TextBlock x:Name="TxtBootStep" FontFamily="Consolas" FontSize="11.5" Foreground="#38BDF8" Margin="0,3,0,0"
                                   Text="+ -- --=[ status : menginisialisasi modul pemindai printer...          ]"/>
                    </StackPanel>
                </Border>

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
# XAML: MAIN WINDOW ALL-IN-ONE WPF (3 TAB + DARK & LIGHT THEME)
# ----------------------------------------------------------------------------
$MAIN_XAML = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Printer Toolkit LAN v2.5 - Quick Print &amp; Perbaikan Printer Sharing"
        Width="1080" Height="730"
        MinWidth="940" MinHeight="630"
        WindowStartupLocation="CenterScreen"
        AllowDrop="True"
        FontFamily="Segoe UI"
        Background="{DynamicResource WindowBg}"
        Foreground="{DynamicResource TextPrimary}">
    <Window.Resources>
        <SolidColorBrush x:Key="WindowBg" Color="#0B131E"/>
        <SolidColorBrush x:Key="HeaderBg" Color="#0E1D2F"/>
        <SolidColorBrush x:Key="HeaderBorder" Color="#1C3550"/>
        <SolidColorBrush x:Key="TabBarBg" Color="#0D1927"/>
        <SolidColorBrush x:Key="CardBg" Color="#121F2F"/>
        <SolidColorBrush x:Key="CardBorder" Color="#20354C"/>
        <SolidColorBrush x:Key="InputBg" Color="#0C1622"/>
        <SolidColorBrush x:Key="InputBorder" Color="#2A4461"/>
        <SolidColorBrush x:Key="ConsoleBg" Color="#07101A"/>
        <SolidColorBrush x:Key="ConsoleFg" Color="#D8E6F3"/>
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
        <SolidColorBrush x:Key="BtnAmberBg" Color="#92400E"/>
        <SolidColorBrush x:Key="BtnAmberHover" Color="#B45309"/>
        <SolidColorBrush x:Key="BtnDisabledBg" Color="#1E293B"/>
        <SolidColorBrush x:Key="BtnDisabledText" Color="#64748B"/>
        <SolidColorBrush x:Key="DangerBg" Color="#3B1218"/>
        <SolidColorBrush x:Key="DangerHover" Color="#531A22"/>
        <SolidColorBrush x:Key="DangerBorder" Color="#7F1D1D"/>
        <SolidColorBrush x:Key="DangerText" Color="#FCA5A5"/>
        <SolidColorBrush x:Key="ErrorCodeFg" Color="#FBBF24"/>
        <SolidColorBrush x:Key="StatusBarBg" Color="#09111B"/>

        <!-- Tombol Base -->
        <Style x:Key="BaseBtn" TargetType="Button">
            <Setter Property="FontFamily" Value="Segoe UI"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Padding" Value="14,8"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center" RecognizesAccessKey="False"/>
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
            <Setter Property="Padding" Value="12,7"/>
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

        <!-- Tombol Aksi Perbaikan (Rata Kiri dengan Judul + Subjudul) -->
        <Style x:Key="RepairBtn" TargetType="Button" BasedOn="{StaticResource NeutralBtn}">
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Padding" Value="13,9"/>
            <Setter Property="Margin" Value="0,0,0,8"/>
        </Style>

        <!-- Tab Navigation Button -->
        <Style x:Key="NavTabBtn" TargetType="RadioButton">
            <Setter Property="Foreground" Value="{DynamicResource TextMuted}"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="18,11"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="RadioButton">
                        <Border x:Name="bd" Background="Transparent" BorderBrush="Transparent" BorderThickness="0,0,0,3" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="False"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
                            </Trigger>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter Property="Foreground" Value="{DynamicResource SectionTitle}"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#22D3EE"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- TextBox Modern -->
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

        <!-- CheckBox Modern -->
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

        <!-- ScrollBar Minimalis -->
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

        <!-- ComboBox Dark/Light Safe -->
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

        <!-- DataGrid Modern -->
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
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- 1. HEADER BAR -->
        <Border Grid.Row="0" Background="{DynamicResource HeaderBg}" BorderBrush="{DynamicResource HeaderBorder}" BorderThickness="0,0,0,1" Padding="20,13">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <StackPanel Grid.Column="0" VerticalAlignment="Center">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Width="9" Height="9" CornerRadius="5" Background="#22D3EE" Margin="0,1,9,0" VerticalAlignment="Center"/>
                        <TextBlock Text="Printer Toolkit LAN" FontSize="19" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                        <Border Background="#16324B" BorderBrush="#2A5478" BorderThickness="1" CornerRadius="4" Padding="6,1" Margin="10,2,0,0" VerticalAlignment="Center">
                            <TextBlock Text="v2.5 All-in-One" FontFamily="Consolas" FontSize="10.5" FontWeight="Bold" Foreground="#38BDF8"/>
                        </Border>
                    </StackPanel>
                    <TextBlock x:Name="TxtNetInfo" Text="Memeriksa jaringan aktif..." FontSize="12" Foreground="#B9D0E5" Margin="18,4,0,0"/>
                </StackPanel>

                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnTheme" Content="Mode Terang" Style="{StaticResource HeaderGhostBtn}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnOpenCli" Content="Mode CLI (11 Menu)" Style="{StaticResource HeaderGhostBtn}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnScan" Content="Scan Ulang (F5)" Style="{StaticResource PrimaryBtn}"/>
                </StackPanel>
            </Grid>
        </Border>

        <!-- 2. BAR NAVIGASI 3 TAB -->
        <Border Grid.Row="1" Background="{DynamicResource TabBarBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="0,0,0,1" Padding="18,0">
            <StackPanel Orientation="Horizontal">
                <RadioButton x:Name="TabBtnPrint" Content="1. Quick Print &amp; Scan LAN" Style="{StaticResource NavTabBtn}" IsChecked="True" GroupName="MainNav"/>
                <RadioButton x:Name="TabBtnRepair" Content="2. Perbaikan Client, Server &amp; LPD 515" Style="{StaticResource NavTabBtn}" GroupName="MainNav"/>
                <RadioButton x:Name="TabBtnDiag" Content="3. Diagnostik &amp; Kamus Error" Style="{StaticResource NavTabBtn}" GroupName="MainNav"/>
            </StackPanel>
        </Border>

        <!-- 3. AREA KONTEN 3 TAB -->
        <Grid Grid.Row="2">

            <!-- ================= TAB 1: QUICK PRINT & SCAN LAN ================= -->
            <Grid x:Name="ViewTab1" Margin="18,14,18,12" Visibility="Visible">
                <Grid.RowDefinitions>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- Card Daftar Printer -->
                <Border Grid.Row="0" Margin="0,0,0,12" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="16,13">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>

                        <Grid Grid.Row="0" Margin="0,0,0,11">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="210"/>
                            </Grid.ColumnDefinitions>

                            <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="Daftar Printer Siap di Jaringan" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" VerticalAlignment="Center"/>
                                <TextBlock x:Name="TxtPrinterSummary" Text="" FontSize="12" Foreground="{DynamicResource TextMuted}" Margin="10,1,0,0" VerticalAlignment="Center"/>
                            </StackPanel>

                            <CheckBox x:Name="ChkSmb" Grid.Column="1" Content="Sertakan PC SMB (445)"
                                      Foreground="{DynamicResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="0,0,12,0"/>

                            <Button x:Name="BtnAddManual" Grid.Column="2" Content="+ Manual" Style="{StaticResource NeutralBtn}" Padding="11,5" FontSize="12" Margin="0,0,10,0"/>

                            <Grid Grid.Column="3">
                                <TextBox x:Name="TxtFilter" Style="{StaticResource ModernTextBox}" Padding="10,5,10,5"/>
                                <TextBlock x:Name="TxtFilterPlaceholder" Text="Cari nama / PC / IP..." IsHitTestVisible="False"
                                           Foreground="{DynamicResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="12,0,0,0"/>
                            </Grid>
                        </Grid>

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

                            <Border x:Name="OverlayEmpty" Background="{DynamicResource RowBg}" Opacity="0.96" Visibility="Collapsed" Margin="1,34,1,1">
                                <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" MaxWidth="580">
                                    <TextBlock x:Name="TxtEmptyTitle" Text="Memindai printer di jaringan..." FontSize="14.5" FontWeight="SemiBold"
                                               Foreground="{DynamicResource TextPrimary}" TextAlignment="Center"/>
                                    <TextBlock x:Name="TxtEmptySub" Text="Harap tunggu beberapa detik." FontSize="12"
                                               Foreground="{DynamicResource TextMuted}" TextAlignment="Center" TextWrapping="Wrap" Margin="0,6,0,0"/>
                                </StackPanel>
                            </Border>
                        </Grid>

                        <Grid Grid.Row="2" Margin="0,11,0,0">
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

                <!-- Card Pilih Dokumen -->
                <Border Grid.Row="1" Margin="0,0,0,12" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="16,12">
                    <StackPanel>
                        <TextBlock Text="Dokumen untuk Cetak Cepat (Opsional - Drag &amp; Drop File ke Jendela Ini)"
                                   FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" Margin="0,0,0,8"/>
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
                        <TextBlock Text="Tips: Pasang printer ke Windows (otomatis SNMP=Off &amp; BiDi=Off) lalu cetak lewat Ctrl+P agar bebas atur halaman dan ukuran kertas (A4/F4/A3)."
                                   FontSize="11.5" Foreground="{DynamicResource TextMuted}" Margin="2,7,0,0" TextWrapping="Wrap"/>
                    </StackPanel>
                </Border>

                <!-- Action Bar Tab 1 -->
                <Grid Grid.Row="2">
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
            </Grid>

            <!-- ================= TAB 2: PERBAIKAN CLIENT, SERVER & LPD 515 ================= -->
            <Grid x:Name="ViewTab2" Margin="18,14,18,12" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                </Grid.RowDefinitions>

                <!-- 2 Kolom Tombol Perbaikan -->
                <Grid Grid.Row="0" Margin="0,0,0,12">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="14"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>

                    <!-- Kolom Kiri: PC Client & Spooler -->
                    <Border Grid.Column="0" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="15,13">
                        <StackPanel>
                            <TextBlock Text="Perbaikan PC Client &amp; Antrean Spooler" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" Margin="0,0,0,10"/>

                            <Button x:Name="BtnRepClient" Style="{StaticResource PrimaryBtn}" HorizontalContentAlignment="Left" Padding="13,9" Margin="0,0,0,8">
                                <StackPanel>
                                    <TextBlock Text="Perbaiki PC Client Lengkap (Win 10 &amp; Win 11)" FontWeight="Bold" Foreground="#FFFFFF"/>
                                    <TextBlock Text="Fix 0x709, 0xbc4, 0x11b, 0x6d9, SMB 24H2, Firewall Private, &amp; Services" FontSize="11" Foreground="#DBEAFE"/>
                                </StackPanel>
                            </Button>

                            <Button x:Name="BtnRepSpooler" Style="{StaticResource RepairBtn}">
                                <StackPanel>
                                    <TextBlock Text="Reset Antrean Spooler + Auto-Start LPD (Port 515)" FontWeight="SemiBold"/>
                                    <TextBlock Text="Hapus paksa antrean nyangkut dan pastikan LPD Port 515 tetap menyala" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                </StackPanel>
                            </Button>

                            <Grid Margin="0,0,0,8">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="8"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Button x:Name="BtnRepPnp" Grid.Column="0" Content="Buka Point &amp; Print (0xbcb)" Style="{StaticResource NeutralBtn}" Padding="10,8" FontSize="12"/>
                                <Button x:Name="BtnRep1219" Grid.Column="2" Content="Hapus Konflik SMB (1219)" Style="{StaticResource NeutralBtn}" Padding="10,8" FontSize="12"/>
                            </Grid>

                            <Button x:Name="BtnRepRollback" Content="Rollback Registry Printer ke Default Aman Windows" Style="{StaticResource DangerBtn}" Padding="12,8" FontSize="12"/>
                        </StackPanel>
                    </Border>

                    <!-- Kolom Kanan: PC Server & LPD Port 515 -->
                    <Border Grid.Column="2" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="15,13">
                        <StackPanel>
                            <TextBlock Text="Perbaikan PC Server Printer (USB) &amp; LPD Port 515" FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" Margin="0,0,0,10"/>

                            <Button x:Name="BtnRepLpd" Style="{StaticResource GreenBtn}" HorizontalContentAlignment="Left" Padding="13,9" Margin="0,0,0,8">
                                <StackPanel>
                                    <TextBlock Text="Aktifkan / Nyalakan LPD Port 515 (Anti-0x0000011b)" FontWeight="Bold" Foreground="#FFFFFF"/>
                                    <TextBlock Text="Nyalakan LPDSVC + buka Firewall TCP 515 agar PC lain bebas cetak via LPR" FontSize="11" Foreground="#DCFCE7"/>
                                </StackPanel>
                            </Button>

                            <Button x:Name="BtnRepServer" Style="{StaticResource RepairBtn}">
                                <StackPanel>
                                    <TextBlock Text="Perbaiki PC Server Printer (Tercolok USB Printer)" FontWeight="SemiBold"/>
                                    <TextBlock Text="Fix 0x11b, Named Pipes, Firewall, anti-idle, USB Suspend Off, &amp; cek Share" FontSize="11" Foreground="{DynamicResource TextMuted}"/>
                                </StackPanel>
                            </Button>

                            <Grid Margin="0,0,0,8">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="8"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Button x:Name="BtnRepOffline" Grid.Column="0" Content="Fix Offline / SNMP / BiDi" Style="{StaticResource NeutralBtn}" Padding="10,8" FontSize="12"/>
                                <Button x:Name="BtnRep0005" Grid.Column="2" Content="Buka Everyone:Print (0x05)" Style="{StaticResource NeutralBtn}" Padding="10,8" FontSize="12"/>
                            </Grid>

                            <Button x:Name="BtnRepClients" Content="Cek Daftar Printer Server, Client Tersambung &amp; Riwayat Cetak" Style="{StaticResource NeutralBtn}" Padding="12,8" FontSize="12"/>
                        </StackPanel>
                    </Border>
                </Grid>

                <!-- Log Output Perbaikan -->
                <Border Grid.Row="1" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="15,12">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>

                        <Grid Grid.Row="0" Margin="0,0,0,8">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <TextBlock Text="Log Eksekusi Perbaikan (Real-Time)" FontSize="13" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}" VerticalAlignment="Center"/>
                            <Button x:Name="BtnCopyRepLog" Grid.Column="1" Content="Salin Log" Style="{StaticResource NeutralBtn}" Padding="12,5" FontSize="11.5" Margin="0,0,8,0"/>
                            <Button x:Name="BtnClearRepLog" Grid.Column="2" Content="Bersihkan" Style="{StaticResource NeutralBtn}" Padding="12,5" FontSize="11.5"/>
                        </Grid>

                        <TextBox x:Name="TxtRepairLog" Grid.Row="1" IsReadOnly="True" TextWrapping="Wrap"
                                 VerticalScrollBarVisibility="Auto" AcceptsReturn="True"
                                 FontFamily="Consolas" FontSize="12" Padding="12,10"
                                 Background="{DynamicResource ConsoleBg}" Foreground="{DynamicResource ConsoleFg}"
                                 BorderBrush="{DynamicResource CardBorder}" BorderThickness="1"
                                 Text="Siap menjalankan perbaikan. Pilih salah satu tombol di atas (klik Mode CLI di kanan atas untuk 11 menu teks lengkap)."/>
                    </Grid>
                </Border>
            </Grid>

            <!-- ================= TAB 3: DIAGNOSTIK & KAMUS ERROR ================= -->
            <Grid x:Name="ViewTab3" Margin="18,14,18,12" Visibility="Collapsed">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="1.15*"/>
                    <ColumnDefinition Width="14"/>
                    <ColumnDefinition Width="1*"/>
                </Grid.ColumnDefinitions>

                <!-- Kiri: Diagnostik Sistem & Port -->
                <Border Grid.Column="0" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="15,13">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>

                        <TextBlock Grid.Row="0" Text="Diagnostik Lengkap &amp; Tes Port (515 / 9100 / 631 / 445 / 135)"
                                   FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" Margin="0,0,0,10"/>

                        <Grid Grid.Row="1" Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Grid Grid.Column="0" Margin="0,0,8,0">
                                <TextBox x:Name="TxtDiagIp" Style="{StaticResource ModernTextBox}"/>
                                <TextBlock x:Name="TxtDiagIpPh" Text="IP / Host PC Server target (opsional, misal 10.100.0.204)..."
                                           IsHitTestVisible="False" Foreground="{DynamicResource TextMuted}" FontSize="12"
                                           VerticalAlignment="Center" Margin="12,0,0,0"/>
                            </Grid>
                            <Button x:Name="BtnRunDiag" Grid.Column="1" Content="Jalankan Diagnostik" Style="{StaticResource PrimaryBtn}" Padding="16,8"/>
                        </Grid>

                        <TextBox x:Name="TxtDiagOutput" Grid.Row="2" IsReadOnly="True" TextWrapping="Wrap"
                                 VerticalScrollBarVisibility="Auto" AcceptsReturn="True"
                                 FontFamily="Consolas" FontSize="11.5" Padding="12,10"
                                 Background="{DynamicResource ConsoleBg}" Foreground="{DynamicResource ConsoleFg}"
                                 BorderBrush="{DynamicResource CardBorder}" BorderThickness="1"
                                 Text="Klik 'Jalankan Diagnostik' untuk memeriksa OS, service Spooler &amp; LPDSVC (Port 515), registry printer, pemblokir AV/VPN, status BiDi/SNMP, serta tes koneksi ke IP target."/>
                    </Grid>
                </Border>

                <!-- Kanan: Kamus Kode Error Interaktif -->
                <Border Grid.Column="2" Background="{DynamicResource CardBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="1" CornerRadius="10" Padding="15,13">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>

                        <TextBlock Grid.Row="0" Text="Kamus Kode Error Printer Sharing Win 10 &amp; 11"
                                   FontSize="13.5" FontWeight="Bold" Foreground="{DynamicResource SectionTitle}" Margin="0,0,0,10"/>

                        <Grid Grid.Row="1" Margin="0,0,0,10">
                            <TextBox x:Name="TxtErrFilter" Style="{StaticResource ModernTextBox}"/>
                            <TextBlock x:Name="TxtErrFilterPh" Text="Cari kode error (misal 11b, 709, 012, bcb, 1219, status)..."
                                       IsHitTestVisible="False" Foreground="{DynamicResource TextMuted}" FontSize="12"
                                       VerticalAlignment="Center" Margin="12,0,0,0"/>
                        </Grid>

                        <DataGrid x:Name="GridErrors" Grid.Row="2" Style="{StaticResource ModernGrid}" RowHeight="NaN">
                            <DataGrid.Columns>
                                <DataGridTextColumn Header="Kode Error" Binding="{Binding Code}" Width="0.85*">
                                    <DataGridTextColumn.ElementStyle>
                                        <Style TargetType="TextBlock">
                                            <Setter Property="FontFamily" Value="Consolas"/>
                                            <Setter Property="FontWeight" Value="Bold"/>
                                            <Setter Property="Foreground" Value="{DynamicResource ErrorCodeFg}"/>
                                            <Setter Property="TextWrapping" Value="Wrap"/>
                                            <Setter Property="Padding" Value="0,6"/>
                                        </Style>
                                    </DataGridTextColumn.ElementStyle>
                                </DataGridTextColumn>
                                <DataGridTextColumn Header="Penyebab &amp; Solusi" Binding="{Binding Solution}" Width="2.15*">
                                    <DataGridTextColumn.ElementStyle>
                                        <Style TargetType="TextBlock">
                                            <Setter Property="TextWrapping" Value="Wrap"/>
                                            <Setter Property="Padding" Value="0,6"/>
                                            <Setter Property="FontSize" Value="12"/>
                                        </Style>
                                    </DataGridTextColumn.ElementStyle>
                                </DataGridTextColumn>
                            </DataGrid.Columns>
                        </DataGrid>
                    </Grid>
                </Border>
            </Grid>
        </Grid>

        <!-- 4. STATUS BAR BAWAH -->
        <Border Grid.Row="3" Background="{DynamicResource StatusBarBg}" BorderBrush="{DynamicResource CardBorder}" BorderThickness="0,1,0,0" Padding="18,7">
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
# DIALOG WPF: TAMBAH MANUAL & INSTALL DRIVER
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
                                $addedAny = $true; break
                            } catch {}
                        }
                    }
                    if (-not $addedAny) { Start-Process -FilePath 'rundll32.exe' -ArgumentList 'printui.dll,PrintUIEntry /id' -Wait }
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

# Kontrol Splash
$txtAsciiTop   = $splashWin.FindName('TxtAsciiTop')
$txtReticle    = $splashWin.FindName('TxtReticle')
$txtAsciiRed   = $splashWin.FindName('TxtAsciiRed')
$txtAsciiBlue  = $splashWin.FindName('TxtAsciiBlue')
$txtBootNet    = $splashWin.FindName('TxtBootNet')
$txtBootStep   = $splashWin.FindName('TxtBootStep')
$barSplashFill = $splashWin.FindName('BarSplashFill')
$txtSplashPct  = $splashWin.FindName('TxtSplashPct')
$btnSplashSkip = $splashWin.FindName('BtnSplashSkip')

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
$splashWin.Add_MouseLeftButtonDown({ try { $splashWin.DragMove() } catch {} })

# Kontrol Main Window
$txtNetInfo        = $mainWin.FindName('TxtNetInfo')
$btnTheme          = $mainWin.FindName('BtnTheme')
$btnOpenCli        = $mainWin.FindName('BtnOpenCli')
$btnScan           = $mainWin.FindName('BtnScan')
$tabBtnPrint       = $mainWin.FindName('TabBtnPrint')
$tabBtnRepair      = $mainWin.FindName('TabBtnRepair')
$tabBtnDiag        = $mainWin.FindName('TabBtnDiag')
$viewTab1          = $mainWin.FindName('ViewTab1')
$viewTab2          = $mainWin.FindName('ViewTab2')
$viewTab3          = $mainWin.FindName('ViewTab3')

# Tab 1
$txtPrinterSummary = $mainWin.FindName('TxtPrinterSummary')
$chkSmb            = $mainWin.FindName('ChkSmb')
$btnAddManual      = $mainWin.FindName('BtnAddManual')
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

# Tab 2
$btnRepClient      = $mainWin.FindName('BtnRepClient')
$btnRepSpooler     = $mainWin.FindName('BtnRepSpooler')
$btnRepPnp         = $mainWin.FindName('BtnRepPnp')
$btnRep1219        = $mainWin.FindName('BtnRep1219')
$btnRepRollback    = $mainWin.FindName('BtnRepRollback')
$btnRepLpd         = $mainWin.FindName('BtnRepLpd')
$btnRepServer      = $mainWin.FindName('BtnRepServer')
$btnRepOffline     = $mainWin.FindName('BtnRepOffline')
$btnRep0005        = $mainWin.FindName('BtnRep0005')
$btnRepClients     = $mainWin.FindName('BtnRepClients')
$btnCopyRepLog     = $mainWin.FindName('BtnCopyRepLog')
$btnClearRepLog    = $mainWin.FindName('BtnClearRepLog')
$txtRepairLog      = $mainWin.FindName('TxtRepairLog')

# Tab 3
$txtDiagIp         = $mainWin.FindName('TxtDiagIp')
$txtDiagIpPh       = $mainWin.FindName('TxtDiagIpPh')
$btnRunDiag        = $mainWin.FindName('BtnRunDiag')
$txtDiagOutput     = $mainWin.FindName('TxtDiagOutput')
$txtErrFilter      = $mainWin.FindName('TxtErrFilter')
$txtErrFilterPh    = $mainWin.FindName('TxtErrFilterPh')
$gridErrors        = $mainWin.FindName('GridErrors')

# Status bar
$dotStatus         = $mainWin.FindName('DotStatus')
$txtStatus         = $mainWin.FindName('TxtStatus')
$prgMain           = $mainWin.FindName('PrgMain')

# Data Kamus Error (dari sharing-printer-win1011.bat + kasus LPR/BiDi)
$script:errorDict = @(
    @{ C='0x0000011b'; S='Update PrintNightmare memblokir RPC di PC Server. Solusi: Pakai jalur LPR Port 515 (Tab 1) atau jalankan "Perbaiki PC Server" & "Aktifkan LPD Port 515" di Tab 2 pada PC Server.' },
    @{ C='0x00000709 / 0x00000bc4'; S='Khas Win 11 (22H2-24H2) memaksa RPC over TCP bukan Named Pipes. Solusi: Jalankan "Perbaiki PC Client" di Tab 2 atau pasang printer lewat Tab 1 (LPR 515 / IPP).' },
    @{ C='0x00000012 / 0x80070012'; S='Client gagal mengunduh file driver dari Server (beda 32-bit/64-bit). Solusi: Install driver lokal via "Install Driver..." di Tab 1 lalu sambungkan lewat LPR 515.' },
    @{ C='0x00000bcb / 0x0000007c'; S='Kebijakan Point and Print menolak pasang driver tanpa Admin. Solusi: Install driver lokal di Tab 1 atau klik "Buka Point & Print (0xbcb)" di Tab 2.' },
    @{ C='Collecting printer status'; S='Driver Canon/Epson menunggu baca level tinta dua arah pada port LPR/TCP satu arah. Solusi: Klik "Fix Offline / SNMP / BiDi" di Tab 2 untuk mematikan EnableBIDI.' },
    @{ C='Port 515 Mati / LPR Gagal'; S='Service LPDSVC ikut berhenti saat Spooler di-restart. Solusi: Klik "Aktifkan / Nyalakan LPD Port 515" atau "Reset Antrean Spooler + Auto-Start LPD" di Tab 2 pada PC Server.' },
    @{ C='0x000006ba'; S='RPC server unavailable: PC Server mati/sleep, Spooler mati, atau port diblokir Firewall/VPN. Solusi: Cek Tab 3 Diagnostik & jalankan "Perbaiki PC Server".' },
    @{ C='0x000006d9'; S='Service Windows Firewall (mpssvc) dinonaktifkan total. Solusi: Klik "Perbaiki PC Client" di Tab 2 untuk menyalakan kembali mpssvc otomatis.' },
    @{ C='0x0000052e'; S='Logon failure: belum simpan kredensial Server atau memasukkan PIN Windows Hello. Solusi: Pakai password akun Windows asli atau gunakan jalur LPR Port 515.' },
    @{ C='0x00000005'; S='Access is denied: izin Everyone:Print di PC Server hilang. Solusi: Klik "Buka Everyone:Print (0x05)" di Tab 2 pada PC Server.' },
    @{ C='Error 1219'; S='Konflik multi-sesi SMB ke server yang sama. Solusi: Klik "Hapus Konflik SMB (1219)" di Tab 2.' },
    @{ C='0x0000007a / 0x00000057'; S='Nama Share terlalu panjang (>31 karakter), berspasi/simbol, atau konflik driver V3/V4. Solusi: Rapikan ShareName di PC Server lewat Mode CLI Menu [10] opsi [6].' },
    @{ C='0x0000007e / 0x0000000a'; S='File DLL driver korup atau laptop ARM64 memakai driver x64. Solusi: Hapus & install ulang driver resmi (atau pakai IPP Class Driver untuk ARM64).' },
    @{ C='0x800f0247'; S='File .inf driver lama (Win7/8 atau unsigned) ditolak Win 11. Solusi: Pakai driver resmi 64-bit terbaru atau Wizard Windows Update di tombol "Install Driver...".' },
    @{ C='0x80070035 / Offline'; S='Network path not found / Offline: VPN aktif, profil Public, IP DHCP berubah, USB Suspend, atau SNMP aktif. Solusi: Cek Tab 3 Diagnostik & klik "Fix Offline / SNMP / BiDi".' }
)

function Render-ErrorDict {
    $q = $txtErrFilter.Text.Trim().ToLower()
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($e in $script:errorDict) {
        if ($q -and -not ($e.C.ToLower().Contains($q) -or $e.S.ToLower().Contains($q))) { continue }
        $r = New-Object ToolkitErrorRow
        $r.Code = $e.C
        $r.Solution = $e.S
        $rows.Add($r)
    }
    $gridErrors.ItemsSource = $rows
}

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
$script:repairPs        = $null
$script:repairHandle    = $null
$script:repairTargetBox = $null
$script:repairLabel     = ''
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
        $res['TabBarBg']         = New-SolidBrush '#0D1927'
        $res['CardBg']           = New-SolidBrush '#121F2F'
        $res['CardBorder']       = New-SolidBrush '#20354C'
        $res['InputBg']          = New-SolidBrush '#0C1622'
        $res['InputBorder']      = New-SolidBrush '#2A4461'
        $res['ConsoleBg']        = New-SolidBrush '#07101A'
        $res['ConsoleFg']        = New-SolidBrush '#D8E6F3'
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
        $res['ErrorCodeFg']      = New-SolidBrush '#FBBF24'
        $res['StatusBarBg']      = New-SolidBrush '#09111B'
        $btnTheme.Content        = 'Mode Terang'
    } else {
        $res['WindowBg']         = New-SolidBrush '#EEF2F6'
        $res['HeaderBg']         = New-SolidBrush '#1B3B5A'
        $res['HeaderBorder']     = New-SolidBrush '#15304A'
        $res['TabBarBg']         = New-SolidBrush '#FFFFFF'
        $res['CardBg']           = New-SolidBrush '#FFFFFF'
        $res['CardBorder']       = New-SolidBrush '#CBD5E1'
        $res['InputBg']          = New-SolidBrush '#FFFFFF'
        $res['InputBorder']      = New-SolidBrush '#94A3B8'
        $res['ConsoleBg']        = New-SolidBrush '#F8FAFC'
        $res['ConsoleFg']        = New-SolidBrush '#0F172A'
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
        $res['ErrorCodeFg']      = New-SolidBrush '#B45309'
        $res['StatusBarBg']      = New-SolidBrush '#FFFFFF'
        $btnTheme.Content        = 'Mode Gelap'
    }
    if ($script:allDiscovered.Count -gt 0 -or $script:installedLookup.Count -gt 0) { Render-PrinterList }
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
    foreach ($d in $script:localDrivers) { [void]$cmbDriver.Items.Add($d) }
    if ($cmbDriver.Items.Count -eq 0) {
        [void]$cmbDriver.Items.Add('(Belum ada driver printer lokal terpasang)')
        $cmbDriver.SelectedIndex = 0
        return
    }
    if ($SelectedItem) {
        $best = Find-BestLocalDriver -HintDriver $SelectedItem.RemoteDriver -ShareOrModel $SelectedItem.DisplayName -LocalDrivers $script:localDrivers
        if ($best -and $cmbDriver.Items.Contains($best)) { $cmbDriver.SelectedItem = $best; return }
        if ($SelectedItem.Mode -eq 'LAN' -and $SelectedItem.HasIPP -and $cmbDriver.Items.Contains($IPP_AUTO_LABEL)) { $cmbDriver.SelectedItem = $IPP_AUTO_LABEL; return }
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
        if ($item.IP -and -not $txtDiagIp.Text.Trim()) {
            $txtDiagIp.Text = $item.IP
        }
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
    if ($ReloadLocal -or $script:installedLookup.Count -eq 0) { Refresh-LocalState }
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

        $drvText = if ($inst) { $inst.DriverName }
                   elseif ($bestDrv) { $bestDrv }
                   elseif ($it.Mode -eq 'LAN' -and $it.HasIPP) { 'Otomatis (IPP)' }
                   elseif ($it.RemoteDriver) { "Perlu: $($it.RemoteDriver)" }
                   else { 'Belum Terpasang' }

        $statusText = if ($it.Mode -eq 'OFFLINE') { 'Terpasang (Offline)' }
                      elseif ($inst) { 'Sudah Terpasang' }
                      elseif ($bestDrv -or ($it.Mode -eq 'LAN' -and $it.HasIPP)) { 'Siap Dipakai' }
                      elseif ($it.Mode -eq 'SMB') { 'SMB (Cek Izin)' }
                      else { 'Butuh Driver' }

        $hostDisp = if ($it.Host -and $it.Host -ne '-' -and $it.Host -ne $it.IP) { "$($it.Host) ($($it.IP))" } else { $it.IP }
        $bc = Get-BadgeColors -StatusText $statusText

        $rowObj = New-Object ToolkitPrinterRow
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
    } else { $txtPrinterSummary.Text = '' }

    if ($rows.Count -eq 0) {
        $overlayEmpty.Visibility = 'Visible'
        if ($script:scanPs) {
            $txtEmptyTitle.Text = 'Sedang memindai printer di jaringan...'
            $txtEmptySub.Text   = $script:scanSync.Status
        } elseif ($combined.Count -eq 0) {
            $txtEmptyTitle.Text = 'Belum ada printer LAN/Wi-Fi (9100) atau PC LPD (515) ditemukan.'
            $txtEmptySub.Text   = 'Pastikan tersambung ke Wi-Fi kantor, matikan VPN, atau klik "+ Manual" / centang "Sertakan PC SMB".'
        } else {
            $txtEmptyTitle.Text = "Tidak ada printer cocok dengan '$($txtFilter.Text.Trim())'"
            $txtEmptySub.Text   = 'Hapus atau ubah kata kunci pencarian untuk melihat semua printer.'
        }
    } else {
        $overlayEmpty.Visibility = 'Collapsed'
        if ($selIdx -ge 0) { $gridPrinters.SelectedIndex = $selIdx } else { $gridPrinters.SelectedIndex = 0 }
    }

    $selRaw = if ($gridPrinters.SelectedItem) { $gridPrinters.SelectedItem.RawItem } else { $null }
    Refresh-DriverDropdown -SelectedItem $selRaw
    Update-ActionButtons
}

# ----------------------------------------------------------------------------
# BACKGROUND RUNNER UNTUK TAB 2 & TAB 3 (NON-BLOCKING)
# ----------------------------------------------------------------------------
$repairButtons = @($btnRepClient, $btnRepSpooler, $btnRepPnp, $btnRep1219, $btnRepRollback, $btnRepLpd, $btnRepServer, $btnRepOffline, $btnRep0005, $btnRepClients, $btnRunDiag)

$repairPollTimer = New-Object System.Windows.Threading.DispatcherTimer
$repairPollTimer.Interval = [TimeSpan]::FromMilliseconds(160)

function Start-RepairTask {
    param([string]$ActionCode, [string]$Label, [string]$Param1, $TargetTextBox)
    if ($script:repairPs) {
        [System.Windows.MessageBox]::Show($mainWin, 'Masih ada proses perbaikan/diagnostik yang berjalan. Harap tunggu sebentar.', 'Sedang Diproses', 'OK', 'Information') | Out-Null
        return
    }
    foreach ($b in $repairButtons) { $b.IsEnabled = $false }
    $prgMain.Visibility = 'Visible'
    $script:repairLabel = $Label
    $script:repairTargetBox = $TargetTextBox
    Set-MainStatus -Text "Menjalankan: $Label..." -Kind 'Info'
    $TargetTextBox.Text = "Menjalankan '$Label'...`r`nHarap tunggu beberapa detik..."

    $ps = [PowerShell]::Create()
    [void]$ps.AddScript($REPAIR_WORKER).AddArgument($ActionCode).AddArgument($Param1)
    $script:repairPs = $ps
    $script:repairHandle = $ps.BeginInvoke()
    $repairPollTimer.Start()
}

$repairPollTimer.Add_Tick({
    if (-not $script:repairPs) { $repairPollTimer.Stop(); return }
    if ($script:repairHandle.IsCompleted) {
        $repairPollTimer.Stop()
        $outText = ''
        try {
            $res = $script:repairPs.EndInvoke($script:repairHandle)
            $outText = ($res -join "`r`n")
            Set-MainStatus -Text "Selesai: $($script:repairLabel)." -Kind 'Ok'
        } catch {
            $outText = "[ERROR] $($_.Exception.Message)"
            Set-MainStatus -Text "Gagal: $($script:repairLabel)." -Kind 'Error'
        } finally {
            try { $script:repairPs.Dispose() } catch {}
            $script:repairPs = $null
            $script:repairHandle = $null
        }
        if ($script:repairTargetBox) {
            $script:repairTargetBox.Text = $outText
            $script:repairTargetBox.ScrollToEnd()
        }
        foreach ($b in $repairButtons) { $b.IsEnabled = $true }
        if (-not $script:scanPs) { $prgMain.Visibility = 'Collapsed' }
        Render-PrinterList -ReloadLocal:$true
    }
})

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
    Render-ErrorDict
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
        $txtBootNet.Text = '+ -- --=[ network: TIDAK ADA KONEKSI WI-FI / LAN AKTIF                 ]'
        $txtBootStep.Text = '+ -- --=[ status : sambungkan ke jaringan kantor terlebih dahulu       ]'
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
    if (-not $script:scanPs) { $scanPollTimer.Stop(); return }
    if ($script:scanSync.Status) {
        Set-MainStatus -Text $script:scanSync.Status -Kind 'Info'
        if ($overlayEmpty.Visibility -eq 'Visible' -and $script:mainShown) { $txtEmptySub.Text = $script:scanSync.Status }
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
        if (-not $script:repairPs) { $prgMain.Visibility = 'Collapsed' }
        $btnScan.IsEnabled  = $true
        $chkSmb.IsEnabled   = $true

        $lanCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LAN' }).Count
        $lprCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'LPR' }).Count
        $smbCnt = @($script:allDiscovered | Where-Object { $_.Mode -eq 'SMB' }).Count
        $summaryMsg = "Scan selesai: ditemukan $($script:allDiscovered.Count) printer ($lanCnt LAN/Wi-Fi, $lprCnt PC LPR 515" + $(if ($smbCnt -gt 0) { ", $smbCnt PC SMB" } else { '' }) + ').'
        Set-MainStatus -Text $summaryMsg -Kind 'Ok'
        $script:scanSync.Pct = 100
        $script:scanSync.Status = $summaryMsg

        if ($script:mainShown) { Render-PrinterList -ReloadLocal:$true }
    }
})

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

    if ($null -eq $script:scanPs -and $elapsed -ge 2.2) { Show-MainWindowNow }
})

$btnSplashSkip.Add_Click({ Show-MainWindowNow })
$splashWin.Add_KeyDown({
    param($s, $e)
    if ($e.Key -in @([System.Windows.Input.Key]::Enter, [System.Windows.Input.Key]::Space, [System.Windows.Input.Key]::Escape)) { Show-MainWindowNow }
})

# ----------------------------------------------------------------------------
# EVENT HANDLER NAVIGASI TAB & SEMUA KONTROL
# ----------------------------------------------------------------------------
$tabBtnPrint.Add_Checked({
    $viewTab1.Visibility = 'Visible'
    $viewTab2.Visibility = 'Collapsed'
    $viewTab3.Visibility = 'Collapsed'
})
$tabBtnRepair.Add_Checked({
    $viewTab1.Visibility = 'Collapsed'
    $viewTab2.Visibility = 'Visible'
    $viewTab3.Visibility = 'Collapsed'
})
$tabBtnDiag.Add_Checked({
    $viewTab1.Visibility = 'Collapsed'
    $viewTab2.Visibility = 'Collapsed'
    $viewTab3.Visibility = 'Visible'
})

$btnTheme.Add_Click({ Apply-Theme -Dark:(-not $script:isDarkMode) })
$btnScan.Add_Click({ Start-NetworkScan })

$btnOpenCli.Add_Click({
    if ($env:QP_SELF -and (Test-Path -LiteralPath $env:QP_SELF)) {
        Start-Process -FilePath 'cmd.exe' -ArgumentList ('/c ""' + $env:QP_SELF + '" --cli"')
        Set-MainStatus -Text 'Membuka Mode CLI 11 Menu di jendela Command Prompt baru...' -Kind 'Info'
    } else {
        [System.Windows.MessageBox]::Show($mainWin, 'Path file .bat tidak terdeteksi untuk mode CLI.', 'Info', 'OK', 'Information') | Out-Null
    }
})

# Tab 1 Events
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

$onDragOver = {
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) { $e.Effects = [System.Windows.DragDropEffects]::Copy }
    else { $e.Effects = [System.Windows.DragDropEffects]::None }
    $e.Handled = $true
}
$onDrop = {
    param($s, $e)
    if ($e.Data.GetDataPresent([System.Windows.DataFormats]::FileDrop)) {
        $files = $e.Data.GetData([System.Windows.DataFormats]::FileDrop)
        if ($files -and $files.Count -gt 0 -and (Test-Path -LiteralPath $files[0] -PathType Leaf)) {
            $tabBtnPrint.IsChecked = $true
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

# Tab 2 Events (Perbaikan Client, Server & LPD 515)
$btnRepClient.Add_Click({
    $ans = [System.Windows.MessageBox]::Show($mainWin, "Jalankan Perbaikan PC Client Lengkap di PC ini?`r`n(Profil Private, Firewall, Services, Fix 0x709/0xbc4/0x11b, SMB 24H2)", 'Konfirmasi Perbaikan Client', 'YesNo', 'Question')
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) { Start-RepairTask 'FIX_CLIENT' 'Perbaikan PC Client Lengkap' '' $txtRepairLog }
})
$btnRepSpooler.Add_Click({ Start-RepairTask 'RESET_SPOOLER_LPD' 'Reset Antrean Spooler + Auto-Start LPD 515' '' $txtRepairLog })
$btnRepPnp.Add_Click({
    $ans = [System.Windows.MessageBox]::Show($mainWin, "Buka kebijakan Point and Print (RestrictDriverInstallationToAdministrators = 0)?`r`nAnda bisa mengembalikannya lewat tombol Rollback setelah selesai pasang driver.", 'Konfirmasi Point & Print', 'YesNo', 'Question')
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) { Start-RepairTask 'OPEN_PNP' 'Buka Point & Print (0x00000bcb)' '' $txtRepairLog }
})
$btnRep1219.Add_Click({ Start-RepairTask 'FIX_1219' 'Hapus Konflik Sesi SMB (Error 1219)' '' $txtRepairLog })
$btnRepRollback.Add_Click({
    $ans = [System.Windows.MessageBox]::Show($mainWin, 'Yakin menghapus 4 key registry printer custom dan mengembalikannya ke default Windows?', 'Konfirmasi Rollback Registry', 'YesNo', 'Warning')
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) { Start-RepairTask 'ROLLBACK_REG' 'Rollback Registry Printer ke Default' '' $txtRepairLog }
})
$btnRepLpd.Add_Click({
    $ans = [System.Windows.MessageBox]::Show($mainWin, "Nyalakan / aktifkan Windows LPD Service (Port 515) dan buka Firewall TCP 515 di PC ini?`r`n(Jika fitur LPD belum terpasang, akan diaktifkan otomatis via Windows Features.)", 'Konfirmasi LPD Port 515', 'YesNo', 'Question')
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) { Start-RepairTask 'ENABLE_LPD_515' 'Aktifkan / Nyalakan LPD Port 515' '' $txtRepairLog }
})
$btnRepServer.Add_Click({
    $ans = [System.Windows.MessageBox]::Show($mainWin, "Jalankan Perbaikan PC Server Printer di PC ini?`r`n(Profil Private, Firewall + TCP 515, Fix 0x11b, Anti-Idle, USB Suspend Off)", 'Konfirmasi Perbaikan Server', 'YesNo', 'Question')
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) { Start-RepairTask 'FIX_SERVER' 'Perbaikan PC Server Printer' '' $txtRepairLog }
})
$btnRepOffline.Add_Click({ Start-RepairTask 'FIX_OFFLINE_BIDI' 'Perbaikan Printer Offline, SNMP & EnableBIDI' '' $txtRepairLog })
$btnRep0005.Add_Click({ Start-RepairTask 'FIX_EVERYONE_0005' 'Buka Izin Everyone:Print (0x00000005)' '' $txtRepairLog })
$btnRepClients.Add_Click({ Start-RepairTask 'CHECK_SERVER_CLIENTS' 'Cek Printer Server & Client Tersambung' '' $txtRepairLog })
$btnCopyRepLog.Add_Click({
    try { [System.Windows.Clipboard]::SetText($txtRepairLog.Text); Set-MainStatus -Text 'Log perbaikan disalin ke clipboard.' -Kind 'Ok' } catch {}
})
$btnClearRepLog.Add_Click({ $txtRepairLog.Text = '' })

# Tab 3 Events (Diagnostik & Kamus Error)
$txtDiagIp.Add_TextChanged({ $txtDiagIpPh.Visibility = if ($txtDiagIp.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' } })
$txtErrFilter.Add_TextChanged({
    $txtErrFilterPh.Visibility = if ($txtErrFilter.Text.Length -eq 0) { 'Visible' } else { 'Collapsed' }
    Render-ErrorDict
})
$btnRunDiag.Add_Click({
    Start-RepairTask 'DIAGNOSTIK' 'Diagnostik Lengkap Printer Sharing' $txtDiagIp.Text.Trim() $txtDiagOutput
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
    try { $repairPollTimer.Stop() } catch {}
    try { $splashTimer.Stop() } catch {}
    if ($script:scanPs)   { try { $script:scanPs.BeginStop($null,$null); $script:scanPs.Dispose() } catch {} }
    if ($script:repairPs) { try { $script:repairPs.BeginStop($null,$null); $script:repairPs.Dispose() } catch {} }
    $app.Shutdown()
})

$splashWin.Add_Loaded({
    $script:splashStart = [DateTime]::UtcNow
    Start-NetworkScan
    $splashTimer.Start()
})

$splashWin.Show()
[void]$app.Run()
