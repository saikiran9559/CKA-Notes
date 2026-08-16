# Vim for the exam

Every exam task ends in vim editing YAML. You do not need to be a vim
power user; you need the ~20 motions below as muscle memory, because
YAML punishes sloppy indentation and the clock punishes arrow-key
navigation.

## Setup once at exam start

Add to `~/.vimrc` (or type `:set ...` per session):

```vim
set expandtab tabstop=2 shiftwidth=2 number
```

- `expandtab` is non-negotiable: YAML forbids tab characters, and a
  single tab makes kubectl reject the file
- `number` shows line numbers, so when kubectl errors with
  `line 23: mapping values are not allowed`, `:23` jumps straight
  there

If a file already has tabs (error mentions "found a tab character"):
`:retab` converts them using your settings.

## Pasting from the docs: paste mode

The single biggest vim time-loss in the exam is pasting a manifest
from the docs and watching autoindent stagger every line. Before
pasting:

```vim
:set paste
```

paste, then `:set nopaste` (autoindent stays off for typing
otherwise). If you forgot and the paste came in skewed: `u`, set
paste, paste again; never fix a staircase by hand.

## Navigate

| Keys | Effect |
|---|---|
| `gg` / `G` | top / bottom of file |
| `:23` | go to line 23 (from kubectl error messages) |
| `/image` then `n` / `N` | search forward, next/previous hit |
| `*` | search the word under the cursor (find other uses of a label) |
| `0` / `^` / `$` | line start / first char / line end |
| `w` / `b` | next / previous word |
| `Ctrl+d` / `Ctrl+u` | half page down / up |
| `%` | jump to matching bracket (JSON-style blocks) |

## Edit YAML fast

| Keys | Effect |
|---|---|
| `yy` / `3yy` then `p` | copy line(s), paste below: clone a container or volumeMount entry |
| `dd` / `3dd` | delete line(s) |
| `o` / `O` | new line below / above, straight into insert |
| `r<char>` | replace ONE character in place, no insert mode (fix a digit or letter) |
| `s` | delete the character and enter insert mode (replace one char with several) |
| `cw` | change word (rename image, label value) |
| `ci"` | change inside quotes |
| `V` then `j/k` then `>` | select lines, indent right by one shiftwidth (`<` for left) |
| `gv` | reselect the same block (repeat indent: `gv >`) |
| `10>>` then `.` | indent 10 lines without visual mode, `.` repeats for the next level |
| `>}` | indent from cursor to the next blank line (a whole pasted block) |
| `.` | repeat last change |
| `u` / `Ctrl+r` | undo / redo: undo generously, hand-fixing is slower |
| `:%s/old/new/g` | replace everywhere (rename an app label across the manifest) |
| `ZZ` (or `:wq`) / `:q!` | save and quit / quit without saving |

The workflow that covers 90% of tasks: `/` to the right key, `cw` or
`ci"` to change it, or `yy p` + `cw` to clone-and-edit a list entry,
`V > `to fix indentation, `ZZ` out.

## Indentation reading trick

YAML errors are usually indentation. `V` a suspicious block: the
highlight makes a stray space column obvious in a way plain reading
does not. Two-space discipline everywhere; if a block came from the
docs at 4 spaces, leave it consistent rather than converting.
