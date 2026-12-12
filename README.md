# site-launcher

A Windows PowerShell launcher for your favorite websites. Organize sites into categories, open them with one click, and choose between a modern GUI or a console menu.

## Features

- **GUI version** with a dark theme, a light/dark mode toggle, site icons, and a loading progress bar
- **Console version** with a block-letter banner that runs in any PowerShell window
- **Categories** to group sites (Dev, Media, and so on)
- **Add, remove, and open** sites from the interface
- **Automatic favicons**, downloaded once and cached locally
- Your list is saved to a simple `sites.json` file

## Screenshots

*Add screenshots here, for example `docs/gui.png` and `docs/console.png`.*

## Requirements

- Windows 10 or 11
- Windows PowerShell 5.1 (included with Windows) or PowerShell 7+
- Internet access, for downloading site icons

## Installation

1. Clone or download this repository.
2. Copy `sites.example.json` to `sites.json`:
   ```powershell
   Copy-Item sites.example.json sites.json
   ```
3. Run one of the scripts.

## Usage

### GUI version

```powershell
powershell -ExecutionPolicy Bypass -File ".\SiteLauncherGUI.ps1"
```

- Click a card to open the site in your browser.
- Right-click a card to remove it.
- Click **+ Add site** to add a new site.
- Use the sun icon to switch between dark and light mode.
- Use the sidebar to filter by category.

### Console version

```powershell
powershell -ExecutionPolicy Bypass -File ".\SiteLauncherConsole.ps1"
```

Type a number to open a site, `A` to add, `R` to remove, `C` to filter by category, and `Q` to quit.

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

- `Name`: the label shown on the card or menu.
- `Url`: the address to open. `https://` is added automatically if you leave it out.
- `Category`: optional. Defaults to `General`.

Downloaded icons are saved in the `icons/` folder. Delete that folder to re-download them.

## Project structure

```
site-launcher/
├── SiteLauncherGUI.ps1      # Windows Forms GUI version
├── SiteLauncherConsole.ps1  # Console menu version
├── sites.example.json       # Template for your site list
├── sites.json               # Your sites (created on first run, not tracked)
├── icons/                   # Cached favicons (not tracked)
├── LICENSE
└── README.md
```

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
