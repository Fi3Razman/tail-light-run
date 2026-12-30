<#
Fan aura: soft colours turn slowly around the fans while the other lights stay one steady colour.
  (no options)    Northern lights, one full turn every 8 s, medium light and shade
  -KeepCable      bottom fans stay steady too, so the whole long cable keeps one colour
  -CableLevel     brightness of the cream on the long cable and bottom fan edges, 0 to 1 (default 0.6)
  -Startup        for starting with Windows: waits first, and reconnects if the controller drops out
  -Find           LED finder: lights one position at a time, to film which LEDs belong to which part
  -Stop           ends a running effect and leaves a steady glow
LED map, from video. Parts on the same connector get the same data, so they always match:
  connector 1: side and rear fans, 20 LEDs around each ring (0-19); CPU cooler (0-7); base strip
  connector 2: top fans, 8 in each hub (0-7), then the edge lines; short cable (visible from about 8)
  connector 3: bottom fans, 8 in each hub (0-7), then the edge lines; long cable (0-29)
Shares its stop flag and lock with tail-light.ps1, so either one can take over from the other.
#>
param([string]$Colors='#4DF0B4,#3F9DFF,#A45CFF', [string]$Glow='#F1DC83', [double]$Turn=8, [double]$Depth=0.55, [double]$CableLevel=0.6,
  [int]$Seconds=0, [int]$Leds=60, [double]$Step=0.5, [switch]$KeepCable, [switch]$Startup, [switch]$Find, [switch]$Stop)
$flag=Join-Path $PSScriptRoot 'tail-light.stop'
if($Stop){ Set-Content $flag 'stop'; 'Stopping...'; return }
Remove-Item $flag -ErrorAction SilentlyContinue
Add-Type @'
using System;using System.IO;using System.Threading;using System.Diagnostics;using System.Runtime.InteropServices;using Microsoft.Win32.SafeHandles;
public class AuraLeds{
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint c,uint f,IntPtr t);
 FileStream fs; byte[] pk=new byte[65];
 public AuraLeds(string path){var h=CreateFile(path,0xC0000000,3,IntPtr.Zero,3,0,IntPtr.Zero);if(h.IsInvalid)throw new Exception("Could not open the light controller, error "+Marshal.GetLastWin32Error());fs=new FileStream(h,FileAccess.ReadWrite,1,false);}
 void Send(){fs.Write(pk,0,65);fs.Flush();}
 public void Direct(){for(byte c=0;c<3;c++){Array.Clear(pk,0,65);pk[0]=0xEC;pk[1]=0x35;pk[2]=c;pk[5]=0xFF;Send();}}
 // Always sends every LED of a connector: the controller blanks any block left out.
 public void Push(int ch,byte[] rgb,int n){for(int s=0;s<n;s+=20){int k=Math.Min(20,n-s);Array.Clear(pk,0,65);pk[0]=0xEC;pk[1]=0x40;pk[2]=(byte)(ch|(s+k>=n?0x80:0));pk[3]=(byte)s;pk[4]=(byte)k;Array.Copy(rgb,s*3,pk,5,k*3);Send();}}
 public void Fill(int n,byte r,byte g,byte b,int only){var a=new byte[n*3];for(int i=0;i<n;i++)if(only<0||i==only){a[i*3]=r;a[i*3+1]=g;a[i*3+2]=b;}for(int c=0;c<3;c++)Push(c,a,n);}
 static byte Lin(double v){return (byte)Math.Round(255*Math.Pow(Math.Max(0,Math.Min(255,v))/255,2.2));}   // screen colour to LED value
 // cols: three screen colours; ring[c]: how many LEDs turn on connector c, negative = numbered counter-clockwise, 0 = all steady
 public string Spin(int n,double[][] cols,double[] glow,double[] level,int[] ring,double turn,double depth,double seconds,bool reclaim,string flag){
  var sw=Stopwatch.StartNew();int frames=0;double prev=0,worst=0,T=Math.PI*2;
  while((seconds<=0||sw.Elapsed.TotalSeconds<seconds)&&!(frames%10==0&&File.Exists(flag))){
   double t=sw.Elapsed.TotalSeconds;if(frames>0){worst=Math.Max(worst,t-prev);if(t-prev>3||(reclaim&&t<180&&frames%750==0))Direct();}prev=t;
   for(int c=0;c<3;c++){var b=new byte[n*3];int m=Math.Abs(ring[c]);
    for(int i=0;i<n;i++){double[] v=glow;double br=.9*level[c];
     if(i<m){double ph=(double)i/ring[c]*T-t/turn*T,sum=0;v=new double[3];
      for(int j=0;j<3;j++){double w=Math.Pow(.5+.5*Math.Cos(ph-j*T/3),1.6);sum+=w;for(int k=0;k<3;k++)v[k]+=cols[j][k]*w;}
      br=(1-depth*(.5-.5*Math.Cos(ph-T/6)))/sum;}
     for(int k=0;k<3;k++)b[i*3+k]=Lin(v[k]*br);}
    Push(c,b,n);}
   frames++;int wait=(int)(25-(sw.Elapsed.TotalSeconds-t)*1000);if(wait>0)Thread.Sleep(wait);}
  return string.Format("{0} frames in {1:F1}s, {2:F0} per second, longest gap {3:F0} ms",frames,sw.Elapsed.TotalSeconds,frames/sw.Elapsed.TotalSeconds,worst*1000);}
 public void Steady(int n,double[] g){Fill(n,Lin(g[0]*.9),Lin(g[1]*.9),Lin(g[2]*.9),-1);}
 public void Close(){fs.Dispose();}
}
'@
$mutex=New-Object Threading.Mutex($false,'TailLightRun')
if(-not $mutex.WaitOne(0)){ Set-Content $flag 'stop'; if(-not $mutex.WaitOne(8000)){ 'Another run would not stop.'; return }; Remove-Item $flag -ErrorAction SilentlyContinue }
function ConvertFrom-Hex([string]$h){ $h=$h.Trim().TrimStart('#'); if($h -notmatch '^[0-9a-fA-F]{6}$'){ throw "Not a colour code: $h" }; ,[double[]](0,2,4|ForEach-Object{[Convert]::ToInt32($h.Substring($_,2),16)}) }
function Wait-Stop([int]$Sec){ for($i=0;$i -lt $Sec*2;$i++){ if(Test-Path $flag){ return $true }; Start-Sleep -Milliseconds 500 }; $false }
function Hold($r,$g,$b,$only,$sec){ $w=[Diagnostics.Stopwatch]::StartNew(); $t.Fill($Leds,$r,$g,$b,$only); while($w.Elapsed.TotalSeconds -lt $sec){ if(Test-Path $flag){ return $false }; Start-Sleep -Milliseconds 20 }; $true }
try{
  $base=ConvertFrom-Hex $Glow; $cols=New-Object 'double[][]' 3; $c=$Colors -split ','
  if($c.Count -ne 3){ throw 'Give three colour codes, separated by commas.' }
  0..2|ForEach-Object{ $cols[$_]=ConvertFrom-Hex $c[$_] }
  $ring=[int[]]@(-20,8,$(if($KeepCable){0}else{8}))
  if($Startup -and (Wait-Stop 15)){ return }   # let the desktop and other lighting software load first
  while($true){
    $t=$null; $failed=$null
    try{
      $dev=Get-PnpDevice -PresentOnly -Class HIDClass | Where-Object InstanceId -like 'HID\VID_0B05&PID_1BED&MI_02*' | Select-Object -First 1
      if(-not $dev){ throw 'ASUS light controller not found.' }
      $t=New-Object AuraLeds ('\\?\'+($dev.InstanceId -replace '\\','#')+'#{4d1e55b2-f16f-11cf-88cb-001111000030}')
      $t.Direct()
      if($Find){   # each pass: all blue, then one position at a time; every 10th is red, every other 5th is green
        $all=[Diagnostics.Stopwatch]::StartNew(); $go=$true
        while($go -and ($Seconds -le 0 -or $all.Elapsed.TotalSeconds -lt $Seconds)){
          $go=(Hold 0 0 120 -1 1.5) -and (Hold 0 0 0 -1 0.5)
          for($i=0;$go -and $i -lt $Leds;$i++){ $go= if($i%10 -eq 0){ Hold 200 0 0 $i $Step } elseif($i%5 -eq 0){ Hold 0 200 0 $i $Step } else { Hold 110 110 110 $i $Step } }
        }
      } else { $t.Spin($Leds,$cols,$base,[double[]]@(1,1,$CableLevel),$ring,$Turn,$Depth,$Seconds,[bool]$Startup,$flag) }
    } catch { $failed=$_.Exception.Message }
    finally { if($t){ try{ $t.Steady($Leds,$base) }catch{}; try{ $t.Close() }catch{} } }
    if(-not $failed){ break }
    $failed
    if(-not $Startup -or (Wait-Stop 5)){ break }
  }
} finally { $mutex.ReleaseMutex(); Remove-Item $flag -ErrorAction SilentlyContinue }
