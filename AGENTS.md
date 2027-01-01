# Working on clot

clot is a formatter for Blood, written in Blood. `README.md` says what it does.

## Commands

| Task | Command |
| --- | --- |
| Fetch the dependencies, once | `blood pkg fetch` |
| Type-check, lint, test | `blood check && blood lint && blood test` |
| Build | `blood build --release -o target/clot` |
| Format this repo | `target/clot` |
| Compare both ways to read a line on Blood's own code | `tools/agree.sh` |
| Measure the speed on a folder of Blood code | `tools/bench.sh CLOT FOLDER` |
| Test paths, configs and permissions on Windows | `tools\test-windows.ps1 target\clot.exe` |
| Time each phase | `blood build clot.bench.main --release -o target/phases && target/phases LIST 5` |

## How it works

| File | Job |
| --- | --- |
| `lex.blood` | Bytes to tokens, 64 bytes at a time |
| `scan.blood` | State table that accepts lines that already look right |
| `grammar/` | The parser. It reads tokens once, in order, and writes layout steps |
| `layout.blood` | The layout steps and the group widths they carry |
| `print.blood` | Steps to text, as runs of unchanged source bytes |
| `format.blood` | One file, from source to result. Reads a result back if the parser found something risky |
| `access.blood` | Keeps a file's access list on Windows |
| `files.blood`, `config.blood`, `options.blood`, `report.blood`, `main.blood` | The command line |

## Rules

- A result must be stable: formatting it again changes nothing.
- A result must mean the same. Dropping a comma or `;` is only safe if `Parser.goes_on` says so.
- If source and result could read differently, set `Parser.risky`. `Formatter.settle` then checks the
  result, and refuses the file rather than change its meaning. It costs time, so keep it rare.
- `scan.blood` may only accept a line that the parser would accept and leave as it is. When you
  change the style or the grammar, run `tools/agree.sh`.
- Measure before and after a speed change.
