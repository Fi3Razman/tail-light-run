<#
Tail light run: steady glow with a red streak, on the ASUS motherboard's three addressable LED connectors.
  -Mode Whole     top fans + short cable (2), side fans + base strip (1), then long cable + bottom fans (3)
  -Mode Cables    only the two connectors with cables get the streak; side fans and base strip keep the glow
  -Mode Together  the streak runs through every connector at the same time
  -Mode Identify  connector 1 = red, 2 = green, 3 = blue, to see which parts are on which connector
  -Startup        for starting with Windows: waits for the controller, and reconnects if it drops out
  -Stop           ends a running effect and returns to the steady glow
Uses the controller's live (direct) mode only. No save command is ever sent.
#>
param(
  [ValidateSet('Whole','Cables','Together','Identify')][string]$Mode='Whole',
  [int[]]$Red=@(1,2,3),          # connectors the streak may use; the others keep the glow
  [int[]]$Leds=@(60,60,60),      # LEDs sent per connector (a little more than are fitted)
  [int[]]$Length=@(27,27,30),   # LEDs the streak crosses on each connector, measured from video
  [int[]]$Order=@(2,1,3),       # connector order for the streak
  [double]$Cross=1.1, [double]$Gap=4, [double]$Tail=7, [int]$Seconds=0, [switch]$Stop, [switch]$Startup,
  [string]$Glow='#F1DC83')      # base glow: a colour code (matched to how LEDs show it) or raw LED values such as 255,42,0
$flag=Join-Path $PSScriptRoot 'tail-light.stop'
if($Stop){ Set-Content $flag 'stop'; 'Stopping...'; return }
Remove-Item $flag -ErrorAction SilentlyContinue
Add-Type @'
using System;using System.IO;using System.Threading;using System.Diagnostics;using System.Runtime.InteropServices;using Microsoft.Win32.SafeHandles;
public class TailLight{
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]static extern SafeFileHandle CreateFile(string n,uint a,uint s,IntPtr p,uint c,uint f,IntPtr t);
 public bool Reclaim; FileStream fs; byte[] pk=new byte[65];
 public TailLight(string path){var h=CreateFile(path,0xC0000000,3,IntPtr.Zero,3,0,IntPtr.Zero);if(h.IsInvalid)throw new Exception("Could not open the light controller, error "+Marshal.GetLastWin32Error());fs=new FileStream(h,FileAccess.ReadWrite,1,false);}
 void Send(){fs.Write(pk,0,65);fs.Flush();}
 public void Direct(){for(byte c=0;c<3;c++){Array.Clear(pk,0,65);pk[0]=0xEC;pk[1]=0x35;pk[2]=c;pk[5]=0xFF;Send();}}
 void Push(int ch,double[] rgb,int n){for(int s=0;s<n;s+=20){int k=Math.Min(20,n-s);Array.Clear(pk,0,65);pk[0]=0xEC;pk[1]=0x40;pk[2]=(byte)(ch|(s+k>=n?0x80:0));pk[3]=(byte)s;pk[4]=(byte)k;
   for(int i=0;i<k*3;i++)pk[5+i]=(byte)Math.Max(0,Math.Min(255,rgb[s*3+i]));Send();}}
 public void Solid(int[] leds,double[][] cols){for(int c=0;c<3;c++){var b=new double[leds[c]*3];for(int i=0;i<b.Length;i++)b[i]=cols[c][i%3];Push(c,b,leds[c]);}}
 public string Run(int[] leds,int[] len,int[] order,bool[] red,bool seq,double cross,double gap,double tail,double seconds,string flag,double[] G){
  double[] R={255,0,4};var rnd=new Random();var sw=Stopwatch.StartNew();double start=1.5;int frames=0;
  var off=new double[3];double total=0;foreach(int c in order){off[c]=seq?total:0;if(red[c])total=seq?total+len[c]:Math.Max(total,len[c]);}
  double worst=0,prev=0;
  while((seconds<=0||sw.Elapsed.TotalSeconds<seconds)&&!(frames%10==0&&File.Exists(flag))){
   double t=sw.Elapsed.TotalSeconds;if(frames>0)worst=Math.Max(worst,t-prev);
   if(frames>0&&(t-prev>3||(Reclaim&&t<180&&frames%750==0)))Direct();   // after sleep, or while other lighting software is still loading
   prev=t;
   double p=(t-start)/cross,head=p<0?-1e6:-4+(total+4)*p*(.55+.45*p);
   if(head>total+tail*6)start=t+gap*(.75+rnd.NextDouble()*.5);
   for(int c=0;c<3;c++){var b=new double[leds[c]*3];for(int i=0;i<leds[c];i++){double s=off[c]+i,hit=0,core=0,dim=0;
     if(red[c]&&head>-10){double d=head-s;if(d>-6){hit=d<0?Math.Exp(-d*d/2):Math.Exp(-d/tail);core=Math.Exp(-d*d/2);if(d>0)dim=Math.Exp(-d/(tail*1.7));}}
     double m=Math.Min(1,hit*1.5),br=(.72+.10*Math.Sin(t*1.3-s*.05))*(1-.7*dim);
     for(int k=0;k<3;k++)b[i*3+k]=G[k]*br*(1-m)+R[k]*m*(.35+.75*hit)+core*30;}
    Push(c,b,leds[c]);}   // always send every LED: the controller blanks any block left out
   frames++;int wait=(int)(25-(sw.Elapsed.TotalSeconds-t)*1000);if(wait>0)Thread.Sleep(wait);}
  return string.Format("{0} frames in {1:F1}s, {2:F0} per second, longest gap {3:F0} ms",frames,sw.Elapsed.TotalSeconds,frames/sw.Elapsed.TotalSeconds,worst*1000);
 }
 public void Close(){fs.Dispose();}
}
'@
$mutex=New-Object Threading.Mutex($false,'TailLightRun')
if(-not $mutex.WaitOne(0)){ Set-Content $flag 'stop'; if(-not $mutex.WaitOne(5000)){ 'Another run would not stop.'; return } }   # take over from a running effect
if($Glow -match '^#?([0-9a-fA-F]{6})$'){   # screen colours look washed out on LEDs unless converted to linear light
  $hex=$Matches[1]; $lin=0,2,4|ForEach-Object{[Math]::Pow([Convert]::ToInt32($hex.Substring($_,2),16)/255,2.2)}
  $top=[Math]::Max(0.001,($lin|Measure-Object -Maximum).Maximum); $base=[double[]]($lin|ForEach-Object{[Math]::Round(255*$_/$top)})
} else { $base=[double[]]($Glow -split ',') }
"Glow $Glow, LED values $($base -join ',')"
function Wait-Stop([int]$Sec){ for($i=0;$i -lt $Sec*2;$i++){ if(Test-Path $flag){ return $true }; Start-Sleep -Milliseconds 500 }; $false }
if($Mode -eq 'Cables'){ $Red=@(2,3) }
try{
  if($Startup -and (Wait-Stop 15)){ return }   # let the desktop and other lighting software load first
  while($true){
    $t=$null; $failed=$null
    try{
      $dev=Get-PnpDevice -PresentOnly -Class HIDClass | Where-Object InstanceId -like 'HID\VID_0B05&PID_1BED&MI_02*' | Select-Object -First 1
      if(-not $dev){ throw 'ASUS light controller not found.' }
      $t=New-Object TailLight ('\\?\'+($dev.InstanceId -replace '\\','#')+'#{4d1e55b2-f16f-11cf-88cb-001111000030}')
      $t.Reclaim=[bool]$Startup
      $t.Direct()
      if($Mode -eq 'Identify'){
        $sw=[Diagnostics.Stopwatch]::StartNew(); $cols=[double[][]]@([double[]](255,0,0),[double[]](0,255,0),[double[]](0,0,255))
        while(($Seconds -le 0 -or $sw.Elapsed.TotalSeconds -lt $Seconds) -and -not (Test-Path $flag)){ $t.Solid($Leds,$cols); Start-Sleep -Milliseconds 500 }
        'Identify finished.'
      } else {
        $t.Run($Leds,$Length,[int[]]($Order|ForEach-Object{$_-1}),[bool[]](1..3|ForEach-Object{$Red -contains $_}),($Mode -ne 'Together'),$Cross,$Gap,$Tail,$Seconds,$flag,$base)
      }
    } catch { $failed=$_.Exception.Message }
    finally { if($t){ try{ $t.Solid($Leds,[double[][]]@($base,$base,$base)) }catch{}; try{ $t.Close() }catch{} } }
    if(-not $failed){ break }
    $failed
    if(-not $Startup -or (Wait-Stop 5)){ break }   # at startup, keep trying until the controller is back
  }
} finally { $mutex.ReleaseMutex(); Remove-Item $flag -ErrorAction SilentlyContinue }
