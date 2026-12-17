# PaisaKhoi

A macOS menu bar app for recording expenses in a few seconds. Requires macOS 14 or later.

## Install

```sh
./build.sh install
```

This builds the app, copies it to `/Applications` and opens it. It needs Xcode or the Command Line Tools (`xcode-select --install`). Run `./build.sh run` to try it without installing.

## Use

Click the wallet icon or press ⌃⌥E anywhere, type an amount, and press Return. Description, category and date are optional: the date defaults to today, and the category to the one you last used for the same description, or else the last one you used.

| Shortcut | Action |
| --- | --- |
| ⌃⌥E | Open or close from any app |
| Return | Save |
| ⌘1 to ⌘9 | Pick a category |
| ⌘N, ⌘F, ⌘D | Add, History, Dashboard |
| ⌘, | Settings |
| Esc | Cancel an edit, or close |

Click an expense to edit or delete it. Settings has the currency, opening at login, the ⌃⌥E shortcut, where expenses are stored, and categories. Right-click the icon to quit.

Changing the currency changes how amounts are shown; it doesn't convert them.

## Data

Expenses are stored only on this Mac, in one SQLite file. It starts out at `~/Library/Application Support/PaisaKhoi/expenses.sqlite`.

To keep it somewhere else, open Settings and click **Change…** under "Expenses file":

- Pick a folder to move your expenses there. The old file goes to the Trash.
- Pick a folder that already has an `expenses.sqlite`, or pick an expenses file, to switch to it. Your current file stays where it is, and the two aren't combined.

Copy the file to back it up. If it is in a synced folder such as iCloud Drive or Dropbox, don't run the app on two Macs at once, since neither sees the other's changes until it is reopened.

## Develop

- `Sources/ExpenseCore`: storage, amount parsing, search and summaries, with no UI.
- `Sources/PaisaKhoi`: the menu bar item and SwiftUI views.
- `./build.sh test` runs the unit tests.
- Set `PAISAKHOI_DB=/path/to/test.sqlite` to run against another database.
