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
Export-Overview @('orig','rates-edit','review-orig','flight') 'ACRO-Overview.png'
Export-Overview @('home','menu1') 'ACRO-Home.png'
Export-Overview @('t11-m9','full-slots','replace','restore-previous') 'ACRO-Backups.png'
Export-Overview @('err-input','err-sd','err-timeout','err-write') 'ACRO-Errors.png'
if (Test-Path -LiteralPath "$PSScriptRoot/out/acro-t12-full-slots.raw") {
  Export-Overview @('theme12','t12-orig','t12-m9','t12-full-slots','t12-err-sd','t12-armed') 'ACRO-V-Fin.png'
}
