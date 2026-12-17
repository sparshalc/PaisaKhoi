# PaisaKhoi

A macOS menu bar app for recording expenses in a few seconds, without leaving what you're doing.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/add-dark.png">
    <img src="docs/add-light.png" width="32%" alt="Adding an expense: amount, description, category and date">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/history-dark.png">
    <img src="docs/history-light.png" width="32%" alt="History: past expenses grouped by day, with search and filters">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/dashboard-dark.png">
    <img src="docs/dashboard-light.png" width="32%" alt="Dashboard: totals for today, this week and this month, with a chart and a category breakdown">
  </picture>
</p>

- **Quick add:** press ⌃⌥E in any app, type an amount, press Return.
- **History:** search by description, category or amount, and filter by category and dates.
- **Dashboard:** spending today, this week and this month, compared with the same point last time.
- **Private:** hide every amount behind `**`, and show them again with Touch ID or your Mac's password.
- **Your categories:** add, rename, recolor, reorder and delete them.
- **Your data:** one SQLite file on your Mac, in a folder you choose. No account, no network.

Requires macOS 14 or later.

## Install

```sh
git clone https://github.com/sparshalc/PaisaKhoi.git
cd PaisaKhoi
./build.sh install
```

This builds the app, copies it to `/Applications` and opens it. It needs Swift 6.2 or later, which comes with Xcode 26 or its Command Line Tools (`xcode-select --install`). Run `./build.sh run` to try it without installing.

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

Click an expense to edit or delete it. Settings, in the ⋯ menu, has the currency, opening at login, the ⌃⌥E shortcut, where expenses are stored, and categories. Right-click the icon to quit.

Changing the currency changes how amounts are shown; it doesn't convert them.

### Hide amounts

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/hidden-dark.png">
    <img src="docs/hidden-light.png" width="32%" alt="Dashboard with every amount replaced by two asterisks">
  </picture>
</p>

Choose **Hide Amounts** in the ⋯ menu to replace every amount with `**`. It takes effect at once and stays on after a restart. **Show Amounts** asks for Touch ID or your Mac's password, and so does opening an expense to edit it. You can still add expenses. Charts keep their shape but lose their scale, and search stops matching amounts.

This keeps amounts from people looking at your screen. It doesn't encrypt the expenses file, so someone who can open your files can still read them.

## Data

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/settings-dark.png">
    <img src="docs/settings-light.png" width="32%" alt="Settings: currency, shortcuts, where the expenses file is kept, and categories">
  </picture>
</p>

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

## License

[MIT](LICENSE)
