<#
.SYNOPSIS
  Builds the production image of an instrument from an application build: the application
  + the shipped USB bootloader + EEPROM defaults + fuses + lock bits, as one Atmel Studio
  "production file" (.elf) and a merged flash .hex.

.DESCRIPTION
  Replaces the manual flow (update a device over USB, read its flash back with the
  debugger, read fuses/lock bits, save a production file in Device Programming).
  The same script is used by XScopes (ATxmega32A4U) and the Oscilloscope Watch (ATxmega256A3U).

  Inputs (all from the application ELF unless given):
    flash     .text/.data of the ELF (must fit the application section; gaps are 0xFF)
              + the boot section from -Bootloader (Intel HEX), by default
              Tools\bootloader-<ELF base name>.hex. If that file does not exist the script
              prints a warning and exits 0, so a product without one still builds.
    eeprom    .eeprom of the ELF (the EEMEM defaults), padded to an even length with 0xFF
    fuses     .fuse of the ELF (FUSES in main.c). FUSEBYTE0 (JTAG user ID) and FUSEBYTE3
              (reserved) are usually not set there, so avr-libc leaves them 0x00; the
              shipped images have them at 0xFF, so a 0x00 in those two bytes becomes 0xFF.
    lock      .lock of the ELF (LOCKBITS) if it has one, else -Lock (default 0xBF:
              BLBB = 10, the application cannot SPM into the bootloader). -Lock overrides.
    signature from -Device (-Device $(avrdevice) in a post-build event)

  Outputs, next to the ELF unless -OutDir is given:
    <OutName>.elf   flash + eeprom + fuses + lock + signature (atprogram / Studio)
    <OutName>.hex   the whole flash only (what a debugger read-back gives)
  -OutName is a format string, {0} = -Name (default: the ELF base name), {1} = version
  (default "FW x.yy" from ..\Source\strings.c); the default is '{0}-merged-{1}'.

  The ELF has the layout Atmel Studio writes (5 LOAD segments, sections .text .eeprom
  .signature .lock .fuse): from the same build it is byte-identical to a production file
  made by hand from a unit updated over USB.

  Exit code is non-zero on any problem, so as a post-build event it fails the build.

  Adding a product: keep the boot section of a read-back of a shipped unit (Intel HEX) or
  of an older production .elf:
    make_production.ps1 -ExtractFrom dump.hex -Name Xminilab [-Device ...]
      -> Tools\bootloader-Xminilab.hex

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File Tools\make_production.ps1 -Elf Xprotolab\Debug\Xprotolab.elf
#>
param(
    [string]$Elf,
    [string]$Device = 'atxmega32a4u',
    [string]$Bootloader,              # default: Tools\bootloader-<ELF base name>.hex
    [string]$Version,                 # default: "FW x.yy" from Source\strings.c
    [string]$Name,                    # default: the ELF's base name
    [string]$OutName = '{0}-merged-{1}',
    [string]$OutDir,                  # default: the ELF's directory
    [int]$Lock = 0xBF,
    [string]$ExtractFrom,             # write Tools\bootloader-<Name>.hex from this image and stop
    [string]$Toolchain                # folder with avr-objcopy.exe (default: Studio 6.2/7 toolchains, PATH)
)

$ErrorActionPreference = 'Stop'

function Fail([string]$msg) {
    # "error :" makes MSBuild list it in the Error List
    [Console]::Error.WriteLine("make_production.ps1 : error : $msg")
    exit 1
}

$Devices = @{
    'atxmega32a4u'  = @{ app = 0x8000;  boot = 0x1000; ee = 0x400;  sig = @(0x1E, 0x95, 0x41) }
    'atxmega256a3u' = @{ app = 0x40000; boot = 0x2000; ee = 0x1000; sig = @(0x1E, 0x98, 0x42) }
}
$dev = $Devices[$Device.ToLower()]
if (-not $dev) { Fail "unknown -Device $Device (known: $($Devices.Keys -join ', '))" }
$AppSize   = $dev.app
$FlashSize = $dev.app + $dev.boot
$EESize    = $dev.ee
$Signature = $dev.sig

# Reads an Intel HEX file into $image (0xFF-filled, $FlashSize bytes) and returns the
# number of data bytes in [$lo, $hi). Bytes outside that window are an error.
function Read-IntelHex([string]$path, [byte[]]$image, [int]$lo, [int]$hi) {
    $base = 0; $count = 0
    foreach ($line in [IO.File]::ReadAllLines((Resolve-Path $path).Path)) {
        $line = $line.Trim()
        if ($line -eq '') { continue }
        if ($line[0] -ne ':' -or ($line.Length % 2) -ne 1) { Fail "bad Intel HEX line in ${path}: $line" }
        $rec = New-Object byte[] (($line.Length - 1) / 2)
        for ($i = 0; $i -lt $rec.Length; $i++) { $rec[$i] = [Convert]::ToByte($line.Substring(1 + 2 * $i, 2), 16) }
        $sum = 0; foreach ($b in $rec) { $sum += $b }
        if (($sum -band 0xFF) -ne 0 -or $rec.Length -ne $rec[0] + 5) { Fail "bad Intel HEX record in ${path}: $line" }
        $addr = ([int]$rec[1] -shl 8) -bor $rec[2]
        switch ($rec[3]) {
            0 {
                for ($i = 0; $i -lt $rec[0]; $i++) {
                    $a = $base + $addr + $i
                    if ($a -lt $lo -or $a -ge $hi) { Fail ("{0}: byte at 0x{1:X} is outside 0x{2:X}..0x{3:X}" -f $path, $a, $lo, ($hi - 1)) }
                    $image[$a] = $rec[4 + $i]; $count++
                }
            }
            1 { return $count }
            2 { $base = (([int]$rec[4] -shl 8) -bor $rec[5]) * 16 }
            4 { $base = (([int]$rec[4] -shl 8) -bor $rec[5]) * 65536 }
            default { }
        }
    }
    return $count
}

function New-Image { $b = New-Object byte[] $FlashSize; for ($i = 0; $i -lt $FlashSize; $i++) { $b[$i] = 0xFF }; return ,$b }

function Format-IntelHex([byte[]]$image, [int]$start, [int]$end) {
    # 16-byte records, CRLF, a segment record (type 02) at each 64 KB boundary past the
    # first one, like a Studio read-back
    $sb = New-Object Text.StringBuilder
    $seg = -1
    for ($a = $start; $a -lt $end; $a += 16) {
        $s = $a -shr 16
        if ($s -ne $seg) {
            if ($seg -ne -1 -or $s -ne 0) {
                $v = $s * 0x1000
                $sum = 2 + 2 + ($v -shr 8) + ($v -band 0xFF)
                [void]$sb.AppendFormat(':02000002{0:X4}{1:X2}', $v, ((-$sum) -band 0xFF)).Append("`r`n")
            }
            $seg = $s
        }
        $o = $a -band 0xFFFF
        $sum = 16 + ($o -shr 8) + ($o -band 0xFF)
        [void]$sb.AppendFormat(':10{0:X4}00', $o)
        for ($i = 0; $i -lt 16; $i++) { $b = $image[$a + $i]; $sum += $b; [void]$sb.Append($b.ToString('X2')) }
        [void]$sb.Append((((-$sum) -band 0xFF)).ToString('X2')).Append("`r`n")
    }
    [void]$sb.Append(":00000001FF`r`n")
    return $sb.ToString()
}

try {
    $candidates = @()
    if ($Toolchain) { $candidates += $Toolchain }
    $candidates += 'C:\Program Files (x86)\Atmel\Atmel Toolchain\AVR8 GCC\Native\3.4.1061\avr8-gnu-toolchain\bin',
                   'C:\Program Files (x86)\Atmel\Studio\7.0\toolchain\avr8\avr8-gnu-toolchain\bin'
    $objcopy = $candidates | ForEach-Object { Join-Path $_ 'avr-objcopy.exe' } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $objcopy) {
        $cmd = Get-Command avr-objcopy.exe -ErrorAction SilentlyContinue
        if (-not $cmd) { Fail "avr-objcopy.exe not found (use -Toolchain)" }
        $objcopy = $cmd.Source
    }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("mkprod_" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $tmp | Out-Null
    function Get-Section([string]$elfPath, [string[]]$sel, [string]$file) {
        $out = Join-Path $tmp $file
        & $objcopy -O binary --gap-fill 0xFF @sel $elfPath $out 2>&1 | ForEach-Object { Write-Host $_ }
        if ($LASTEXITCODE -ne 0) { Fail "avr-objcopy failed on $elfPath ($file)" }
        if (Test-Path $out) { return ,[IO.File]::ReadAllBytes($out) }
        return ,[byte[]]@()
    }

    # --- -ExtractFrom: save the boot section of an existing image ---------------------------
    if ($ExtractFrom) {
        if (-not $Name) { Fail "-ExtractFrom needs -Name (the ELF base name of the product, e.g. Xminilab)" }
        $img = New-Image
        if ([IO.Path]::GetExtension($ExtractFrom) -eq '.elf') {
            $t = Get-Section (Resolve-Path $ExtractFrom).Path @('-j', '.text') 'text.bin'
            if ($t.Length -ne $FlashSize) { Fail "$ExtractFrom .text is $($t.Length) bytes, expected $FlashSize (app + boot of $Device)" }
            [Array]::Copy($t, $img, $FlashSize)
        } else {
            [void](Read-IntelHex $ExtractFrom $img 0 $FlashSize)
        }
        if ($img[$AppSize] -eq 0xFF -and $img[$AppSize + 1] -eq 0xFF) { Fail ("$ExtractFrom has no bootloader at 0x{0:X}" -f $AppSize) }
        $dest = if ($Bootloader) { $Bootloader } else { Join-Path $PSScriptRoot "bootloader-$Name.hex" }
        [IO.File]::WriteAllText($dest, (Format-IntelHex $img $AppSize $FlashSize), [Text.Encoding]::ASCII)
        Write-Host "make_production: boot section of $ExtractFrom -> $dest"
        Remove-Item -Recurse -Force $tmp
        exit 0
    }

    if (-not $Elf) { Fail "give -Elf <application.elf> (or -ExtractFrom)" }
    $Elf = (Resolve-Path $Elf).Path
    if (-not $Name)   { $Name   = [IO.Path]::GetFileNameWithoutExtension($Elf) }
    if (-not $OutDir) { $OutDir = Split-Path $Elf }
    if (-not $Bootloader) {
        # one image per product: the ISP pin the bootloader checks can differ between boards
        $Bootloader = Join-Path $PSScriptRoot ("bootloader-{0}.hex" -f [IO.Path]::GetFileNameWithoutExtension($Elf))
        if (-not (Test-Path $Bootloader)) {
            Write-Host "make_production.ps1 : warning : no $Bootloader, production image not built"
            Remove-Item -Recurse -Force $tmp
            exit 0
        }
    }
    if (-not (Test-Path $Bootloader)) { Fail "bootloader image $Bootloader not found" }
    if (-not $Version) {
        $strings = Join-Path $PSScriptRoot '..\Source\strings.c'
        $m = Select-String -Path $strings -Pattern 'VERSION\[\]\s*PROGMEM\s*=\s*"FW\s*([0-9.]+)"' | Select-Object -First 1
        if (-not $m) { Fail "no VERSION string in $strings (use -Version)" }
        $Version = $m.Matches[0].Groups[1].Value
    }

    # --- pull sections out of the application ELF ----------------------------------------
    $app    = Get-Section $Elf @('-R', '.eeprom', '-R', '.fuse', '-R', '.lock', '-R', '.signature', '-R', '.user_signatures') 'app.bin'
    $eeprom = Get-Section $Elf @('-j', '.eeprom') 'eeprom.bin'
    $fuse   = Get-Section $Elf @('-j', '.fuse')   'fuse.bin'
    $elfLock = Get-Section $Elf @('-j', '.lock')  'lock.bin'
    Remove-Item -Recurse -Force $tmp

    if ($app.Length -eq 0)       { Fail "$Elf has no flash contents" }
    if ($app.Length -gt $AppSize) {
        Fail ("application is {0} bytes, the application section of {1} is {2}: it would overwrite the bootloader" -f $app.Length, $Device, $AppSize)
    }
    if ($fuse.Length -ne 6)      { Fail "$Elf has no 6-byte .fuse section (FUSES in main.c)" }
    if ($eeprom.Length -gt $EESize) { Fail "EEPROM image is $($eeprom.Length) bytes, $Device has $EESize" }

    # --- flash: application + bootloader ---------------------------------------------------
    $flash = New-Image
    [Array]::Copy($app, 0, $flash, 0, $app.Length)
    $bootBytes = Read-IntelHex $Bootloader $flash $AppSize $FlashSize
    if ($flash[$AppSize] -eq 0xFF -and $flash[$AppSize + 1] -eq 0xFF) { Fail ("$Bootloader has no reset vector at 0x{0:X}" -f $AppSize) }

    # --- eeprom, fuses, lock ---------------------------------------------------------------
    if ($eeprom.Length % 2) { $eeprom = [byte[]]($eeprom + [byte]0xFF) }
    if ($fuse[0] -eq 0) { $fuse[0] = 0xFF }   # FUSEBYTE0 JTAGUSERID
    if ($fuse[3] -eq 0) { $fuse[3] = 0xFF }   # FUSEBYTE3 reserved
    if ($elfLock.Length -eq 1 -and -not $PSBoundParameters.ContainsKey('Lock')) { $Lock = $elfLock[0] }
    $lockB = [byte[]]@([byte]$Lock)
    $sigB  = [byte[]]@($Signature[2], $Signature[1], $Signature[0])   # stored low byte first

    # --- write the production ELF (Atmel Studio layout) ------------------------------------
    # header, 5 program headers, 7 section headers, .shstrtab, then the section contents
    $secs = @(
        @{ name = '.text';      addr = 0x000000; data = $flash;  shflags = 6; pflags = 5; align = 2 },
        @{ name = '.eeprom';    addr = 0x810000; data = $eeprom; shflags = 3; pflags = 6; align = 1 },
        @{ name = '.signature'; addr = 0x840000; data = $sigB;   shflags = 3; pflags = 6; align = 1 },
        @{ name = '.lock';      addr = 0x830000; data = $lockB;  shflags = 3; pflags = 6; align = 1 },
        @{ name = '.fuse';      addr = 0x820000; data = $fuse;   shflags = 3; pflags = 6; align = 1 }
    )
    $shstr = New-Object System.Collections.Generic.List[byte]
    $shstr.Add(0)
    $nameOff = @{}
    foreach ($n in @('.shstrtab') + ($secs | ForEach-Object { $_.name })) {
        $nameOff[$n] = $shstr.Count
        $shstr.AddRange([Text.Encoding]::ASCII.GetBytes($n)); $shstr.Add(0)
    }
    $nSec = $secs.Count + 2
    $phOff = 52; $shOff = $phOff + 32 * $secs.Count; $strOff = $shOff + 40 * $nSec
    $off = $strOff + $shstr.Count
    foreach ($s in $secs) { $s.off = $off; $off += $s.data.Length }

    $ms = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter $ms
    $w.Write([byte[]]@(0x7F, 0x45, 0x4C, 0x46, 1, 1, 1, 3, 0, 0, 0, 0, 0, 0, 0, 0))   # ELF32 LE, OSABI GNU
    $w.Write([uint16]2); $w.Write([uint16]0x53); $w.Write([uint32]1)                  # EXEC, EM_AVR, version
    $w.Write([uint32]0); $w.Write([uint32]$phOff); $w.Write([uint32]$shOff); $w.Write([uint32]0)
    $w.Write([uint16]52); $w.Write([uint16]32); $w.Write([uint16]$secs.Count)
    $w.Write([uint16]40); $w.Write([uint16]$nSec); $w.Write([uint16]1)
    foreach ($s in $secs) {                                                            # PT_LOAD
        $w.Write([uint32]1); $w.Write([uint32]$s.off); $w.Write([uint32]$s.addr); $w.Write([uint32]$s.addr)
        $w.Write([uint32]$s.data.Length); $w.Write([uint32]$s.data.Length); $w.Write([uint32]$s.pflags); $w.Write([uint32]$s.align)
    }
    $w.Write((New-Object byte[] 40))                                                   # SHT_NULL
    $w.Write([uint32]$nameOff['.shstrtab']); $w.Write([uint32]3); $w.Write([uint32]0); $w.Write([uint32]0)
    $w.Write([uint32]$strOff); $w.Write([uint32]$shstr.Count); $w.Write([uint32]0); $w.Write([uint32]0); $w.Write([uint32]0); $w.Write([uint32]0)
    foreach ($s in $secs) {                                                            # SHT_PROGBITS
        $w.Write([uint32]$nameOff[$s.name]); $w.Write([uint32]1); $w.Write([uint32]$s.shflags); $w.Write([uint32]$s.addr)
        $w.Write([uint32]$s.off); $w.Write([uint32]$s.data.Length); $w.Write([uint32]0); $w.Write([uint32]0)
        $w.Write([uint32]$s.align); $w.Write([uint32]0)
    }
    $w.Write($shstr.ToArray())
    foreach ($s in $secs) { $w.Write([byte[]]$s.data) }
    $w.Flush()

    if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory $OutDir | Out-Null }
    $outBase = Join-Path $OutDir ($OutName -f $Name, $Version)
    [IO.File]::WriteAllBytes("$outBase.elf", $ms.ToArray())
    [IO.File]::WriteAllText("$outBase.hex", (Format-IntelHex $flash 0 $FlashSize), [Text.Encoding]::ASCII)

    Write-Host ("make_production: {0} FW {1} ({2}): application {3} bytes ({4} free), bootloader {5} bytes, EEPROM {6}" -f `
        $Name, $Version, $Device, $app.Length, ($AppSize - $app.Length), $bootBytes, $eeprom.Length)
    Write-Host ("make_production: fuses {0}  lock {1:X2}" -f (($fuse | ForEach-Object { $_.ToString('X2') }) -join ' '), $Lock)
    Write-Host "make_production: $outBase.elf"
    Write-Host "make_production: $outBase.hex"
    exit 0
}
catch {
    Fail $_.Exception.Message
}
