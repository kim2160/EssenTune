$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @"
public class Frame {
    public static byte[] ReadFrame(byte[] source,int factor) {
      byte[] frame = new byte[480*320*4*factor*factor];
      int dest = 0;
      for (int y = 0; y<320*factor; y++)
      for (int x = 0; x<480*factor; x++) {
        int i = (y/factor * 480 + x/factor) * 2;
        int pixel = source[i] + 256 * source[i+1];
        frame[dest++] = (byte)(((pixel & 31) * 255 + 15)/31);
        frame[dest++] = (byte)((((pixel >> 5) & 63) * 255 + 31)/63);
        frame[dest++] = (byte)(((pixel >> 11) * 255 + 15)/31);
        frame[dest++] = 255;
      }
      return frame;
    }
}
"@
function Export-Display($Name,$Factor,$Target) {
  $fmt = [Drawing.Imaging.PixelFormat]::Format32bppArgb
  $bmp = [Drawing.Bitmap]::new((480*$Factor),(320*$Factor),$fmt)
  $rect = [Drawing.Rectangle]::new(0,0,$bmp.Width,$bmp.Height)
  $bitmapData = $bmp.LockBits($rect, [Drawing.Imaging.ImageLockMode]::WriteOnly, $fmt)
  $bytes = [Frame]::ReadFrame([IO.File]::ReadAllBytes("$PSScriptRoot/out/$Name.raw"),$Factor)
  [Runtime.InteropServices.Marshal]::Copy($bytes,0,$bitmapData.Scan0,$bytes.Length)
  $bmp.UnlockBits($bitmapData)
  $bmp.Save([IO.Path]::GetFullPath("$PSScriptRoot/out/$Target"),[Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
function Export-ThemeSheet {
  $frames = "$PSScriptRoot/../ports/out/themes"
  $names = Get-Content -LiteralPath "$frames/names.txt"
  $palette = Get-Content -Raw -LiteralPath "$PSScriptRoot/../src/palette.lua"
  $colors = [regex]::Matches(($palette -split 'local bg,')[0], '0x([0-9A-Fa-f]{6})')
  if ($names.Count -ne 14 -or $colors.Count -ne 84) {throw 'Unexpected theme list'}
  $fmt = [Drawing.Imaging.PixelFormat]::Format32bppArgb
  $canvas = [Drawing.Bitmap]::new(1032, 2740, $fmt)
  $g = [Drawing.Graphics]::FromImage($canvas)
  $label = [Drawing.Font]::new('Segoe UI',24,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
  $num = [Drawing.Font]::new('Consolas',20,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
  $gray = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(156,171,191))
  try {
    $g.Clear([Drawing.Color]::FromArgb(18,23,31))
    $g.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    for ($i=0; $i -lt 14; $i++) {
      $x = 24 + 504 * ($i % 2)
      $y = 8 + 388 * [int][Math]::Floor($i/2)
      $n = ($i+1).ToString('00')
      $g.DrawString($n,$num,$gray,$x,($y+17))
      $g.DrawString($names[$i],$label,[Drawing.Brushes]::White,($x+34),($y+10))
      $j = 0
      foreach ($offset in @(1,2,3,4)) {
        $color = [Drawing.ColorTranslator]::FromHtml('#'+$colors[6*$i+$offset].Groups[1].Value)
        $brush = [Drawing.SolidBrush]::new($color)
        $g.FillRectangle($brush,($x+398+$j*21),($y+21),18,12)
        $brush.Dispose()
        $j++
      }
    }
    $g.Dispose()
    # Place each RGB565 framebuffer at 1:1 without cropping or resampling.
    for ($i=0; $i -lt 14; $i++) {
      $n = ($i+1).ToString('00')
      $bytes = [Frame]::ReadFrame([IO.File]::ReadAllBytes("$frames/$n.raw"),1)
      $rect = [Drawing.Rectangle]::new((24+504*($i%2)),(60+388*[int][Math]::Floor($i/2)),480,320)
      $data = $canvas.LockBits($rect,[Drawing.Imaging.ImageLockMode]::WriteOnly,$fmt)
      for ($row=0; $row -lt 320; $row++) {
        [Runtime.InteropServices.Marshal]::Copy($bytes,$row*1920,[IntPtr]::Add($data.Scan0,$row*$data.Stride),1920)
      }
      $canvas.UnlockBits($data)
    }
    $canvas.Save([IO.Path]::GetFullPath("$PSScriptRoot/../docs/screenshots/themes.png"),[Drawing.Imaging.ImageFormat]::Png)
  } finally {
    foreach ($obj in @($gray,$label,$num,$g,$canvas)) { $obj.Dispose() }
  }
}
if (Test-Path -LiteralPath "$PSScriptRoot/../ports/out/themes/names.txt") {
  Export-ThemeSheet
  Export-Display '../../ports/out/themes/12' 1 'vfin-custom.png'
}
$readmeFrames = @{
  'offline' = 'offline-power-direct-quick'
  'reconnect' = 'offline-power-direct-rechecking'
  'status-api49' = 'offline-api49'
  'pids-api49' = 'api49-page1'
}
foreach ($entry in $readmeFrames.GetEnumerator()) {
  $source = "../../ports/out/t22/$($entry.Value)"
  if (Test-Path -LiteralPath "$PSScriptRoot/out/$source.raw") {
    Export-Display $source 1 "../../docs/screenshots/$($entry.Key).png"
  }
}
foreach ($file in (Get-ChildItem -LiteralPath "$PSScriptRoot/out" -Filter 'acro-*.raw')) {
  Export-Display $file.BaseName 1 ($file.BaseName+'.png')
}
function Export-Overview($Names, $Filename) {
  $fmt = [Drawing.Imaging.PixelFormat]::Format32bppArgb
  $canvas = [Drawing.Bitmap]::new(972, ($Names.Count/2*332-12), $fmt)
  for ($i = 0; $i -lt $Names.Count; $i++) {
    $rect = [Drawing.Rectangle]::new(492*($i%2),332*[Math]::Floor($i/2),480,320)
    $data = $canvas.LockBits($rect, [Drawing.Imaging.ImageLockMode]::WriteOnly, $fmt)
    $bytes = [Frame]::ReadFrame([IO.File]::ReadAllBytes("$PSScriptRoot/out/acro-$($Names[$i]).raw"),1)
    for ($row = 0; $row -lt 320; $row++) {
      [Runtime.InteropServices.Marshal]::Copy($bytes,$row*1920, [IntPtr]::Add($data.Scan0,$row*$data.Stride),1920)
    }
    $canvas.UnlockBits($data)
  }
  $canvas.Save([IO.Path]::GetFullPath("$PSScriptRoot/../dist/$Filename"),[Drawing.Imaging.ImageFormat]::Png)
  $canvas.Dispose()
}
Export-Overview @('orig','rates-edit','review-orig','flight') 'EssenTune-Overview.png'
Export-Overview @('theme1','t1-more') 'EssenTune-Home.png'
if (Test-Path -LiteralPath "$PSScriptRoot/out/acro-t1-demo-exit.raw") {
  Export-Overview @('t1-demo-home','t1-demo-more','t1-demo-battery','t1-demo-exit') 'EssenTune-Demo.png'
}
Export-Overview @('t11-m9','full-slots','replace','restore-previous') 'EssenTune-Backups.png'
Export-Overview @('err-input','err-sd','err-timeout','err-write') 'EssenTune-Errors.png'
if (Test-Path -LiteralPath "$PSScriptRoot/out/acro-t12-full-slots.raw") {
  Export-Overview @('theme12','t12-orig','t12-m9','t12-full-slots','t12-err-sd','t12-armed') 'EssenTune-V-Fin.png'
}
