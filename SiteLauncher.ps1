#requires -Version 5.1
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12

$configPath = Join-Path $PSScriptRoot 'sites.json'
$iconDir    = Join-Path $PSScriptRoot 'icons'
if (-not (Test-Path $iconDir)) { New-Item -ItemType Directory -Path $iconDir | Out-Null }

# ---------- Theme ----------
function New-Rgb($r, $g, $b) { [System.Drawing.Color]::FromArgb($r, $g, $b) }

$colAccent  = New-Rgb 99 102 241
$colAccentH = New-Rgb 129 132 255

$palettes = @{
    Dark = @{
        Bg      = New-Rgb 18 18 22
        Side    = New-Rgb 26 26 32
        Card    = New-Rgb 36 36 44
        CardHov = New-Rgb 48 48 60
        Text    = New-Rgb 236 236 242
        Muted   = New-Rgb 139 139 156
        Border  = New-Rgb 58 58 70
    }
    Light = @{
        Bg      = New-Rgb 243 243 247
        Side    = New-Rgb 255 255 255
        Card    = New-Rgb 255 255 255
        CardHov = New-Rgb 232 232 244
        Text    = New-Rgb 28 28 36
        Muted   = New-Rgb 105 105 120
        Border  = New-Rgb 214 214 226
    }
}

function Set-Palette($mode) {
    $p = $palettes[$mode]
    $script:colBg      = $p.Bg
    $script:colSide    = $p.Side
    $script:colCard    = $p.Card
    $script:colCardHov = $p.CardHov
    $script:colText    = $p.Text
    $script:colMuted   = $p.Muted
    $script:colBorder  = $p.Border
    $script:brushText  = New-Object System.Drawing.SolidBrush $script:colText
    $script:brushMuted = New-Object System.Drawing.SolidBrush $script:colMuted
}

$script:isDark = $true
Set-Palette 'Dark'

$fontTitle  = New-Object System.Drawing.Font('Segoe UI Semibold', 16)
$fontHead   = New-Object System.Drawing.Font('Segoe UI Semibold', 11)
$fontBody   = New-Object System.Drawing.Font('Segoe UI', 10)
$fontSmall  = New-Object System.Drawing.Font('Segoe UI', 8.5)
$fontLetter = New-Object System.Drawing.Font('Segoe UI Semibold', 26)
$brushWhite = [System.Drawing.Brushes]::White

# ---------- Data ----------
function Load-Sites {
    if (Test-Path $configPath) {
        try {
            $parsed = Get-Content $configPath -Raw | ConvertFrom-Json
            return @($parsed | Where-Object { $_ })
        } catch { return @() }
    }
    return @(
        [pscustomobject]@{ Name = 'YouTube'; Url = 'https://www.youtube.com'; Category = 'Media' },
        [pscustomobject]@{ Name = 'GitHub';  Url = 'https://github.com';      Category = 'Dev' }
    )
}

function Save-Sites {
    ConvertTo-Json -InputObject @($sites) -Depth 3 | Set-Content -Path $configPath -Encoding UTF8
}

function Get-SiteHost($url) {
    try { ([System.Uri]$url).Host } catch { $null }
}

# ---------- Icons ----------
function Make-LetterIcon($name) {
    $bmp = New-Object System.Drawing.Bitmap 64, 64
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $g.Clear([System.Drawing.Color]::Transparent)
    $accentBrush = New-Object System.Drawing.SolidBrush $colAccent
    $g.FillEllipse($accentBrush, 0, 0, 63, 63)
    $letter = if ($name) { $name.Substring(0, 1).ToUpper() } else { '?' }
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $rect = New-Object System.Drawing.RectangleF 0, 0, 64, 64
    $g.DrawString($letter, $fontLetter, $brushWhite, $rect, $sf)
    $g.Dispose()
    return $bmp
}

function Get-SiteIcon($url, $name) {
    $hostName = Get-SiteHost $url
    if ($hostName) {
        $file = Join-Path $iconDir (($hostName -replace '[^a-zA-Z0-9\.\-]', '_') + '.png')
        if (-not (Test-Path $file)) {
            $sources = @(
                "https://www.google.com/s2/favicons?domain=$hostName&sz=64",
                "https://$hostName/favicon.ico"
            )
            foreach ($src in $sources) {
                try {
                    Invoke-WebRequest -Uri $src -OutFile $file -UseBasicParsing -TimeoutSec 10
                    if ((Test-Path $file) -and (Get-Item $file).Length -gt 0) { break }
                } catch { }
            }
        }
        if (Test-Path $file) {
            try {
                $img = [System.Drawing.Image]::FromFile($file)
                $bmp = New-Object System.Drawing.Bitmap($img)
                $img.Dispose()
                return $bmp
            } catch {
                Remove-Item $file -ErrorAction SilentlyContinue
            }
        }
    }
    return Make-LetterIcon $name
}

$iconCache = @{}
function Get-CachedIcon($url, $name) {
    $key = Get-SiteHost $url
    if (-not $key) { $key = $name }
    if (-not $iconCache.ContainsKey($key)) { $iconCache[$key] = Get-SiteIcon $url $name }
    return $iconCache[$key]
}

# ---------- Drawing helpers ----------
function New-RoundPath($x, $y, $w, $h, $r) {
    $d = $r * 2
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc(($x + $w - $d), $y, $d, $d, 270, 90)
    $p.AddArc(($x + $w - $d), ($y + $h - $d), $d, $d, 0, 90)
    $p.AddArc($x, ($y + $h - $d), $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function Set-DoubleBuffer($ctrl) {
    $flags = [System.Reflection.BindingFlags]::NonPublic -bor [System.Reflection.BindingFlags]::Instance
    $ctrl.GetType().GetProperty('DoubleBuffered', $flags).SetValue($ctrl, $true, $null)
}

# Draws a sun with its left half filled (light/dark toggle icon)
function Draw-ThemeIcon($g, $color) {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $cx = 18; $cy = 18; $r = 7
    $brush = New-Object System.Drawing.SolidBrush $color
    $pen   = New-Object System.Drawing.Pen $color, 1.8

    $g.FillPie($brush, ($cx - $r), ($cy - $r), (2 * $r), (2 * $r), 90, 180)
    $g.DrawEllipse($pen, ($cx - $r), ($cy - $r), (2 * $r), (2 * $r))

    $pen.Width = 2
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
    for ($i = 0; $i -lt 8; $i++) {
        $a  = $i * 45 * [Math]::PI / 180
        $x1 = $cx + [Math]::Cos($a) * 10.5
        $y1 = $cy + [Math]::Sin($a) * 10.5
        $x2 = $cx + [Math]::Cos($a) * 13.5
        $y2 = $cy + [Math]::Sin($a) * 13.5
        $g.DrawLine($pen, [single]$x1, [single]$y1, [single]$x2, [single]$y2)
    }
    $brush.Dispose(); $pen.Dispose()
}

$cardPaint = {
    param($sender, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

    $t = $sender.Tag
    $w = $sender.Width - 1
    $h = $sender.Height - 1
    $path = New-RoundPath 0 0 $w $h 14

    $fillColor   = if ($t.Hover) { $colCardHov } else { $colCard }
    $borderColor = if ($t.Hover) { $colAccent } else { $colBorder }
    $fill = New-Object System.Drawing.SolidBrush $fillColor
    $pen  = New-Object System.Drawing.Pen $borderColor
    $g.FillPath($fill, $path)
    $g.DrawPath($pen, $path)

    if ($t.Icon) { $g.DrawImage($t.Icon, 18, 20, 40, 40) }

    $sf = New-Object System.Drawing.StringFormat
    $sf.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
    $sf.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap

    $rectName = New-Object System.Drawing.RectangleF 72, 18, ($w - 80), 24
    $g.DrawString($t.Site.Name, $fontHead, $brushText, $rectName, $sf)

    $rectDomain = New-Object System.Drawing.RectangleF 72, 42, ($w - 80), 20
    $g.DrawString($t.Domain, $fontSmall, $brushMuted, $rectDomain, $sf)

    $fill.Dispose(); $pen.Dispose(); $path.Dispose(); $sf.Dispose()
}

function New-Card($site) {
    $domain = (Get-SiteHost $site.Url) -replace '^www\.', ''

    $card = New-Object System.Windows.Forms.Panel
    $card.Size = New-Object System.Drawing.Size(220, 80)
    $card.Margin = New-Object System.Windows.Forms.Padding(8)
    $card.BackColor = $colBg
    $card.Cursor = [System.Windows.Forms.Cursors]::Hand
    $card.Tag = [pscustomobject]@{
        Site   = $site
        Domain = if ($domain) { $domain } else { '' }
        Icon   = Get-CachedIcon $site.Url $site.Name
        Hover  = $false
    }
    Set-DoubleBuffer $card
    $card.Add_Paint($cardPaint)

    $card.Add_MouseEnter({ param($sender, $e) $sender.Tag.Hover = $true;  $sender.Invalidate() })
    $card.Add_MouseLeave({ param($sender, $e) $sender.Tag.Hover = $false; $sender.Invalidate() })
    $card.Add_MouseUp({
        param($sender, $e)
        if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
            Start-Process $sender.Tag.Site.Url
        }
    })

    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $menu.BackColor = $colCard
    $menu.ForeColor = $colText
    $remove = $menu.Items.Add('Remove site')
    $remove.Tag = $site
    $remove.Add_Click({
        param($sender, $e)
        [void]$sites.Remove($sender.Tag)
        Save-Sites
        Refresh-All
    })
    $card.ContextMenuStrip = $menu

    return $card
}

# ---------- Add dialog ----------
function Show-AddDialog {
    $dlg = New-Object System.Windows.Forms.Form
    $dlg.Text = 'Add site'
    $dlg.Size = New-Object System.Drawing.Size(420, 300)
    $dlg.StartPosition = 'CenterParent'
    $dlg.FormBorderStyle = 'FixedDialog'
    $dlg.MaximizeBox = $false
    $dlg.MinimizeBox = $false
    $dlg.BackColor = $colSide
    $dlg.ForeColor = $colText
    $dlg.Font = $fontBody

    $y = 16
    $fields = @{}
    foreach ($label in @('Name', 'URL', 'Category (optional)')) {
        $lbl = New-Object System.Windows.Forms.Label
        $lbl.Text = $label
        $lbl.Font = $fontSmall
        $lbl.ForeColor = $colMuted
        $lbl.Location = New-Object System.Drawing.Point(20, $y)
        $lbl.AutoSize = $true

        $tb = New-Object System.Windows.Forms.TextBox
        $tb.Location = New-Object System.Drawing.Point(20, ($y + 20))
        $tb.Size = New-Object System.Drawing.Size(360, 26)
        $tb.BackColor = $colCard
        $tb.ForeColor = $colText
        $tb.BorderStyle = 'FixedSingle'

        $dlg.Controls.Add($lbl)
        $dlg.Controls.Add($tb)
        $fields[$label] = $tb
        $y += 62
    }

    $ok = New-Object System.Windows.Forms.Button
    $ok.Text = 'Add'
    $ok.Location = New-Object System.Drawing.Point(200, 210)
    $ok.Size = New-Object System.Drawing.Size(90, 32)
    $ok.FlatStyle = 'Flat'
    $ok.FlatAppearance.BorderSize = 0
    $ok.BackColor = $colAccent
    $ok.ForeColor = [System.Drawing.Color]::White
    $ok.Add_Click({
        if (-not $fields['Name'].Text.Trim() -or -not $fields['URL'].Text.Trim()) {
            [System.Windows.Forms.MessageBox]::Show('Name and URL are required.', 'Missing info') | Out-Null
            return
        }
        $dlg.DialogResult = [System.Windows.Forms.DialogResult]::OK
    })

    $cancel = New-Object System.Windows.Forms.Button
    $cancel.Text = 'Cancel'
    $cancel.Location = New-Object System.Drawing.Point(300, 210)
    $cancel.Size = New-Object System.Drawing.Size(90, 32)
    $cancel.FlatStyle = 'Flat'
    $cancel.FlatAppearance.BorderSize = 0
    $cancel.BackColor = $colCard
    $cancel.ForeColor = $colText
    $cancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel

    $dlg.Controls.Add($ok)
    $dlg.Controls.Add($cancel)
    $dlg.AcceptButton = $ok
    $dlg.CancelButton = $cancel

    $result = $dlg.ShowDialog()
    $output = $null
    if ($result -eq [System.Windows.Forms.DialogResult]::OK) {
        $url = $fields['URL'].Text.Trim()
        if ($url -notmatch '^https?://') { $url = 'https://' + $url }
        $cat = $fields['Category (optional)'].Text.Trim()
        if (-not $cat) { $cat = 'General' }
        $output = [pscustomobject]@{
            Name     = $fields['Name'].Text.Trim()
            Url      = $url
            Category = $cat
        }
    }
    $dlg.Dispose()
    return $output
}

# ---------- Main window ----------
$sites = [System.Collections.ArrayList]@(Load-Sites)
if (-not (Test-Path $configPath)) { Save-Sites }
$script:currentCat = 'All'

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Site Launcher'
$form.Size = New-Object System.Drawing.Size(980, 640)
$form.MinimumSize = New-Object System.Drawing.Size(800, 500)
$form.StartPosition = 'CenterScreen'
$form.BackColor = $colBg
$form.ForeColor = $colText
$form.Font = $fontBody

# Sidebar
$sidebar = New-Object System.Windows.Forms.Panel
$sidebar.Dock = 'Left'
$sidebar.Width = 210
$sidebar.BackColor = $colSide

$logo = New-Object System.Windows.Forms.Label
$logo.Text = 'Site Launcher'
$logo.Font = $fontTitle
$logo.ForeColor = $colText
$logo.Location = New-Object System.Drawing.Point(20, 22)
$logo.AutoSize = $true

$catHeader = New-Object System.Windows.Forms.Label
$catHeader.Text = 'CATEGORIES'
$catHeader.Font = $fontSmall
$catHeader.ForeColor = $colMuted
$catHeader.Location = New-Object System.Drawing.Point(22, 78)
$catHeader.AutoSize = $true

$navFlow = New-Object System.Windows.Forms.FlowLayoutPanel
$navFlow.Location = New-Object System.Drawing.Point(0, 100)
$navFlow.Size = New-Object System.Drawing.Size(210, 480)
$navFlow.Anchor = 'Top, Bottom, Left'
$navFlow.FlowDirection = 'TopDown'
$navFlow.WrapContents = $false
$navFlow.BackColor = $colSide
$navFlow.Padding = New-Object System.Windows.Forms.Padding(0, 4, 0, 0)

$sidebar.Controls.Add($logo)
$sidebar.Controls.Add($catHeader)
$sidebar.Controls.Add($navFlow)

# Header
$header = New-Object System.Windows.Forms.Panel
$header.Dock = 'Top'
$header.Height = 76
$header.BackColor = $colBg

$titleLbl = New-Object System.Windows.Forms.Label
$titleLbl.Font = $fontHead
$titleLbl.ForeColor = $colText
$titleLbl.Location = New-Object System.Drawing.Point(28, 14)
$titleLbl.AutoSize = $true

$countLbl = New-Object System.Windows.Forms.Label
$countLbl.Font = $fontSmall
$countLbl.ForeColor = $colMuted
$countLbl.Location = New-Object System.Drawing.Point(30, 42)
$countLbl.AutoSize = $true

$addBtn = New-Object System.Windows.Forms.Button
$addBtn.Text = '+  Add site'
$addBtn.Font = $fontBody
$addBtn.Size = New-Object System.Drawing.Size(130, 36)
$addBtn.FlatStyle = 'Flat'
$addBtn.FlatAppearance.BorderSize = 0
$addBtn.BackColor = $colAccent
$addBtn.ForeColor = [System.Drawing.Color]::White
$addBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$addBtn.Add_MouseEnter({ $this.BackColor = $colAccentH })
$addBtn.Add_MouseLeave({ $this.BackColor = $colAccent })
$addBtn.Add_Click({
    $new = Show-AddDialog
    if ($new) {
        [void]$sites.Add($new)
        Save-Sites
        $script:currentCat = $new.Category
        Refresh-All
    }
})

# Small light/dark toggle (sun icon, left half filled)
$themeBtn = New-Object System.Windows.Forms.Panel
$themeBtn.Size = New-Object System.Drawing.Size(36, 36)
$themeBtn.Cursor = [System.Windows.Forms.Cursors]::Hand
$themeBtn.Tag = $false
Set-DoubleBuffer $themeBtn
$themeBtn.Add_Paint({
    param($sender, $e)
    $g = $e.Graphics
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $bgColor = if ($sender.Tag) { $colCardHov } else { $colCard }
    $path = New-RoundPath 0 0 ($sender.Width - 1) ($sender.Height - 1) 10
    $b = New-Object System.Drawing.SolidBrush $bgColor
    $g.FillPath($b, $path)
    Draw-ThemeIcon $g $colText
    $b.Dispose(); $path.Dispose()
})
$themeBtn.Add_MouseEnter({ param($sender, $e) $sender.Tag = $true;  $sender.Invalidate() })
$themeBtn.Add_MouseLeave({ param($sender, $e) $sender.Tag = $false; $sender.Invalidate() })
$themeBtn.Add_MouseUp({
    param($sender, $e)
    if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $script:isDark = -not $script:isDark
        Set-Palette $(if ($script:isDark) { 'Dark' } else { 'Light' })
        Apply-Theme
    }
})

$tip = New-Object System.Windows.Forms.ToolTip
$tip.SetToolTip($themeBtn, 'Switch light / dark mode')

$header.Controls.Add($titleLbl)
$header.Controls.Add($countLbl)
$header.Controls.Add($addBtn)
$header.Controls.Add($themeBtn)

function Place-Header {
    $addBtn.Location   = New-Object System.Drawing.Point(($header.Width - 150), 20)
    $themeBtn.Location = New-Object System.Drawing.Point(($header.Width - 196), 20)
}
$header.Add_Resize({ Place-Header })

# Card area
$flow = New-Object System.Windows.Forms.FlowLayoutPanel
$flow.Dock = 'Fill'
$flow.AutoScroll = $true
$flow.BackColor = $colBg
$flow.Padding = New-Object System.Windows.Forms.Padding(20, 8, 20, 20)
Set-DoubleBuffer $flow

# Loading overlay (covers the card area while icons are fetched)
$loadPanel = New-Object System.Windows.Forms.Panel
$loadPanel.BackColor = $colBg
$loadPanel.Visible = $false

$loadTitle = New-Object System.Windows.Forms.Label
$loadTitle.Text = 'Loading your sites'
$loadTitle.Font = $fontHead
$loadTitle.ForeColor = $colText
$loadTitle.AutoSize = $true

$loadStatus = New-Object System.Windows.Forms.Label
$loadStatus.Text = ''
$loadStatus.Font = $fontSmall
$loadStatus.ForeColor = $colMuted
$loadStatus.AutoSize = $true

$loadBar = New-Object System.Windows.Forms.ProgressBar
$loadBar.Size = New-Object System.Drawing.Size(320, 8)
$loadBar.Style = 'Continuous'
$loadBar.Minimum = 0
$loadBar.Maximum = 1
$loadBar.Value = 0

$loadPanel.Controls.Add($loadTitle)
$loadPanel.Controls.Add($loadStatus)
$loadPanel.Controls.Add($loadBar)

function Place-Overlay {
    $loadPanel.Bounds = $flow.Bounds
    $centerY = [int]($loadPanel.Height / 2) - 50
    $titleX  = [int](($loadPanel.Width - $loadTitle.Width) / 2)
    $barX    = [int](($loadPanel.Width - $loadBar.Width) / 2)
    $statusX = [int](($loadPanel.Width - $loadStatus.Width) / 2)

    $loadTitle.Location  = New-Object System.Drawing.Point($titleX, $centerY)
    $loadBar.Location    = New-Object System.Drawing.Point($barX, ($centerY + 36))
    $loadStatus.Location = New-Object System.Drawing.Point($statusX, ($centerY + 56))
}

function Show-Loading($total) {
    $loadBar.Maximum = [Math]::Max(1, $total)
    $loadBar.Value = 0
    $loadStatus.Text = ''
    Place-Overlay
    $loadPanel.Visible = $true
    $loadPanel.BringToFront()
    [System.Windows.Forms.Application]::DoEvents()
}

function Update-Loading($index, $total, $name) {
    $loadBar.Value = [Math]::Min($index, $loadBar.Maximum)
    $loadStatus.Text = "Fetching icon $index of $total  -  $name"
    Place-Overlay
    [System.Windows.Forms.Application]::DoEvents()
}

function Hide-Loading {
    $loadPanel.Visible = $false
}

# ---------- Theme switching ----------
function Apply-Theme {
    $form.BackColor = $colBg
    $form.ForeColor = $colText
    $sidebar.BackColor = $colSide
    $navFlow.BackColor = $colSide
    $header.BackColor = $colBg
    $flow.BackColor = $colBg
    $loadPanel.BackColor = $colBg
    $logo.ForeColor = $colText
    $catHeader.ForeColor = $colMuted
    $titleLbl.ForeColor = $colText
    $countLbl.ForeColor = $colMuted
    $loadTitle.ForeColor = $colText
    $loadStatus.ForeColor = $colMuted
    $themeBtn.Invalidate()
    Refresh-All
}

# ---------- Refresh logic ----------
function New-NavButton($text) {
    $selected = ($text -eq $script:currentCat)
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Size = New-Object System.Drawing.Size(194, 38)
    $b.Margin = New-Object System.Windows.Forms.Padding(8, 2, 8, 2)
    $b.FlatStyle = 'Flat'
    $b.FlatAppearance.BorderSize = 0
    $b.Font = $fontBody
    $b.TextAlign = 'MiddleLeft'
    $b.Padding = New-Object System.Windows.Forms.Padding(12, 0, 0, 0)
    $b.BackColor = if ($selected) { $colAccent } else { $colSide }
    $b.ForeColor = if ($selected) { [System.Drawing.Color]::White } else { $colMuted }
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    $b.Tag = $text
    $b.Add_Click({
        $script:currentCat = $this.Tag
        Refresh-All
    })
    return $b
}

function Refresh-Nav {
    $navFlow.SuspendLayout()
    $navFlow.Controls.Clear()
    $cats = @('All') + @($sites | Where-Object { $_.Category } | ForEach-Object { $_.Category } | Sort-Object -Unique)
    if ($script:currentCat -notin $cats) { $script:currentCat = 'All' }
    foreach ($c in $cats) { [void]$navFlow.Controls.Add((New-NavButton $c)) }
    $navFlow.ResumeLayout()
}

function Refresh-Cards {
    $visible = @($sites | Where-Object { $script:currentCat -eq 'All' -or $_.Category -eq $script:currentCat })
    $titleLbl.Text = if ($script:currentCat -eq 'All') { 'All sites' } else { $script:currentCat }
    $countLbl.Text = "$($visible.Count) site(s)"

    # Step 1: fetch icons with a visible progress overlay
    if ($visible.Count -gt 0) {
        Show-Loading $visible.Count
        $i = 0
        foreach ($s in $visible) {
            $i++
            Update-Loading $i $visible.Count $s.Name
            [void](Get-CachedIcon $s.Url $s.Name)
        }
    }

    # Step 2: build the cards (icons are already cached)
    $flow.SuspendLayout()
    $flow.Controls.Clear()

    if ($visible.Count -eq 0) {
        $empty = New-Object System.Windows.Forms.Label
        $empty.Text = 'No sites here yet. Click "+ Add site" to get started.'
        $empty.Font = $fontBody
        $empty.ForeColor = $colMuted
        $empty.AutoSize = $true
        $empty.Margin = New-Object System.Windows.Forms.Padding(8)
        [void]$flow.Controls.Add($empty)
    }

    foreach ($s in $visible) { [void]$flow.Controls.Add((New-Card $s)) }
    $flow.ResumeLayout()

    Hide-Loading
}

function Refresh-All {
    Refresh-Nav
    Refresh-Cards
}

# ---------- Assemble ----------
# Use explicit positions instead of docking, so the layout doesn't depend on control order
$sidebar.Dock = 'None'
$header.Dock  = 'None'
$flow.Dock    = 'None'

function Layout-Main {
    $w = $form.ClientSize.Width
    $h = $form.ClientSize.Height
    $sidebarW = 210
    $headerH  = 76

    $sidebar.Bounds = New-Object System.Drawing.Rectangle 0, 0, $sidebarW, $h
    $header.Bounds  = New-Object System.Drawing.Rectangle $sidebarW, 0, ($w - $sidebarW), $headerH
    $flow.Bounds    = New-Object System.Drawing.Rectangle $sidebarW, $headerH, ($w - $sidebarW), ($h - $headerH)
    $navFlow.Size   = New-Object System.Drawing.Size($sidebarW, ($h - 100))

    Place-Header
    if ($loadPanel.Visible) { Place-Overlay }
}

$form.Controls.Add($flow)
$form.Controls.Add($header)
$form.Controls.Add($sidebar)
$form.Controls.Add($loadPanel)
$loadPanel.BringToFront()

$form.Add_Resize({ Layout-Main })
$form.Add_Shown({ Layout-Main; Refresh-All })

[void]$form.ShowDialog()
$form.Dispose()