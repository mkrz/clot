<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
    <img src="assets/logo.svg" width="320" alt="clot">
  </picture>
</p>

<p align="center">
  A fast, opinionated formatter for <a href="https://github.com/anomalyco/blood">Blood</a>, written in Blood and shipped as a single binary.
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

The first check exits with `1`. The second exits with `0`. Set `NO_COLOR=1` for the plain output shown here.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/mkrz/clot/main/install.sh | sh
```

Or download a binary from [GitHub Releases](https://github.com/mkrz/clot/releases) for Linux x86-64 (requires x86-64-v3, including AVX2), Linux arm64, or macOS on Apple silicon.

To build from source, run this in the repository root with [Blood 0.0.25](https://github.com/anomalyco/blood/releases/tag/v0.0.25) and Clang 16 or newer.

```sh
blood pkg fetch
blood build --release -o clot
```

## Style

**Before**

```blood
pub fn pulse(beats:u64,seconds:u64)->u64{
if seconds==0{return 0;}
beats*60/seconds
}
```

**After** `clot --stdin`

```blood
pub fn pulse(beats: u64, seconds: u64) -> u64 {
    if seconds == 0 {
        return 0
    }
    beats * 60 / seconds
}
```

- By default, clot aims for 80 columns and indents with four spaces.
- Each statement gets its own line. Old trailing semicolons disappear.
- When a list breaks across lines, `(...)` and `[...]` get trailing commas. `{...}` gets none.
- Start a new line after a struct literal’s opening `{` and clot keeps it multiline, even if it would fit on one line.
- Blank lines between statements and declarations stay, up to one at a time.
- Code stays in source order. String contents and comment text stay intact, except for trailing spaces on comments.

## Speed

| Task | blood-fmt 0.1.0 | clot, one core | clot, all cores |
| --- | ---: | ---: | ---: |
| Check unformatted code | 22.7 s | 2.6 s (8.6×) | 0.44 s (51×) |
| Check formatted code | 12.2 s | 3.4 s (3.6×) | 0.47 s (26×) |
| Format and write | 63.1 s | 4.9 s (13×) | 0.62 s (101×) |

Median wall time on the [public Blood repository](https://github.com/anomalyco/blood): 6,248 files, 4.35 million lines, 218 MB, on a Threadripper 1920X with 20 threads. For the second row, each formatter checks its own output. In the last row, part of blood-fmt’s time goes into flushing every file to disk, which clot leaves to the system. Run [tools/bench.sh](tools/bench.sh) to measure your own code.

clot uses SIMD to find token starts 64 bytes at a time. The parser builds a flat list of layout instructions and measures every group in the same pass, so the printer can choose line breaks without looking ahead. A small state table lets clot keep common, correctly spaced lines whole. The printer copies unchanged runs of source bytes, and clot spreads files across all available cores.

## Usage

```text
clot [OPTIONS] [PATH...]
```

Run `clot` to format Blood files in the current directory and its subdirectories in place. Pass files or directories to narrow the scope, as in `clot src tests/example.blood`.

| Option | Effect |
| --- | --- |
| `--check` | List files that need formatting and leave them unchanged. |
| `--stdin`, `-` | Read Blood from standard input and write formatted code to standard output. |
| `--init` | Create a config with the defaults in the current directory. |
| `--config PATH` | Use this config for every file. |
| `--threads N` | Use up to `N` threads (1–512). Defaults to one per CPU. |
| `-h`, `--help` | Show help. |
| `-V`, `--version` | Show the version. |

Use `clot --stdin < src/main.blood` to preview a file. Add `--check` to get just the exit status. Standard input uses the current directory’s config unless you pass `--config`.

| Exit code | Meaning |
| --- | --- |
| `0` | Formatting succeeded or the check passed. |
| `1` | `--check` found code that needs formatting. |
| `2` | An error occurred. |

If a file fails to parse, clot reports `path:line:column` and the reason on standard error. It leaves that file unchanged, finishes formatting the others and exits with `2`.

## Configuration

Run `clot --init` to write the defaults to `clot.blood`. You can leave out any setting to keep its default.

```blood
Clot {
    line_width: 80
    indent_width: 4
    use_tabs: false
    line_ending: .Lf
    final_newline: true
    ignore: []
}
```

- `line_width` accepts 20–400 columns and `indent_width` accepts 1–8.
- `use_tabs` and `final_newline` accept `true` or `false`. Choose `.Lf` or `.Crlf` for `line_ending`.
- `ignore` takes glob patterns relative to the config’s directory, such as `["vendor/**"]`.

A config applies to its directory and everything below it. The nearest config wins.

If a package’s root is also its source directory, Blood reads `clot.blood` as code and `blood check` fails. Use `.clot.blood` there. `clot --init` picks the right name automatically.

## CI

Once clot is on `PATH`, add this step to your GitHub Actions workflow.

```yaml
- name: Check formatting
  run: clot --check
```

## Credits

[oxfmt](https://oxc.rs/docs/guide/usage/formatter) and [blood-fmt](https://github.com/uhvesta/blood-fmt) inspired clot. It shares no code with either project.

## License

[MIT](LICENSE)
