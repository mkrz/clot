<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img src="assets/logo.svg" width="320" alt="clot">
  </picture>
</p>

<p align="center">
  <strong>Stop the bleeding.</strong> An opinionated formatter for <a href="https://github.com/anomalyco/blood">Blood</a>, written in Blood and shipped as a single binary.<br>
  Checks 4.35 million lines of unformatted Blood in 0.23 s on 20 threads.
</p>

```console
$ clot --check
src/lexer.blood
src/main.blood
src/parser.blood
3 files still bleeding
$ clot
3 files clotted.
$ clot --check
all files clotted.
```

The first `--check` exits with `1`; the second exits with `0`. Interactive terminals get color, drops and timings; pipes get the plain output shown above, and so does a terminal if `CI` or `NO_COLOR` is set and not empty (`CI=0` and `CI=false` count as not set).

## Install

Linux and macOS:

```sh
curl -fsSL https://raw.githubusercontent.com/mkrz/clot/main/install.sh | sh
```

[install.sh](install.sh) verifies the SHA-256 checksum and puts `clot` in `~/.local/bin`. Set `CLOT_DIR` to change the destination or `CLOT_VERSION` to pin a release.

Windows, in PowerShell (starts with the first release after 0.1.0):

```powershell
irm https://raw.githubusercontent.com/mkrz/clot/main/install.ps1 | iex
```

[install.ps1](install.ps1) verifies the checksum too, puts `clot.exe` in `%LOCALAPPDATA%\Programs\clot` and adds that folder to your `PATH`. Set `$env:CLOT_DIR` or `$env:CLOT_VERSION` as above, or `$env:CLOT_NO_PATH = '1'` to leave your `PATH` alone.

Prebuilt binaries are published on [GitHub Releases](https://github.com/mkrz/clot/releases) for:

- **Linux x86-64** — requires glibc 2.36 or newer and an `x86-64-v3` CPU (including AVX2)
- **macOS Apple silicon** (`arm64`) — requires macOS 15 or newer
- **Windows x86-64** — from the first release after 0.1.0; requires an `x86-64-v3` CPU (including AVX2). The binary isn't signed, so Windows may warn about it.

### Build from source

Requires [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25) and Clang 16 or newer. Run from the repository root:

```sh
blood pkg fetch
blood build --release -o target/clot
```

On Windows, Blood also needs `lld-link`, the MSVC C++ Build Tools and the Windows SDK.

## What it does

**Before**

```blood
pub fn triage(patient:str,systolic:u64,diastolic:u64)->Reading needs{Monitor}fails{NoPulse,Unplugged}{
let bpm=Monitor.pulse(patient)?;
if bpm==0{fail NoPulse{patient};}
let stable=bpm>=50&&bpm<=110&&systolic<140&&diastolic<90;
Reading{
bpm,stable,
}
}
```

**After** (`clot --stdin`)

```blood
pub fn triage(patient: str, systolic: u64, diastolic: u64) -> Reading needs { Monitor } fails { NoPulse, Unplugged } {
    let bpm = Monitor.pulse(patient)?
    if bpm == 0 { fail NoPulse { patient } }
    let stable = bpm >= 50 && bpm <= 110 && systolic < 140 && diastolic < 90
    Reading {
        bpm
        stable
    }
}
```

The style:

- Targets 120 columns and indents with four spaces by default. Names, strings, comments and types never break, so a very long one can run over.
- Keeps a function's whole signature on one line up to 200 columns, with `needs` and `fails`. Longer ones move `needs` and `fails` to their own lines first, then split the parameters.
- Puts a lone `return`, `fail`, `break` or `continue` on the line of its `if` if there is no `else`, and a function, closure, arm or block with one short expression on one line. Other `if`s, loops, `match` and `quote` stay on one line if they fit and you wrote them that way.
- Gives each statement its own line and drops redundant trailing semicolons.
- Adds trailing commas when `(...)` or `[...]` break across lines; multiline `{...}` gets none, except the list of a layer (`layer Host = { A, B }`), where Blood needs the commas.
- Fills lists of numbers and other short values. If the source lays them out as a grid, the grid stays.
- Keeps a struct, an enum or a struct literal multiline when you put a newline after `{`. Without one, it stays on one line if it fits.
- Preserves blank lines between statements and declarations, collapsing runs to at most one.
- Keeps code in source order and leaves strings and comments intact (apart from stripping trailing spaces on comments).

## Tests

Blood's own parser compared the syntax trees before and after formatting. Every result was formatted a second time to see whether it changes.

| Input | Result |
| --- | --- |
| 6,051 files of the [public Blood repository](https://github.com/anomalyco/blood) at six line widths | 0 trees changed, 0 files changed by a second run, 0 refused |
| 133,740 random valid programs | 0 trees changed, 0 changed by a second run, 5 refused |
| 6.7 million generated combinations of expressions, comments and line breaks, not all of them valid Blood | 0 trees changed, 0 changed by a second run |

The Blood repository has 197 more `.blood` files, which its parser doesn't read on their own, so their trees weren't compared. If clot can't lay out a file without a change to its meaning, it reports the file and leaves it as it is.

[tools/agree.sh](tools/agree.sh) formats Blood's repository twice, with and without the shortcut for lines that already look right, and compares the results.

## Benchmarks

| Task | One core | All cores |
| --- | ---: | ---: |
| Check unformatted code | 1.9 s | 0.23 s |
| Check formatted code | 2.0 s | 0.23 s |
| Format and write | 3.3 s | 0.43 s |

Median wall time on the [public Blood repository](https://github.com/anomalyco/blood): 6,248 files, 4.35 million lines, 218 MB, on a Threadripper 1920X with 20 threads. Run [tools/bench.sh](tools/bench.sh) to measure clot on your own codebase.

On Windows 11 (a virtual machine on the same processor, 8 threads), the same repository takes 1.1 s to check and 16 s to format and write, where creating and renaming 6,006 files sets the pace. The first check after a fresh checkout took 18 to 21 s: Microsoft Defender scans every new file when a program first opens it. Its own performance recording counted 159 s of scans of `.blood` files, spread over the 8 threads.

**How it works:** clot lexes 64 bytes at a time with SIMD and parses in one pass into a flat list of layout steps. A state table accepts lines that already look right. The printer copies unchanged runs of source bytes and, under `--check`, stops at the first difference. Files are spread over all cores.

## Usage

```text
clot [OPTIONS] [PATH...]
```

Run `clot` with no paths to format every `.blood` file in the current directory and below in place. Pass files or directories to narrow the scope, as in `clot src tests/example.blood`.

When walking directories, clot skips hidden files and directories (such as `.git` and `.blood`) and respects `.gitignore`. Explicit file paths must end in `.blood`. Modified files are swapped in atomically, preserving permissions and symlinks.

### Options

| Option | Effect |
| --- | --- |
| `--check` | Check files without modifying them; list unformatted files and exit with `1` if any need formatting. |
| `--stdin`, `-` | Read Blood from standard input and write formatted code to standard output. |
| `--init` | Write a default config file in the current directory (fails if one already exists). |
| `--config PATH` | Use this config file for every file in the run. |
| `--threads N` | Use up to `N` worker threads (`1`–`512`). Defaults to one per CPU. |
| `-h`, `--help` | Show help and exit. |
| `-V`, `--version` | Show the version and exit. |

`--config=PATH` and `--threads=N` are also accepted, and `--` stops option parsing so paths starting with `-` can follow.

To preview formatting or check standard input without touching disk:

```sh
clot --stdin < src/main.blood
clot --stdin --check < src/main.blood
```

Standard input uses the nearest config from the current directory upward unless you pass `--config`.

### Exit codes

| Code | Meaning |
| --- | --- |
| `0` | All files are formatted (or `--check` passed). |
| `1` | `--check` found code that needs formatting. |
| `2` | Something went wrong (bad CLI arguments, invalid config, unreadable path, no `.blood` files found, or a parse error). |

If a file fails to parse, clot prints `path:line:column: reason` to standard error (or `<stdin>:line:column: reason` for standard input), leaves that file untouched, finishes the rest of the files and exits with `2`. If a config file is invalid, clot reports the error and exits with `2` without modifying any files.

## Configuration

Generate a starter config with `clot --init`:

```blood
Clot {
    line_width: 120
    signature_width: 200
    indent_width: 4
    use_tabs: false
    line_ending: .Lf
    final_newline: true
    ignore: []
}
```

Any omitted setting keeps its default:

| Setting | Default | Accepted values |
| --- | --- | --- |
| `line_width` | `120` | `20`–`400` columns |
| `signature_width` | `200` | `20`–`400` columns; a value below `line_width` counts as `line_width` |
| `indent_width` | `4` | `1`–`8` |
| `use_tabs` | `false` | `true` or `false` |
| `line_ending` | `.Lf`, on Windows `.Auto` | `.Lf`, `.Crlf` or `.Auto`, which keeps the line ending a file has (its first line break outside strings counts) |
| `final_newline` | `true` | `true` or `false` |
| `ignore` | `[]` | List of plain double-quoted glob patterns relative to the config's directory, with `/` between folders on every system, e.g. `["vendor/**", "*.gen.blood"]` |

- **Nearest config wins:** a config applies to its directory and everything below it. Use `--config PATH` to force one config across the whole run.
- **Root-source packages (`.clot.blood`):** if a package's root is also its source directory, Blood treats `clot.blood` as source code and `blood check` fails. Name the file `.clot.blood` there instead — `clot --init` checks `package.blood` and picks the right name automatically. (If both exist in the same directory, `clot.blood` wins.)

### Line endings on Windows

Git for Windows checks files out with CRLF by default and turns them back into LF for the commit. So without a config, clot keeps the line ending each file has there, and `clot --init` writes `.Auto`. Everywhere else the default turns CRLF into LF. To get LF on every system, set `line_ending: .Lf` and add this line to `.gitattributes`:

```text
*.blood text eol=lf
```

## CI

Once `clot` is on `PATH`, add a formatting check to GitHub Actions (`CI=true` selects plain output automatically):

```yaml
- name: Check formatting
  run: clot --check
```

## Credits

clot takes inspiration from [oxfmt](https://oxc.rs/docs/guide/usage/formatter). It shares no code with it.

## License

[MIT](LICENSE)
