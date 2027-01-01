# Tests what only a real Windows file system shows: paths, configs, permissions and line endings.
#
#   tools\test-windows.ps1 target\clot.exe
param([Parameter(Mandatory)][string]$Clot)
$ErrorActionPreference = 'Stop'
$clot = (Resolve-Path $Clot).Path
$work = Join-Path ([IO.Path]::GetTempPath()) "clot test $([guid]::NewGuid())"
$ugly = "fn  a() {`nb()`nc()`n}`n"
$script:failed = 0

function Put($path, $text = $ugly) {
    New-Item -ItemType Directory -Force (Split-Path "$work\$path") | Out-Null
    [IO.File]::WriteAllText("$work\$path", $text)
}
function Text($path) { [IO.File]::ReadAllText("$work\$path") }
# Runs clot in a folder below $work and returns its exit code and what it printed, line by line.
function Clot($folder, [string[]]$arguments, $stdin = '') {
    $start = New-Object Diagnostics.ProcessStartInfo $clot, (($arguments | ForEach-Object { "`"$_`"" }) -join ' ')
    $start.WorkingDirectory = [IO.Path]::GetFullPath((Join-Path $work $folder))
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $start.RedirectStandardOutput = $start.RedirectStandardError = $true
    $p = [Diagnostics.Process]::Start($start)
    $p.StandardInput.Write($stdin)
    $p.StandardInput.Close()
    $out = $p.StandardOutput.ReadToEndAsync()
    $err = $p.StandardError.ReadToEndAsync()
    $p.WaitForExit()
    (@($p.ExitCode) + @(($out.Result + $err.Result).TrimEnd("`n") -split "`n")) -join '|'
}
function Same($name, $have, $want) {
    if ($have -ceq $want) { "ok    $name" } else { "WRONG $name`n  have: $have`n  want: $want"; $script:failed++ }
}
$tabs = "fn a() {`n`tb()`n`tc()`n}`n"
$spaces = "fn a() {`n    b()`n    c()`n}`n"

try {
    $needs = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($clot)) -match '(?i)vcruntime\d+\.dll'
    Same 'starts without the Visual C++ runtime' $needs $false
    Put 'above\clot.blood' "Clot { use_tabs: true }`n"
    Put 'above\in\deep\a.blood'
    Same 'config above: run' (Clot 'above\in' @()) '0|1 file clotted.'
    Same 'config above: text' (Text 'above\in\deep\a.blood') $tabs
    Same 'config above: standard input' (Clot 'above\in' '--stdin' $ugly) "0|$($tabs.TrimEnd("`n").Replace("`n", '|'))"
    foreach ($path in "$work\above\in", "$work\above\in\deep\a.blood", "$work/above/in".Replace('\', '/'), "\\?\$work\above\in") {
        Put 'above\in\deep\a.blood'
        Same "config above: run on $($path.Replace($work, '..'))" (Clot '.' $path) '0|1 file clotted.'
        Same 'config above: text' (Text 'above\in\deep\a.blood') $tabs
    }
    $share = "\\localhost\$($work[0])`$$($work.Substring(2))\above\in"
    if (Test-Path $share) {
        Put 'above\in\deep\a.blood'
        Same 'config above: run on a network share' (Clot '.' $share) '0|1 file clotted.'
        Same 'config above: text' (Text 'above\in\deep\a.blood') $tabs
    }
    Put 'below\sub\clot.blood' "Clot { use_tabs: true }`n"
    Put 'below\sub\a.blood'
    Same 'config below: run' (Clot 'below' @()) '0|1 file clotted.'
    Same 'config below: text' (Text 'below\sub\a.blood') $tabs
    Put 'bad\sub\clot.blood' "Clot { line_width: 5 }`n"
    Put 'bad\sub\a.blood'
    Same 'bad config below' (Clot 'bad' @()) '2|clot: sub\clot.blood:1: expected a number from 20 to 400'
    Same 'bad config below: text' (Text 'bad\sub\a.blood') $ugly

    [IO.Directory]::CreateDirectory("\\?\$work\dot.") | Out-Null
    [IO.File]::WriteAllText("\\?\$work\dot.\clot.blood", "Clot { use_tabs: true }`n")
    [IO.File]::WriteAllText("\\?\$work\dot.\a.blood", $ugly)
    Put 'dot\clot.blood' "Clot { indent_width: 2 }`n"
    Same 'folder whose name ends in a dot' (Clot '.' "\\?\$work\dot.") '0|1 file clotted.'
    Same 'folder whose name ends in a dot: text' ([IO.File]::ReadAllText("\\?\$work\dot.\a.blood")) $tabs

    Put 'ignore\clot.blood' "Clot { ignore: [`"vendor/**`", `"*.gen.blood`"] }`n"
    foreach ($path in 'a.blood', 'vendor\in\b.blood', 'src\c.gen.blood') { Put "ignore\$path" }
    Same 'ignored folder' (Clot 'ignore' '--check') '1|a.blood|1 file still bleeding'
    Same 'ignored folder, by whole path' (Clot '.' '--check', "$work\ignore") "1|$work\ignore\a.blood|1 file still bleeding"
    Same 'ignored file by name' (Clot 'ignore' '--check', 'vendor\in\b.blood') '2|clot: no Blood files here'
    Same 'ignored folder, two ways to write a drive' (Clot '.' '--config', "$work\ignore\clot.blood", '--check', "\\?\$work\ignore") "1|\\?\$work\ignore\a.blood|1 file still bleeding"
    Same 'folder with two separators' (Clot '.' '--check', '.\\ignore') '1|ignore\a.blood|1 file still bleeding'
    Put 'slash\clot.blood' "Clot { ignore: [`"vendor\**`"] }`n"
    Put 'slash\a.blood'
    Same 'pattern with \' (Clot 'slash' '--check') '2|clot: clot.blood:1: expected a pattern in plain quotes with `/` between folders'

    Put 'names\sub\b.blood'
    Same 'one file, six names' (Clot 'names' '--check', 'sub\b.blood', 'sub/b.blood', '.\sub\b.blood', 'SUB\B.blood', "$work\names", '.') '1|sub\b.blood|1 file still bleeding'
    New-Item -ItemType HardLink -Path "$work\names\sub\c.blood" -Target "$work\names\sub\b.blood" | Out-Null
    Same 'hard links are files of their own' (Clot 'names' '--check', 'sub\b.blood', 'sub\c.blood') '1|sub\b.blood|sub\c.blood|2 files still bleeding'
    New-Item -ItemType SymbolicLink -Path "$work\names\link.blood" -Target "$work\names\sub\b.blood" | Out-Null
    New-Item -ItemType Directory "$work\other\deep" | Out-Null
    New-Item -ItemType Junction -Path "$work\names\far" -Target "$work\other\deep" | Out-Null
    Put 'other\link.blood'
    Same 'a link to a file, by way of a folder that is a link' (Clot 'names' 'far\..\link.blood') '0|1 file clotted.'
    Same 'a link stays a link' "$((Get-Item "$work\names\link.blood").LinkType) $(Text 'names\sub\b.blood')" "SymbolicLink $spaces"
    Same 'the file beside the linked folder' (Text 'other\link.blood') $ugly
    Put 'upper\A.BLOOD'
    Same 'upper-case ending' (Clot 'upper' '--check') '1|A.BLOOD|1 file still bleeding'
    Same 'drive without a folder' (Clot 'upper' '--check', 'C:') '2|clot: C:: add a \ after the drive, like C:\src'

    Put 'access\own.blood'
    Put 'access\locked.blood'
    Put 'access\plain.blood'
    icacls "$work\access\own.blood" /grant '*S-1-1-0:R' | Out-Null
    icacls "$work\access\locked.blood" /inheritance:r /grant "$($env:USERNAME):F" | Out-Null
    $files = 'own', 'locked', 'plain'
    $before = $files | ForEach-Object { (Get-Acl "$work\access\$_.blood").Sddl }
    Same 'permissions: run' (Clot 'access' @()) '0|3 files clotted.'
    for ($i = 0; $i -lt 3; $i++) { Same "permissions: $($files[$i])" (Get-Acl "$work\access\$($files[$i]).blood").Sddl $before[$i] }
    Same 'nothing left behind' ((Get-ChildItem "$work\access" -Force).Name -join ' ') 'locked.blood own.blood plain.blood'

    Put 'crlf\a.blood' $spaces.Replace("`n", "`r`n")
    Put 'crlf\b.blood' $spaces
    Same 'each file keeps its line ending' (Clot 'crlf' '--check') '0|all files clotted.'
    Put 'crlf\a.blood' $ugly.Replace("`n", "`r`n")
    Same 'CRLF: run' (Clot 'crlf' @()) '0|1 file clotted.'
    Same 'CRLF: text' (Text 'crlf\a.blood') $spaces.Replace("`n", "`r`n")
    Same 'a first config' (Clot 'crlf' '--init') '0|wrote clot.blood'
    Same 'a first config changes nothing' (Clot 'crlf' '--check') '0|all files clotted.'
    Put 'crlf\clot.blood' "Clot { line_ending: .Lf }`n"
    Same '.Lf still means LF' (Clot 'crlf' '--check') '1|a.blood|1 file still bleeding'
} finally {
    Remove-Item -Recurse -Force "\\?\$work" -ErrorAction SilentlyContinue
}
if ($script:failed) { "$script:failed wrong"; exit 1 }
'all fine'
