<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img src="assets/logo.svg" width="320" alt="clot">
  </picture>
</p>

<p align="center">
  <strong>Stop the bleeding.</strong> A fast, opinionated formatter for <a href="https://github.com/anomalyco/blood">Blood</a>, written in Blood and shipped as a single binary.<br>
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

```sh
curl -fsSL https://raw.githubusercontent.com/mkrz/clot/main/install.sh | sh
```

[install.sh](install.sh) verifies the SHA-256 checksum and puts `clot` in `~/.local/bin`. Set `CLOT_DIR` to change the destination or `CLOT_VERSION` to pin a release.

Prebuilt binaries are published on [GitHub Releases](https://github.com/mkrz/clot/releases) for:

- **Linux x86-64** — requires an `x86-64-v3` CPU (including AVX2)
- **Linux arm64**
- **macOS Apple silicon** (`arm64`)

### Build from source

Requires [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25) and Clang 16 or newer. Run from the repository root:

```sh
blood pkg fetch
blood build --release -o target/clot
```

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

clot makes formatting choices so you don't have to argue about them:

- Targets 120 columns and indents with four spaces by default. Names, strings, comments and types never break, so a very long one can run over.
- Keeps a function's whole signature on one line up to 200 columns, so one search for `fn name` shows parameters, result, `needs` and `fails`. Longer ones move `needs` and `fails` to their own lines first, then split the parameters.
- Puts a lone `return`, `fail`, `break` or `continue` on the line of its `if` if there is no `else`, and a function, closure, arm or block with one short expression on one line. Other `if`s, loops, `match` and `quote` stay on one line if they fit and you wrote them that way.
- Gives each statement its own line and drops redundant trailing semicolons.
- Adds trailing commas when `(...)` or `[...]` break across lines; multiline `{...}` gets none, except the list of a layer (`layer Host = { A, B }`), where Blood needs the commas.
- Fills lists of numbers and other short values. If the source lays them out as a grid, the grid stays.
- Keeps a struct, an enum or a struct literal multiline when you put a newline after `{`. Without one, it stays on one line if it fits.
- Preserves blank lines between statements and declarations, collapsing runs to at most one.
- Keeps code in source order and leaves strings and comments intact (apart from stripping trailing spaces on comments).

## Made for coding agents

Agents search, read and edit code line by line, so the default style was tested with them. Claude Sonnet 5.6 worked on copies of the [public Blood repository](https://github.com/anomalyco/blood) that differ only in layout:

| Task | Compared with | Tool calls | Output tokens | Time | Cost |
| --- | --- | ---: | ---: | ---: | ---: |
| Read 120 long signatures | the authors' own layout | −32% | −11% | −8% | −20% |
| 30 everyday tasks: look up, trace, edit | the authors' own layout | no measurable difference | | | |

- **Long signatures** have at least two parameters and a `needs` or `fails` clause. This is a stress test, not everyday work: each run had to start with one search for `fn name` without context lines, so a signature that spans lines costs another read. The first row is 72 runs; every 95% interval excludes zero, and answers were as accurate (98.3% against 98.1%; an answer names every parameter and type, and a missing `mut` or `move` doesn't count as wrong).
- **Everyday tasks** left the steps to the agent. They are 120 runs with a slightly earlier version of the style, whose signatures stayed on one line only up to 160 columns.
- **Safety:** none of the 6,051 files that Blood's parser reads changes its meaning, and formatting twice changes nothing. Where a new layout could make Blood read the code differently, clot reads its own result back, and refuses the file rather than change what it means.

This is one model and one code base. The layout helps where a search has to show a whole signature; elsewhere no difference was measurable.

## Benchmarks

| Task | Another Blood formatter | clot, one core | clot, all cores |
| --- | ---: | ---: | ---: |
| Check unformatted code | 16.6 s | 1.9 s (8.8×) | 0.23 s (71×) |
| Check formatted code | 6.9 s | 2.0 s (3.4×) | 0.23 s (31×) |
| Format and write | 36.2 s | 3.3 s (11×) | 0.43 s (85×) |

Median wall time on the [public Blood repository](https://github.com/anomalyco/blood): 6,248 files, 4.35 million lines, 218 MB, on a Threadripper 1920X with 20 threads. In the second row, each formatter checks its own output. The other formatter uses one core, and in the last row part of its time goes into flushing every file to disk, which clot leaves to the operating system. Run [tools/bench.sh](tools/bench.sh) to compare clot with any formatter on your own codebase.

**Why it's fast:** clot lexes 64 bytes at a time with SIMD, uses a compact state table to accept already-formatted lines whole, and parses in a single pass into a flat list of layout steps with group widths measured upfront so the printer needs no lookahead. The printer copies unchanged runs of source bytes verbatim (and stops at the first diff under `--check`), while a worker pool distributes files across available cores.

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
| `line_ending` | `.Lf` | `.Lf` or `.Crlf` |
| `final_newline` | `true` | `true` or `false` |
| `ignore` | `[]` | List of plain double-quoted glob patterns relative to the config's directory, e.g. `["vendor/**", "*.gen.blood"]` |

- **Nearest config wins:** a config applies to its directory and everything below it. Use `--config PATH` to force one config across the whole run.
- **Root-source packages (`.clot.blood`):** if a package's root is also its source directory, Blood treats `clot.blood` as source code and `blood check` fails. Name the file `.clot.blood` there instead — `clot --init` checks `package.blood` and picks the right name automatically. (If both exist in the same directory, `clot.blood` wins.)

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
