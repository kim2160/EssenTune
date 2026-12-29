# Export PA01 native simulator captures and two seven-theme comparison sheets.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$frames = Join-Path $PSScriptRoot 'out'
$dist = [IO.Path]::GetFullPath("$PSScriptRoot/../dist")
[void][IO.Directory]::CreateDirectory($dist)

if (-not ('AcroPa01Pixels' -as [type])) {
    Add-Type -TypeDefinition @'
public static class AcroPa01Pixels {
    public static byte[] Decode(byte[] source) {
        if (source.Length != 320 * 240 * 2)
            throw new System.ArgumentException("Expected a 320 x 240 RGB565 capture.");
        var pixels = new byte[320 * 240 * 4];
        int dst = 0;
        for (int i = 0; i < source.Length; i += 2) {
            int p = source[i] | (source[i+1] << 8);
            pixels[dst++] = (byte)(((p & 31) * 255 + 15) / 31);
            pixels[dst++] = (byte)((((p >> 5) & 63) * 255 + 31) / 63);
            pixels[dst++] = (byte)(((p >> 11) * 255 + 15) / 31);
            pixels[dst++] = 255;
        }
        return pixels;
    }
}
'@
}

function Export-Pa01Frame([IO.FileInfo]$File) {
    $pixels = [AcroPa01Pixels]::Decode([IO.File]::ReadAllBytes($File.FullName))
    $format = [Drawing.Imaging.PixelFormat]::Format32bppArgb
    $bitmap = [Drawing.Bitmap]::new(320,240,$format)
    try {
        $rectangle = [Drawing.Rectangle]::new(0,0,320,240)
        $data = $bitmap.LockBits($rectangle,[Drawing.Imaging.ImageLockMode]::WriteOnly,$format)
        try {
            [Runtime.InteropServices.Marshal]::Copy($pixels,0,$data.Scan0,$pixels.Length)
        } finally { $bitmap.UnlockBits($data) }
        $bitmap.Save([IO.Path]::ChangeExtension($File.FullName,'png'),[Drawing.Imaging.ImageFormat]::Png)
    } finally { $bitmap.Dispose() }
}

function Add-Pa01Screen($Graphics,[string]$Name,[int]$X,[int]$Y) {
    $screen = [Drawing.Image]::FromFile((Join-Path $frames "$Name.png"))
    try {
        $Graphics.DrawImageUnscaled($screen,$X,$Y)
    } finally { $screen.Dispose() }
}

function New-Pa01Brush([string]$Hex) {
    [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml("#$Hex"))
}

# Light variants for the four themes whose accents normally sit on white.
$names = 'Pulse','Swiss','Apex','Orbit','Terrain','Blueprint','Sorbet',
         'Alloy','Dusk','Black Dial','Hot Pink','V-Fin','Brick','Violet Sync'
$colors = '45E6CD','FF745D','D1FF2B','FFB5DB','90DBAA','76F8FD','FF9674',
          'F99968','FFAB81','FFC16C','FF63AC','FFCE38','FFCC08','B1FF3A'
$paper = [Drawing.ColorTranslator]::FromHtml('#10141C')

function Export-Pa01Pairs([int]$First) {
    $canvas = [Drawing.Bitmap]::new(836,1872)
    $g = [Drawing.Graphics]::FromImage($canvas)
    $head = [Drawing.Font]::new('Segoe UI Semibold',16,[Drawing.GraphicsUnit]::Pixel)
    $number = [Drawing.Font]::new('Segoe UI',34,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
    $name = [Drawing.Font]::new('Segoe UI Semibold',19,[Drawing.GraphicsUnit]::Pixel)
    $white = New-Pa01Brush 'F5F7FB'
    $muted = New-Pa01Brush 'B8C5D8'
    $rule = New-Pa01Brush '2A3240'
    try {
        $g.Clear($paper)
        $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
        $g.DrawString('FlySky PA01',$head,$white,17,15)
        $g.DrawString('HOME',$head,$muted,157,15)
        $g.DrawString('PID',$head,$muted,493,15)
        for ($i = 0; $i -lt 7; $i++) {
            $n = $First + $i
            $y = 52 + 260*$i
            if ($i) { $g.FillRectangle($rule,20,($y-10),796,1) }
            $accent = New-Pa01Brush $colors[$n-1]
            try {
                $g.DrawString($n.ToString('00'),$number,$accent,14,($y+81))
                $g.DrawString($names[$n-1],$name,$accent,16,($y+128))
            } finally { $accent.Dispose() }
            Add-Pa01Screen $g "t$n-home" 160 $y
            Add-Pa01Screen $g "t$n-pid" 496 $y
        }
        $path = 'PA01-{0:00}-{1:00}.png' -f $First,($First+6)
        $canvas.Save((Join-Path $dist $path),[Drawing.Imaging.ImageFormat]::Png)
    } finally {
        foreach ($obj in @($head,$number,$name,$white,$muted,$rule,$g,$canvas)) { $obj.Dispose() }
    }
}

function Export-Pa01VFin {
    $canvas = [Drawing.Bitmap]::new(676,516)
    $g = [Drawing.Graphics]::FromImage($canvas)
    try {
        $g.Clear($paper)
        Add-Pa01Screen $g 't12-home'    12  12
        Add-Pa01Screen $g 't12-pid'    344  12
        Add-Pa01Screen $g 't12-detail'  12 264
        Add-Pa01Screen $g 't12-review' 344 264
        $canvas.Save((Join-Path $dist 'PA01-V-Fin.png'),[Drawing.Imaging.ImageFormat]::Png)
    } finally { $g.Dispose(); $canvas.Dispose() }
}

foreach ($file in (Get-ChildItem -LiteralPath $frames -File -Filter '*.raw')) {
    Export-Pa01Frame $file
}
Export-Pa01Pairs 1
Export-Pa01Pairs 8
Export-Pa01VFin
