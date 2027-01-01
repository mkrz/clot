# Installs clot on Windows: downloads the binary, checks it and puts it into a folder on your PATH.
#
#   irm https://raw.githubusercontent.com/mkrz/clot/main/install.ps1 | iex
#
#   $env:CLOT_VERSION = '0.2.0'    install this version instead of the latest one
#   $env:CLOT_DIR = 'D:\tools'     install here instead of %LOCALAPPDATA%\Programs\clot
#   $env:CLOT_NO_PATH = '1'        leave your PATH alone

# A block of its own, so nothing leaks into the shell that runs this. It never calls `exit`, which
# would close that shell.
& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $cpu = Add-Type -PassThru -Namespace ClotInstall -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint feature);'
    if (-not [Environment]::Is64BitOperatingSystem -or -not $cpu::IsProcessorFeaturePresent(40)) {
        throw "clot: the binary needs a 64-bit x86 CPU with AVX2; build clot from source instead"
    }

    $base = 'https://github.com/mkrz/clot/releases/latest/download'
    if ($env:CLOT_VERSION) { $base = "https://github.com/mkrz/clot/releases/download/v$($env:CLOT_VERSION -replace '^v')" }
    $dir = if ($env:CLOT_DIR) { $env:CLOT_DIR } else { Join-Path $env:LOCALAPPDATA 'Programs\clot' }
    $dir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($dir).TrimEnd('\')
    $archive = 'clot-windows-x86_64.zip'
    $work = Join-Path ([IO.Path]::GetTempPath()) "clot-$([guid]::NewGuid())"
    New-Item -ItemType Directory $work | Out-Null
    try {
        foreach ($name in $archive, 'SHA256SUMS.txt') {
            try { Invoke-WebRequest -UseBasicParsing "$base/$name" -OutFile "$work\$name" }
            catch { throw "clot: can't download $base/$name ($($_.Exception.Message))" }
        }
        $line = Get-Content "$work\SHA256SUMS.txt" | Where-Object { ($_ -split '\s+', 2)[1] -eq $archive }
        if (-not $line) { throw "clot: there is no checksum for $archive" }
        if ((Get-FileHash -Algorithm SHA256 "$work\$archive").Hash -ne ($line -split '\s+')[0]) {
            throw "clot: the checksum of $archive is wrong"
        }
        Expand-Archive "$work\$archive" "$work\new"
        $version = & "$work\new\clot.exe" --version
        if ($version -notmatch '^clot \d') { throw "clot: the downloaded clot doesn't run on this system" }

        # Windows can rename a program that is running, but not replace it.
        New-Item -ItemType Directory -Force $dir | Out-Null
        $exe = "$dir\clot.exe"
        # What an earlier run couldn't delete, as clot was still running.
        Get-ChildItem $dir -File | Where-Object Name -match '^clot\.exe\.old-[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' | Remove-Item -ErrorAction SilentlyContinue
        $old = "$exe.old-$([guid]::NewGuid())"
        $had = Test-Path -LiteralPath $exe -PathType Leaf
        if ($had) { Move-Item -LiteralPath $exe $old }
        try { Copy-Item "$work\new\clot.exe" $exe }
        catch {
            if ($had) { Move-Item -LiteralPath $old $exe -Force }
            throw
        }
        if ($had) { Remove-Item -LiteralPath $old -ErrorAction SilentlyContinue }
        "installed $version to $exe"
    } finally {
        Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
    }

    $listed = { param($path) @($path -split ';' | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_).Trim().TrimEnd('\') }) -contains $dir }
    if (-not $env:CLOT_NO_PATH) {
        # Straight from the registry, so entries like %USERPROFILE%\bin stay as they are.
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
        $path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
        if (-not (& $listed $path)) {
            $key.SetValue('Path', (@($path.TrimEnd(';'), $dir) -ne '' -join ';'), 'ExpandString')
            # .NET tells running programs to read the PATH again, even to remove a variable nobody has.
            [Environment]::SetEnvironmentVariable("CLOT_$([guid]::NewGuid())", $null, 'User')
            "added $dir to your PATH; programs that are already open see it after a restart"
        }
        $key.Close()
        if (-not (& $listed $env:Path)) { $env:Path = "$env:Path;$dir" }
    } elseif (-not (& $listed $env:Path)) {
        "add it to your PATH: $dir"
    }
}
