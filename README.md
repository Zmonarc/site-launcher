# SiteLauncher

A simple Windows PowerShell launcher for your favorite websites. Group sites into categories, open them with one click, and switch between dark and light mode.

## Features

- Organize sites into categories such as Dev, Media, or Social
- Open any site in your default browser with one click
- Add and remove sites from the app
- Site icons, downloaded automatically and cached locally
- Dark and light mode with a toggle in the header
- Your list is saved to a plain `sites.json` file

## Requirements

- Windows 10 or 11
- Windows PowerShell 5.1 (included with Windows) or PowerShell 7+
- Internet access for downloading site icons

## Installation

1. Download the project from the [Releases](../../releases) page, or clone it:
   ```powershell
   git clone https://github.com/Zmonarc/site-launcher.git
   cd site-launcher
   ```
2. Create your site list from the example:
   ```powershell
   Copy-Item sites.example.json sites.json
   ```

## Usage

Run the script in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File ".\SiteLauncher.ps1"
```

You can also right-click the script and choose **Run with PowerShell**.

### Controls

- **Click a card** to open the site.
- **Right-click a card** to remove it.
- **+ Add site** to add a new site. Enter a name, URL, and optional category.
- **Sun icon** to switch between dark and light mode.
- **Sidebar** to filter sites by category.

## Configuration

Sites are stored in `sites.json`:

```json
[
  {
    "Name": "GitHub",
    "Url": "https://github.com",
    "Category": "Dev"
  }
]
```

| Field      | Required | Description                                                   |
|------------|----------|---------------------------------------------------------------|
| `Name`     | Yes      | The label shown on the card.                                  |
| `Url`      | Yes      | The address to open. `https://` is added if you leave it out. |
| `Category` | No       | Groups the site in the sidebar. Defaults to `General`.        |

Downloaded icons are saved in the `icons/` folder. Delete that folder to download them again.

## Troubleshooting

**The script won't run.** Use the command above with `-ExecutionPolicy Bypass`, or run `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once.

**The window opens and closes right away.** Run the script from a PowerShell window instead of double-clicking it, so you can read any error message.

**Icons show as letters.** The site may block icon downloads, or you may be offline. Letter icons are a normal fallback. Delete the `icons/` folder to try again.

## Project structure

```
site-launcher/
├── SiteLauncher.ps1      # The app
├── sites.example.json    # Template for your site list
├── sites.json            # Your sites (created by you, not tracked by Git)
├── icons/                # Cached icons (not tracked by Git)
├── LICENSE
└── README.md
```

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
