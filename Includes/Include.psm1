<#
Copyright (c) 2018-2026 UselessGuru

UG-Miner is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

UG-Miner is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program. If not, see <http://www.gnu.org/licenses/>.
#>

<#
Product:        UG-Miner
File:           \Includes\include.ps1
Version:        6.9.14
Version date:   2026/12/21
#>

$Global:DebugPreference       = "SilentlyContinue"
$Global:ErrorActionPreference = "SilentlyContinue"
$Global:InformationPreference = "SilentlyContinue"
$Global:ProgressPreference    = "SilentlyContinue"
$Global:WarningPreference     = "SilentlyContinue"
$Global:VerbosePreference     = "SilentlyContinue"

# Fix TLS Version erroring
if ([Net.ServicePointManager]::SecurityProtocol -notmatch [Net.SecurityProtocolType]::Tls10) { [Net.ServicePointManager]::SecurityProtocol += [Net.SecurityProtocolType]::Tls10 }
if ([Net.ServicePointManager]::SecurityProtocol -notmatch [Net.SecurityProtocolType]::Tls11) { [Net.ServicePointManager]::SecurityProtocol += [Net.SecurityProtocolType]::Tls11 }
if ([Net.ServicePointManager]::SecurityProtocol -notmatch [Net.SecurityProtocolType]::Tls12) { [Net.ServicePointManager]::SecurityProtocol += [Net.SecurityProtocolType]::Tls12 }

# Disable QuickEditMode, based on https://stackoverflow.com/a/77091157
Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class ConsoleModeSettings
{
    const uint ENABLE_QUICK_EDIT = 0x0040;
    const uint ENABLE_INSERT_MODE = 0x0020;

    const int STD_INPUT_HANDLE = -10;

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr GetStdHandle(int nStdHandle);

    [DllImport("kernel32.dll")]
    static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);

    [DllImport("kernel32.dll")]
    static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);

    public static void EnableQuickEditMode()
    {
        SetConsoleFlag(ENABLE_QUICK_EDIT, true);
    }

    public static void DisableQuickEditMode()
    {
        SetConsoleFlag(ENABLE_QUICK_EDIT, false);
    }

    private static void SetConsoleFlag(uint modeFlag, bool enable)
    {
        IntPtr consoleHandle = GetStdHandle(STD_INPUT_HANDLE);
        uint consoleMode;
        if (GetConsoleMode(consoleHandle, out consoleMode))
        {
            if (enable)
                consoleMode |= modeFlag;
            else
                consoleMode &= ~modeFlag;

            SetConsoleMode(consoleHandle, consoleMode);
        }
    }
}

'@

# GPU vram usage details, needed in Get-Device
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public sealed class UnifiedDxgiAdapter
{
    public int Index { get; set; }
    public string Description { get; set; }
    public uint VendorId { get; set; }
    public uint DeviceId { get; set; }
    public uint SubSysId { get; set; }
    public ulong DedicatedVideoMemory { get; set; }
    public ulong SharedSystemMemory { get; set; }
    public ulong LuidKey { get; set; }
    public uint Flags { get; set; }
}

public sealed class UnifiedActiveTarget
{
    public ulong LuidKey { get; set; }
    public uint TargetId { get; set; }
    public string MonitorName { get; set; }
}

public static class GpuUnifiedNative
{
    private const uint QDC_ONLY_ACTIVE_PATHS = 0x00000002;
    private const int ERROR_SUCCESS = 0;

    [StructLayout(LayoutKind.Sequential)]
    private struct LUID { public uint LowPart; public int HighPart; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct DXGI_ADAPTER_DESC1
    {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string Description;
        public uint VendorId;
        public uint DeviceId;
        public uint SubSysId;
        public uint Revision;
        public UIntPtr DedicatedVideoMemory;
        public UIntPtr DedicatedSystemMemory;
        public UIntPtr SharedSystemMemory;
        public LUID AdapterLuid;
        public uint Flags;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DISPLAYCONFIG_RATIONAL { public uint Numerator; public uint Denominator; }

    [StructLayout(LayoutKind.Sequential)]
    private struct DISPLAYCONFIG_PATH_SOURCE_INFO
    {
        public LUID adapterId;
        public uint id;
        public uint modeInfoIdx;
        public uint statusFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DISPLAYCONFIG_PATH_TARGET_INFO
    {
        public LUID adapterId;
        public uint id;
        public uint modeInfoIdx;
        public uint outputTechnology;
        public uint rotation;
        public uint scaling;
        public DISPLAYCONFIG_RATIONAL refreshRate;
        public uint scanLineOrdering;
        [MarshalAs(UnmanagedType.Bool)]
        public bool targetAvailable;
        public uint statusFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DISPLAYCONFIG_PATH_INFO
    {
        public DISPLAYCONFIG_PATH_SOURCE_INFO sourceInfo;
        public DISPLAYCONFIG_PATH_TARGET_INFO targetInfo;
        public uint flags;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct DISPLAYCONFIG_DEVICE_INFO_HEADER
    {
        public int type;
        public uint size;
        public LUID adapterId;
        public uint id;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct DISPLAYCONFIG_TARGET_DEVICE_NAME
    {
        public DISPLAYCONFIG_DEVICE_INFO_HEADER header;
        public uint flags;
        public uint outputTechnology;
        public ushort edidManufactureId;
        public ushort edidProductCodeId;
        public uint connectorInstance;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)]
        public string monitorFriendlyDeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
        public string monitorDevicePath;
    }

    [DllImport("dxgi.dll", ExactSpelling = true)]
    private static extern int CreateDXGIFactory1(ref Guid riid, out IntPtr ppFactory);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int EnumAdapters1Fn(IntPtr factory, uint index, out IntPtr adapter);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetDesc1Fn(IntPtr adapter, out DXGI_ADAPTER_DESC1 desc);

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate uint ReleaseFn(IntPtr comObj);

    [DllImport("user32.dll")]
    private static extern int GetDisplayConfigBufferSizes(uint flags, out uint numPathArrayElements, out uint numModeInfoArrayElements);

    [DllImport("user32.dll")]
    private static extern int QueryDisplayConfig(
        uint flags,
        ref uint numPathArrayElements,
        [Out] DISPLAYCONFIG_PATH_INFO[] pathArray,
        ref uint numModeInfoArrayElements,
        [Out] IntPtr modeInfoArray,
        IntPtr currentTopologyId);

    [DllImport("user32.dll")]
    private static extern int DisplayConfigGetDeviceInfo(ref DISPLAYCONFIG_TARGET_DEVICE_NAME deviceName);

    private static ulong PackLuid(LUID luid) => ((ulong)(uint)luid.HighPart << 32) | luid.LowPart;

    public static List<UnifiedDxgiAdapter> GetDxgiAdapters()
    {
        var list = new List<UnifiedDxgiAdapter>();
        var iidFactory1 = new Guid("770aae78-f26f-4dba-a829-253c83d1b387");
        if (CreateDXGIFactory1(ref iidFactory1, out IntPtr factory) != 0 || factory == IntPtr.Zero)
            return list;

        try
        {
            var factoryVtbl = Marshal.ReadIntPtr(factory);
            var enumAdapters1 = Marshal.GetDelegateForFunctionPointer<EnumAdapters1Fn>(
                Marshal.ReadIntPtr(factoryVtbl, 12 * IntPtr.Size));

            for (uint i = 0; ; i++)
            {
                if (enumAdapters1(factory, i, out IntPtr adapter) != 0 || adapter == IntPtr.Zero)
                    break;

                try
                {
                    var adapterVtbl = Marshal.ReadIntPtr(adapter);
                    var getDesc1 = Marshal.GetDelegateForFunctionPointer<GetDesc1Fn>(
                        Marshal.ReadIntPtr(adapterVtbl, 10 * IntPtr.Size));
                    var release = Marshal.GetDelegateForFunctionPointer<ReleaseFn>(
                        Marshal.ReadIntPtr(adapterVtbl, 2 * IntPtr.Size));

                    if (getDesc1(adapter, out DXGI_ADAPTER_DESC1 desc) == 0)
                    {
                        list.Add(new UnifiedDxgiAdapter
                        {
                            Index = (int)i,
                            Description = desc.Description.TrimEnd('\0'),
                            VendorId = desc.VendorId,
                            DeviceId = desc.DeviceId,
                            SubSysId = desc.SubSysId,
                            DedicatedVideoMemory = desc.DedicatedVideoMemory.ToUInt64(),
                            SharedSystemMemory = desc.SharedSystemMemory.ToUInt64(),
                            LuidKey = PackLuid(desc.AdapterLuid),
                            Flags = desc.Flags
                        });
                    }
                    release(adapter);
                }
                catch { break; }
            }
        }
        finally
        {
            var factoryVtbl = Marshal.ReadIntPtr(factory);
            var release = Marshal.GetDelegateForFunctionPointer<ReleaseFn>(
                Marshal.ReadIntPtr(factoryVtbl, 2 * IntPtr.Size));
            release(factory);
        }

        return list;
    }

    public static List<UnifiedActiveTarget> GetActiveTargets()
    {
        var results = new List<UnifiedActiveTarget>();
        uint pathCount, modeCount;

        if (GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, out pathCount, out modeCount) != ERROR_SUCCESS)
            return results;

        var paths = new DISPLAYCONFIG_PATH_INFO[pathCount];
        IntPtr modesPtr = Marshal.AllocHGlobal((int)(Math.Max(modeCount, 1u) * 256));
        try
        {
            if (QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, ref pathCount, paths, ref modeCount, modesPtr, IntPtr.Zero) != ERROR_SUCCESS)
                return results;

            for (int i = 0; i < pathCount; i++)
            {
                var p = paths[i];
                var nameReq = new DISPLAYCONFIG_TARGET_DEVICE_NAME();
                nameReq.header.type = 2;
                nameReq.header.size = (uint)Marshal.SizeOf<DISPLAYCONFIG_TARGET_DEVICE_NAME>();
                nameReq.header.adapterId = p.targetInfo.adapterId;
                nameReq.header.id = p.targetInfo.id;

                string friendly = "Unknown Monitor";
                if (DisplayConfigGetDeviceInfo(ref nameReq) == ERROR_SUCCESS &&
                    !string.IsNullOrWhiteSpace(nameReq.monitorFriendlyDeviceName))
                {
                    friendly = nameReq.monitorFriendlyDeviceName;
                }

                results.Add(new UnifiedActiveTarget
                {
                    LuidKey = PackLuid(p.targetInfo.adapterId),
                    TargetId = p.targetInfo.id,
                    MonitorName = friendly
                });
            }
        }
        finally
        {
            Marshal.FreeHGlobal(modesPtr);
        }

        return results;
    }
}
'@

# No native way to check how long the system has been idle in PowerShell. Have to use .NET code.
Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace PInvoke.Win32 { 

    public static class UserInput { 

        [DllImport("user32.dll", SetLastError = false)]
        private static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);

        [StructLayout(LayoutKind.Sequential)]
        private struct LASTINPUTINFO { 
            public uint cbSize;
            public int dwTime;
        }

        public static DateTime LastInput { 
            get { 
                DateTime bootTime = DateTime.UtcNow.AddMilliseconds(-Environment.TickCount);
                DateTime lastInput = bootTime.AddMilliseconds(LastInputTicks);
                return lastInput;
            }
        }

        public static TimeSpan IdleTime { 
            get { 
                return DateTime.UtcNow.Subtract(LastInput);
            }
        }

        public static int LastInputTicks { 
            get { 
                LASTINPUTINFO lii = new LASTINPUTINFO();
                lii.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
                GetLastInputInfo(ref lii);
                return lii.dwTime;
            }
        }
    }
}
'@

# Registry key info
# Based on https://community.nexthink.com/s/question/0D52p00008n4ORKCA2/get-the-timestamp-of-any-path-or-key-in-the-registry
$RegData = Add-Type -Name GetRegData -Namespace RegQueryInfoKey -Using System.Text -PassThru -MemberDefinition '
[DllImport("advapi32.dll", CharSet = CharSet.Auto)]

public static extern Int32 RegQueryInfoKey(
    Microsoft.Win32.SafeHandles.SafeRegistryHandle hKey,
    StringBuilder lpClass,
    Int32 lpCls, Int32 spare, Int32 subkeys,
    Int32 skLen, Int32 mcLen, Int32 values,
    Int32 vNLen, Int32 mvLen, Int32 secDesc,
    out System.Runtime.InteropServices.ComTypes.FILETIME lpftLastWriteTime
);'

function Get-RegTime { 
    param (
        [Parameter (Mandatory = $true)]
        [String]$RegistryPath
    )

    $Reg = Get-Item $RegistryPath -Force
    if ($Reg.handle) { 
        $LastWrite = [System.Runtime.InteropServices.ComTypes.FILETIME]::new()
        $Result = $RegData::RegQueryInfoKey($Reg.Handle, $null, 0, 0, 0, 0, 0, 0, 0, 0, 0, [ref]$LastWrite)
        if ($Result -eq 0) { 
            $UnsignedLow = [UInt32]0 -bor $LastWrite.dwLowDateTime
            $UnsignedHigh = [UInt32]0 -bor $LastWrite.dwHighDateTime
            $FileTimeInt64 = ([Int64]$UnsignedHigh -shl 32) -bor $UnsignedLow
            return [DateTime]::FromFileTime($FileTimeInt64)
        }
    }
}

# Window handling
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class Win32 { 
    [DllImport("user32.dll")]
    public static extern int SetWindowText(IntPtr hWnd, string strTitle);

    [DllImport("user32.dll")]
    public static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern int SetForegroundWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern int GetWindowThreadProcessId(IntPtr hWnd, out int lpdwProcessId);

    [DllImport("user32.dll")] 
    public static extern long GetSystemMenu(IntPtr hWnd, bool bRevert);

    [DllImport("user32.dll")] 
    public static extern bool EnableMenuItem(long hMenuItem, long wIDEnableItem, long wEnable);

    [DllImport("user32.dll")]
    public static extern long SetWindowLongPtr(long hWnd, long nIndex, long dwNewLong);
}
"@

# .Net methods for hiding/showing the console in the background
# https://stackoverflow.com/questions/40617800/opening-powershell-script-and-hide-command-prompt-but-not-the-gui
Add-Type -Name Window -Namespace Console -MemberDefinition '
[DllImport("Kernel32.dll")]
public static extern IntPtr GetConsoleWindow();

[DllImport("user32.dll")]
public static extern bool ShowWindow(IntPtr hWnd, Int32 nCmdShow);
'

$Global:PriorityNames = [PSCustomObject]@{ -2 = "Idle"; -1 = "BelowNormal"; 0 = "Normal"; 1 = "AboveNormal"; 2 = "High"; 3 = "RealTime" }

[NoRunspaceAffinity()] # https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_classes?view=powershell-7.4#example-4---class-definition-with-and-without-runspace-affinity
class Device { 
    [String]$Architecture
    [Int64]$Bus
    [UInt16]$Bus_Index
    [UInt16]$Bus_Type_Index
    [UInt16]$Bus_Platform_Index
    [UInt16]$Bus_Vendor_Index
    [PSCustomObject]$CIM
    [System.Version]$CUDAversion
    [Double]$ConfiguredPowerConsumption = 0 # Workaround if device does not expose power consumption
    [PSCustomObject]$CPUfeatures
    [UInt16]$Id
    [UInt16]$Index = 0
    [Int64]$Memory
    [String]$Model
    [Double]$MemoryGiB
    [Double]$MemoryGiBfree
    [String]$Name
    [PSCustomObject]$OpenCL
    [UInt16]$PlatformId = 0
    [UInt16]$PlatformId_Index
    # [PSCustomObject]$PNP
    [Boolean]$ReadPowerConsumption = $false
    # [PSCustomObject]$Reg
    [UInt16]$Slot = 0
    [DeviceState]$State = [DeviceState]::Enabled
    [String]$Status = "Idle"
    [String]$StatusInfo = ""
    [String]$SubStatus
    [String]$Type
    [UInt16]$Type_Id
    [UInt16]$Type_Index
    [UInt16]$Type_PlatformId_Index
    [UInt16]$Type_Slot
    [UInt16]$Type_Vendor_Id
    [UInt16]$Type_Vendor_Index
    [UInt16]$Type_Vendor_Slot
    [String]$Vendor
    [UInt16]$Vendor_Id
    [UInt16]$Vendor_Index
    [UInt16]$Vendor_Slot
}

enum DeviceState { 
    Enabled
    Disabled
    Unsupported
}

[NoRunspaceAffinity()]
class Pool : IDisposable { 
    [Double]$Accuracy
    [String]$Algorithm
    [String]$AlgorithmVariant
    [Boolean]$Available = $true
    [Boolean]$Best = $false
    [Nullable[Int64]]$BlockHeight = $null # DAG block height
    [String]$CoinName
    [String]$Currency
    [Nullable[Double]]$DAGsizeGiB = $null
    [Boolean]$Disabled = $false
    [Double]$EarningsAdjustmentFactor
    [Nullable[UInt16]]$Epoch = $null # DAG epoch
    [Double]$Fee
    [String]$Host
    # [String[]]$Hosts # To be implemented for pool failover
    [String]$Key # Primary key for faster pool updates
    [String]$Name
    [String]$Pass
    [System.Collections.Generic.List[Nullable[UInt16]]]$PoolPorts
    [UInt16]$Port
    [UInt16]$PortSSL
    [String]$PoolURL # Link to pool algorithm web page
    [Double]$Price
    [Double]$Price_Bias
    [Boolean]$Prioritize = $false # derived from BalancesKeepAlive
    [String]$Protocol # ethproxy, ethstratum1, ethstratum2, ethstratumnh, stratum
    [System.Collections.Generic.SortedSet[String]]$Reasons # Why is the pool not available?
    [String]$Region
    [Boolean]$SendHashrate # If true miner will send hashrate to pool
    [String]$SideIndicator
    [Boolean]$SSLselfSignedCertificate
    [Double]$StablePrice
    [DateTime]$Updated
    [String]$User
    [String]$Variant # none, 24h or plus
    [String]$WorkerName
    [Nullable[UInt]]$Workers

    Dispose() { 
        $this = $null
    }
}

[NoRunspaceAffinity()]
class Worker : IDisposable { 
    [Boolean]$Disabled = $false
    [Double]$Earnings = [Double]::NaN
    [Double]$Earnings_Bias = [Double]::NaN
    [Double]$Earnings_Accuracy = [Double]::NaN
    [Double]$Fee = 0
    [Double]$Hashrate = [Double]::NaN
    [Pool]$Pool
    [TimeSpan]$TotalMiningDuration = [TimeSpan]0
    [DateTime]$Updated = [DateTime]::Now.ToUniversalTime()

    Dispose() { 
        $this = $null
    }
}

enum MinerStatus { 
    Disabled
    DryRun
    Failed
    Idle
    Running
    Unavailable
}

[NoRunspaceAffinity()]
class Miner : IDisposable { 
    [UInt16]$Activated
    [TimeSpan]$Active = [TimeSpan]::Zero
    [String[]]$Algorithms = @() # derived from workers, required for GetDataReader & Web GUI
    [String]$API
    [String]$Arguments
    [Boolean]$Available = $true
    [String]$BaseName
    [String]$BaseName_Version
    [String]$BaseName_Version_Device
    [DateTime]$BeginTime # UniversalTime
    [Boolean]$Benchmark = $false # derived from stats
    [Boolean]$Best = $false
    [String]$CommandLine = ""
    [String]$CommandLineLaunched = ""
    [UInt32]$ConhostProcessId = 0
    [UInt32]$ContinousCycle = 0 # Counter, miner has been running continously for n loops
    [Double]$DataCollectInterval = 5 # Seconds, allow fractions of seconds
    [DateTime]$DataSampleTimestamp = 0 # Newest sample
    [System.Collections.Generic.List[String]]$DeviceNames = @() # derived from devices
    [PSCustomObject[]]$Devices
    [Boolean]$Disabled = $false
    [String]$DownloadURL # miner binary download address
    [Double]$Earnings = [Double]::NaN # derived from pool and stats
    [Double]$Earnings_Bias = [Double]::NaN # derived from pool and stats
    [Double]$Earnings_Accuracy = 0 # derived from pool and stats
    [DateTime]$EndTime # UniversalTime
    [System.Collections.Generic.List[String]]$EnvVars = @()
    [Double[]]$Fee = @() # miner fee
    [Double[]]$Hashrates_Live = @()
    [String]$Info
    [Boolean]$IsBenchmarkingOrMeasuring # Set to true when starting miner
    [Boolean]$KeepRunning = $false # do not stop miner even if not best (MinInterval)
    [DateTime]$LastUsed # derived from stats
    [String]$LogFile = "" # path to miner log file
    [Boolean]$MeasurePowerConsumption = $false # derived from stats
    [UInt16]$MinDataSample # for safe hashrate values
    [UInt32]$MinerProcessId = 0
    [String]$MinerURL # access to miner API / web interface
    [String]$Name
    [Boolean]$Optimal = $false
    [String]$Path
    [String]$PrerequisitePath # prerequisite binary path
    [String]$PrerequisiteURL # prerequisite binary download address
    [UInt16]$Port # miner API port
    [Double]$PowerCost = [Double]::NaN
    [Double]$PowerConsumption = [Double]::NaN
    [Double]$PowerConsumption_Live = [Double]::NaN
    [Boolean]$Prioritize = $false # derived from BalancesKeepAlive
    [Int16]$ProcessPriority = -1
    [Double]$Profit = [Double]::NaN
    [Double]$Profit_Bias = [Double]::NaN
    [Boolean]$ReadPowerConsumption = $true
    [System.Collections.Generic.SortedSet[String]]$Reasons = @() # Why is the miner not available?
    [Boolean]$Restart = $false # if true miner will restart at end of cycle
    [String]$SideIndicator
    [MinerStatus]$Status = [MinerStatus]::Idle
    [String]$StatusInfo = ""
    [String]$SubStatus = [MinerStatus]::Idle
    [TimeSpan]$TotalMiningDuration # derived from pool and stats
    [String]$Type
    [DateTime]$Updated # derived from pool update value
    [DateTime]$ValidDataSampleTimestamp = 0
    [String]$Version # miner version
    [UInt16[]]$WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
    [String]$WindowStyle # "minimized": miner window is minimized (default), but accessible; "normal": miner windows are shown normally; "hidden": miners will run as a hidden background task and are not accessible
    [Worker[]]$Workers = @() # derived from pools

    hidden [System.Collections.Generic.List[PSCustomObject]]$Data = @() # To store data samples (speed & power consumtion)
    [System.Management.Automation.Job]$DataReaderJob = $null
    hidden [System.Diagnostics.Process]$Process = $null
    hidden [System.Management.Automation.Job]$ProcessJob = $null
    hidden [DateTime]$StatEnd # UniversalTime
    hidden [DateTime]$StatStart # UniversalTime

    Dispose() { 
        $this = $null
    }

    [String]GetCommandLine() { 
        return "$($this.Path)$($this.GetCommandLineParameters())"
    }

    [String]GetCommandLineParameters() { 
        if (Test-Json [String]$this.Arguments -ErrorAction Ignore) { 
            return ($this.Arguments | ConvertFrom-Json).Arguments
        }
        else { 
            return $this.Arguments
        }
    }

    [String[]]GetProcessNames() { 
        return @(([IO.FileInfo]($this.Path | Split-Path -Leaf)).BaseName)
    }

    hidden [Void]StartDataReader() { 

        $ScriptBlock = { 
            $ScriptBody = "using module .\Includes\Include.psm1"; $Script = [ScriptBlock]::Create($ScriptBody); . $Script

            try { 
                # Load miner API file
                . ".\Includes\MinerAPIs\$($args[0]).ps1"
                $ProgressPreference = "SilentlyContinue"

                # Cannot convert to miner when Workers is present, need to investigate
                $M = ($args[1] | ConvertFrom-Json)
                $Workers = $M.Workers
                $M.PSObject.Properties.Remove("Workers")
                $Miner = $M -as $args[0]
                $Miner | Add-Member Workers $Workers -Force

                Start-Sleep -Seconds 2

                while ($true) { 
                    $LoopEnd = [DateTime]::Now.AddSeconds($Miner.DataCollectInterval)
                    $Miner.GetMinerData()
                    while ([DateTime]::Now -lt $LoopEnd) { Start-Sleep -Milliseconds 50 }
                }
            }
            catch { 
                return $_
            }
            Remove-Variable Miner, LoopEnd -ErrorAction Ignore
        }

        # Start miner data reader
        # Devices property required for GetPowerConsumption/ConfiguredPowerConsumption
        # Workers property required for TeamBlack API
        $ConfigData = @{
            Algorithms             = $this.Algorithms
            DataCollectInterval    = $this.DataCollectInterval
            Devices                = $this.Devices
            Name                   = $this.Name
            Port                   = $this.Port
            ReadPowerConsumption   = $this.ReadPowerConsumption
            Workers                = $this.Workers
        } | ConvertTo-Json -Depth 5 -Compress

        # 2. Escape the path to handle spaces safely
        $CurrentPath = (Get-Location).Path -replace "'", "''"
        $InitScript  = [ScriptBlock]::Create("Set-Location '$CurrentPath'")

        # 3. Spin up the ThreadJob without the common parameter bloat
        $this.DataReaderJob = Start-ThreadJob `
            -Name "$($this.BaseName_Version_Device)_DataReader" `
            -InitializationScript $InitScript `
            -ScriptBlock $ScriptBlock `
            -ArgumentList $this.API, $ConfigData
    }

    hidden [Void]StopDataReader() { 

        $JobData = [PSCustomObject]@{ }

        if ($this.DataReaderJob) { 
            [Void]($this.DataReaderJob | Stop-Job)
            # Get data before removing job
            $JobData = Receive-Job -Job $this.DataReaderJob
            if ($JobData -and $this.Status -eq [MinerStatus]::Running) { $JobData.Where{ $_.Date }.ForEach{ [Void]$this.Data.Add($_) } }
            [Void]($this.DataReaderJob | Remove-Job -Force -ErrorAction Ignore)
            $this.DataReaderJob.Dispose()
            $this.DataReaderJob = $null
        }
    }

    hidden [Void]RestartDataReader() { 
        $this.StopDataReader()
        $this.StartDataReader()
    }

    hidden [Void]StartMining() { 
        if ($this.Arguments -and (Test-Json $this.Arguments -ErrorAction Ignore)) { $this.CreateConfigFiles() }

        if ($this.IsBenchmarkingOrMeasuring) { $this.Data = [System.Collections.Generic.List[PSCustomObject]]@() }

        $this.ContinousCycle = 0
        $this.DataSampleTimestamp = [DateTime]::MinValue
        $this.ValidDataSampleTimestamp = [DateTime]::MinValue

        $this.Hashrates_Live = @($this.Workers.ForEach{ [Double]::NaN })
        $this.PowerConsumption_Live = [Double]::NaN

        if ($this.Status -eq [MinerStatus]::DryRun) { 
            Write-Message -Level Info "Dry run for miner '$($this.Info)'..."
            $this.StatStart = $this.BeginTime = [DateTime]::Now.ToUniversalTime()
            $this.StatusInfo = "$($this.Info) (Dry run)"
            $this.SubStatus = "dryrun"
        }
        else { 
            Write-Message -Level Info "Starting miner '$($this.Info)'..."
            $this.StatusInfo = "$($this.Info) is getting ready"
            $this.SubStatus = "starting"
        }

        $this.Activated ++

        Write-Message -Level Verbose $this.CommandLine
        $this.CommandLineLaunched = $this.CommandLine

        # Log switching information to .\Logs\SwitchingLog.csv
        [PSCustomObject]@{ 
            DateTime                = (Get-Date).ToString("o")
            Action                  = if ($this.Status -eq [MinerStatus]::DryRun) { "DryRun" } else { "Launched" }
            Name                    = $this.Name
            Accounts                = [String]::Join(';', $this.Workers.Pool.User)
            Activated               = $this.Activated
            Algorithms              = [String]::Join(';', $this.Workers.Pool.AlgorithmVariant)
            Benchmark               = $this.Benchmark
            CommandLine             = $this.CommandLineLaunched
            Cycles                  = $null
            DeviceNames             = $this.BaseName_Version_Device.Split('-')[-1]
            Duration                = $null
            Earnings                = $this.Earnings
            Earnings_Bias           = $this.Earnings_Bias
            Hashrates               = $null
            LastDataSample          = $null
            MeasurePowerConsumption = $this.MeasurePowerConsumption
            Pools                   = [String]::Join(';', $this.Workers.Pool.Name)
            Profit                  = $this.Profit
            Profit_Bias             = $this.Profit_Bias
            PowerConsumption        = $null
            Reason                  = ""
            Type                    = $this.Type
        } | Export-Csv -Path ".\Logs\SwitchingLog.csv" -Append -NoTypeInformation

        if ($this.Status -ne [MinerStatus]::DryRun) { 
            $this.ProcessJob = Invoke-CreateProcess -ErrorVariable $null -InformationVariable $null -OutVariable $null -WarningVariable $null -BinaryPath "$PWD\$($this.Path)" -ArgumentList $this.GetCommandLineParameters() -WorkingDirectory (Split-Path "$PWD\$($this.Path)") -WindowStyle $this.WindowStyle -EnvBlock $this.EnvVars -JobName $this.Name -LogFile $this.LogFile -Status $this.StatusInfo

            # Sometimes the process cannot be found instantly, wait max 6 seconds
            $EndLoop = [DateTime]::Now.AddSeconds(6)
            do {
                if ($this.ProcessJob.HasMoreData) { 
                    $JobResult = $this.ProcessJob | Receive-Job -ErrorAction Ignore

                    if ($JobResult -and $JobResult.MinerProcessId) { 
                        $this.ConhostProcessId    = $JobResult.ConhostProcessId
                        $this.DataSampleTimestamp = [DateTime]::MinValue
                        $this.MinerProcessId      = $JobResult.MinerProcessId
                        $this.Process             = [System.Diagnostics.Process]::GetProcessById($JobResult.MinerProcessId)
                        $this.Status              = [MinerStatus]::Running
                        $this.StatStart           = $this.BeginTime = [DateTime]::Now.ToUniversalTime()

                        $this.StartDataReader()
                        break
                    }
                }

                Start-Sleep -Milliseconds 50
            } while ([DateTime]::Now -lt $EndLoop)
        }
    }

    hidden [Void]StopMining() { 

        if ($this.Status -ne [MinerStatus]::Failed) { 
            Write-Message -Level Info "Stopping miner '$($this.Info)'..."
            $this.StatusInfo = "$($this.Info) is stopping..."
        }

        $this.StopDataReader()

        if ($this.ProcessJob) { 
            if ($this.ProcessJob.State -eq "Running") { $this.ProcessJob | Stop-Job -ErrorAction Ignore }
            try { $this.Active += $this.ProcessJob.PSEndTime - $this.ProcessJob.PSBeginTime } catch { if ($Error) { $Error.Remove($Error[0]) } }
            # Jobs are getting removed in core loop (removing here immediately after stopping process may take several seconds)
            $this.ProcessJob.Dispose()
            $this.ProcessJob = $null
        }

        $this.EndTime = $this.StatEnd = [DateTime]::Now.ToUniversalTime()

        if ($this.MinerProcessId) { 
            # Some miners, e.g. HellMiner spawn child process(es) that may need separate killing
            (Get-CimInstance Win32_Process -Filter "ParentProcessId = $($this.MinerProcessId)").ForEach{ 
                if ($_.Name -ne "pwsh.exe") { 
                    # Write-Message -Level Info "Stopping miner subprocess Id $($_.ProcessId): $($_.Name) [$($_.CommandLine)]..."
                    [Void](Stop-Process -Id $_.ProcessId -Force -ErrorAction Ignore)
                }
            }
            # Write-Message -Level Info "Stopping miner process Id $($this.MinerProcessId): $($this.Name) [$($this.CommandLine)]..."
            [Void](Stop-Process -Id $this.MinerProcessId -Force -ErrorAction Ignore)
        }
        if ($this.ConhostProcessId) { 
            if ($ConHostProcess = Get-Process -Id $this.ConhostProcessId -ErrorAction Ignore) { 
                # Write-Message -Level Info "Stopping conhost process Id $($this.ConHostProcessId): $($ConHostProcess.Name) [$($ConHostProcess.CommandLine)]..."
                [Void](Stop-Process -Id $this.ConHostProcessId -Force -ErrorAction Ignore)
            }
        }

        $this.StatusInfo = if ($this.Status -eq [MinerStatus]::Failed) { $this.StatusInfo.Replace("'$($this.Name)' ", "") -replace ".+stopped. " -replace ".+sample.*\) " } else { "" }

        # Log switching information to .\Logs\SwitchingLog
        [PSCustomObject]@{ 
            DateTime                = (Get-Date).ToString("o")
            Action                  = if ($this.Status -eq [MinerStatus]::Failed) { "Failed" } else { "Stopped" }
            Name                    = $this.Name
            Activated               = $this.Activated
            Accounts                = ""
            Algorithms              = ""
            Benchmark               = $this.Benchmark
            CommandLine             = $this.CommandLineLaunched
            Cycles                  = $this.ContinousCycle
            DeviceNames             = $this.BaseName_Version_Device.Split('-')[-1]
            Duration                = "{0:hh\:mm\:ss}" -f ($this.EndTime - $this.BeginTime)
            Earnings                = $this.Earnings
            Earnings_Bias           = $this.Earnings_Bias
            Hashrates               = [String]::Join('&', $this.Workers.Hashrate.ForEach{ $_ | ConvertTo-Hash })
            LastDataSample          = if ($this.Data) { $this.Data[-1] | ConvertTo-Json -Compress } else { "" }
            MeasurePowerConsumption = $this.MeasurePowerConsumption
            Pools                   = ""
            PowerConsumption        = "$($this.PowerConsumption.ToString("N2"))W"
            Profit                  = $this.Profit
            Profit_Bias             = $this.Profit_Bias
            Reason                  = $this.StatusInfo
            Type                    = $this.Type
        } | Export-Csv -Path ".\Logs\SwitchingLog.csv" -Append -NoTypeInformation

        if ($this.Status -eq [MinerStatus]::Failed) { 
            $this.CommandLineLaunched = ""
            $this.Earnings = $this.Earnings_Accuracy = $this.Earnings_Bias = $this.PowerCost = $this.PowerConsumption = $this.PowerConsumption_Live = $this.Profit = $this.Profit_Bias = [Double]::NaN
            $this.Hashrates_Live = @($this.Workers.ForEach{ [Double]::NaN })
            $this.StatusInfo = "Failed: Miner $($this.StatusInfo)"
            $this.SubStatus = "Failed"
            $this.Workers.ForEach{ 
                $_.Disabled            = $false
                $_.Earnings            = [Double]::NaN
                $_.Earnings_Accuracy   = [Double]::NaN
                $_.Earnings_Bias       = [Double]::NaN
                $_.Fee                 = 0
                $_.Hashrate            = [Double]::NaN
                $_.TotalMiningDuration = [TimeSpan]0
            }
        }
        else { 
            $this.Status = [MinerStatus]::Idle
            $this.StatusInfo = "Idle"
            $this.SubStatus = $this.Status
        }
        $this.Data = [System.Collections.Generic.HashSet[PSCustomObject]]::new()
    }

    [MinerStatus]GetStatus() { 

        if ($this.Status -eq [MinerStatus]::Running) { 
            if ($this.ProcessJob.State -eq "Running" -and $this.MinerProcessId) { 
                try { 
                    [Void][System.Diagnostics.Process]::GetProcessById($this.MinerProcessId)
                    return [MinerStatus]::Running
                }
                catch { 
                    if ($Error) { $Error.Remove($Error[0]) }
                }
            }
            return [MinerStatus]::Failed
        }
        else { 
            return $this.Status
        }
    }

    [Void]SetStatus([MinerStatus]$Status) { 
        switch ($Status) { 
            "DryRun" { 
                $this.Status = [MinerStatus]::DryRun
                $this.StartMining()
                break
            }
            "Idle" { 
                $this.StopMining()
                break
            }
            "Running" { 
                $this.StartMining()
                break
            }
            default { 
                $this.Status = [MinerStatus]::Failed
                $this.StopMining()
            }
        }
    }

    [Double]GetPowerConsumption() { 
        $TotalPowerConsumption = [Double]0

        # Read power consumption from HwINFO64 reg key, otherwise use hardconfigured value
        $RegistryData = Get-ItemProperty "HKCU:\Software\HWiNFO64\VSB" -ErrorAction Ignore
        foreach ($Device in $this.Devices) { 
            if ($RegistryEntry = $RegistryData.PSObject.Properties.Where{ $_.Name -like "Label*" -and $_.Value -split " " -contains $Device.Name }) { 
                $TotalPowerConsumption += [Double](($RegistryData.($RegistryEntry.Name -replace "Label", "Value") -split " ")[0])
            }
            else { 
                $TotalPowerConsumption += [Double]$Device.ConfiguredPowerConsumption
            }
        }
        return $TotalPowerConsumption
    }

    [Double[]]CollectHashrate([String]$Algorithm = [String]$this.Algorithm, [Boolean]$Safe = $this.Benchmark) { 
        # Returns an array of two values (safe, unsafe)
        $HashrateAverage = [Double]0
        $HashrateVariance = [Double]0

        $HashrateSamples = @($this.Data.Where{ $_.Hashrate.$Algorithm }) # Do not use 0 valued samples

        $HashrateAverage = ($HashrateSamples.Hashrate.$Algorithm | Measure-Object -Average).Average
        $HashrateVariance = $HashrateSamples.Hashrate.$Algorithm | Measure-Object -Average -Minimum -Maximum | ForEach-Object { if ($_.Average) { ($_.Maximum - $_.Minimum) / $_.Average } }

        if ($Safe) { 
            if ($HashrateSamples.Count -lt 10 -or $HashrateVariance -gt 0.1) { 
                return 0, $HashrateAverage
            }
            else { 
                return ($HashrateAverage * (1 + $HashrateVariance / 2)), $HashrateAverage
            }
        }
        else { 
            return $HashrateAverage, $HashrateAverage
        }
    }

    [Double[]]CollectPowerConsumption([Boolean]$Safe = $this.MeasurePowerConsumption) { 
        # Returns an array of two values (safe, unsafe)
        $PowerConsumptionAverage = [Double]0
        $PowerConsumptionVariance = [Double]0

        $PowerConsumptionSamples = @($this.Data.Where{ $_.PowerConsumption }) # Do not use 0 valued samples

        $PowerConsumptionAverage = ($PowerConsumptionSamples.PowerConsumption | Measure-Object -Average).Average
        $PowerConsumptionVariance = $PowerConsumptionSamples.Powerusage | Measure-Object -Average -Minimum -Maximum | ForEach-Object { if ($_.Average) { ($_.Maximum - $_.Minimum) / $_.Average } }

        if ($Safe) { 
            if ($PowerConsumptionSamples.Count -lt 10 -or $PowerConsumptionVariance -gt 0.1) { 
                return 0, $PowerConsumptionAverage
            }
            else { 
                return ($PowerConsumptionAverage * (1 + $PowerConsumptionVariance / 2)), $PowerConsumptionAverage
            }
        }
        else { 
            return $PowerConsumptionAverage, $PowerConsumptionAverage
        }
    }

    [Void]Refresh([Double]$PowerCostBTCperW, [Hashtable]$Config) { 
        $this.Available = $true
        $this.Benchmark = $false
        $this.Best = $false
        $this.MinDataSample = $Config.MinDataSample

        $this.Prioritize = [Array]::IndexOf($this.Workers.Pool.Prioritize, $true) -ne -1
        $this.ProcessPriority = $Config[($this.Type + "MinerProcessPriority")]

        $Local:ReadPowerConsumption = [Array]::IndexOf($this.Devices.ReadPowerConsumption, $false) -eq -1
        if ($this.ReadPowerConsumption -ne $Local:ReadPowerConsumption) { $this.Restart = $true }
        $this.ReadPowerConsumption = $Local:ReadPowerConsumption

        $this.Reasons = [System.Collections.Generic.SortedSet[String]]::new()

        foreach ($Worker in $this.Workers) { 
            # Drastically faster string concatenation than "$($this.Name)_$($_.Pool.Algorithm)..."
            $StatName = $this.Name + "_" + $Worker.Pool.Algorithm + "_Hashrate"

            if ($Stat = Get-Stat -Name $StatName) { 
                $Worker.Disabled            = $Stat.Disabled
                $Worker.Hashrate            = $Stat.Hour
                $Factor                     = $Stat.Hour * (1 - $Worker.Fee - $Worker.Pool.Fee)
                $Worker.Earnings            = $worker.Pool.Price * $Factor
                $Worker.Earnings_Accuracy   = $Worker.Pool.Accuracy
                $Worker.Earnings_Bias       = $Worker.Pool.Price_Bias * $Factor
                $Worker.TotalMiningDuration = $Stat.Duration
                $Worker.Updated             = $Stat.Updated
            }
            else { 
                $Worker.Disabled            = $false
                $Worker.Earnings            = [Double]::NaN
                $Worker.Earnings_Accuracy   = [Double]::NaN
                $Worker.Earnings_Bias       = [Double]::NaN
                $Worker.Fee                 = 0
                $Worker.Hashrate            = [Double]::NaN
                $Worker.TotalMiningDuration = [TimeSpan]0
            }

            if ([Double]::IsNaN($Worker.Hashrate)) { $this.Benchmark = $true }
        }

        if ($this.Benchmark) { 
            $this.Earnings          = [Double]::NaN
            $this.Earnings_Accuracy = [Double]::NaN
            $this.Earnings_Bias     = [Double]::NaN
        }
        else { 
            $this.Earnings          = $this.Workers[0].Earnings
            $this.Earnings_Bias     = $this.Workers[0].Earnings_Bias
            $this.Earnings_Accuracy = $this.Workers[0].Earnings_Accuracy * $this.Workers[0].Earnings

            if ($this.Workers[1]) { 
                $this.Earnings          += $this.Workers[1].Earnings
                $this.Earnings_Bias     += $this.Workers[1].Earnings_Bias
                $this.Earnings_Accuracy += $this.Workers[1].Earnings_Accuracy * $this.Workers[1].Earnings
            }
            $this.Earnings_Accuracy /= $this.Earnings
        }

        if ($Stat = Get-Stat -Name ($this.Name + "_PowerConsumption")) { 
            $this.MeasurePowerConsumption = $false
            $this.PowerConsumption        = $Stat.Week
            $this.PowerCost               = $Stat.Week * $PowerCostBTCperW
            $this.Profit                  = $this.Earnings - $this.PowerCost
            $this.Profit_Bias             = $this.Earnings_Bias - $this.PowerCost
        }
        else { 
            $this.MeasurePowerConsumption = $this.ReadPowerConsumption
            $this.PowerConsumption        = [Double]::NaN
            $this.PowerCost               = [Double]::NaN
            $this.Profit                  = [Double]::NaN
            $this.Profit_Bias             = [Double]::NaN
        }

        $this.Disabled                  = [Array]::IndexOf($this.Workers.Disabled, $true) -ne -1
        $this.TotalMiningDuration       = $this.Workers[0].TotalMiningDuration
        $this.LastUsed                  = $this.Workers[0].Updated
        $this.Updated                   = $this.Workers[0].Pool.Updated

        if ($this.Workers[1]) { 
            if ($this.Workers[1].TotalMiningDuration -lt $this.TotalMiningDuration) { $this.TotalMiningDuration = $this.Workers[1].TotalMiningDuration }
            if ($this.Workers[1].Updated -lt $this.LastUsed)                        { $this.LastUsed            = $this.Workers[1].Updated }
            if ($this.Workers[1].Pool.Updated -lt $this.Updated)                    { $this.Updated             = $this.Workers[1].Pool.Updated }
        }

        $this.WindowStyle = if ($this.Benchmark -and $Config.MinerWindowStyleNormalWhenBenchmarking) { "normal" } else { $Config.MinerWindowStyle }
    }
}

function Invoke-CreateProcess { 
    # Based on https://github.com/FuzzySecurity/PowerShell-Suite/blob/master/Invoke-CreateProcess.ps1

    param (
        [Parameter (Mandatory = $true)]
        [String]$BinaryPath,
        [Parameter (Mandatory = $false)]
        [String]$ArgumentList = "",
        [Parameter (Mandatory = $false)]
        [String]$WorkingDirectory = "",
        [Parameter (Mandatory = $false)]
        [String[]]$EnvBlock,
        [Parameter (Mandatory = $false)]
        [String]$CreationFlags = 0x00000010, # CREATE_NEW_CONSOLE
        [Parameter (Mandatory = $false)]
        [String]$WindowStyle = "minimized",
        [Parameter (Mandatory = $false)]
        [String]$StartF = 0x00003001, # STARTF_USESHOWWINDOW, STARTF_TITLEISAPPID, STARTF_PREVENTPINNING
        [Parameter (Mandatory = $false)]
        [String]$JobName,
        [Parameter (Mandatory = $false)]
        [String]$LogFile,
        [Parameter (Mandatory = $false)]
        [String]$StatusInfo
    )

    # Cannot use Start-ThreadJob, $ControllerProcess.WaitForExit(250) would not work and miners remain running
    Start-Job -ErrorVariable $null -InformationVariable $null -OutVariable $null -WarningVariable $null -Name $JobName -ArgumentList $BinaryPath, $ArgumentList, $WorkingDirectory, $EnvBlock, $CreationFlags, $WindowStyle, $StartF, $PID, $JobName, $StatusInfo { 
        param ($BinaryPath, $ArgumentList, $WorkingDirectory, $EnvBlock, $CreationFlags, $WindowStyle, $StartF, $ControllerProcessID, $JobName, $StatusInfo)

        # Optimized .NET approach
        try { 
            $ControllerProcess = [System.Diagnostics.Process]::GetProcessById($ControllerProcessID)
        }
        catch { 
            return
        }

        # Define all the structures for CreateProcess
        Add-Type -TypeDefinition @"
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;

[StructLayout(LayoutKind.Sequential)]
public struct PROCESS_INFORMATION
{ 
    public IntPtr hProcess; public IntPtr hThread; public uint dwProcessId; public uint dwThreadId;
}

[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
public struct STARTUPINFO
{ 
    public uint cb; public string lpReserved; public string lpDesktop; [MarshalAs(UnmanagedType.LPUTF8Str)] public string lpTitle;
    public uint dwX; public uint dwY; public uint dwXSize; public uint dwYSize; public uint dwXCountChars;
    public uint dwYCountChars; public uint dwFillAttribute; public uint dwFlags; public short wShowWindow;
    public short cbReserved2; public IntPtr lpReserved2; public IntPtr hStdInput; public IntPtr hStdOutput;
    public IntPtr hStdError;
}

[StructLayout(LayoutKind.Sequential)]
public struct SECURITY_ATTRIBUTES
{ 
    public int length; public IntPtr lpSecurityDescriptor; public bool bInheritHandle;
}

public static class Kernel32
{ 
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool CreateProcess(
        string lpApplicationName, string lpCommandLine, ref SECURITY_ATTRIBUTES lpProcessAttributes,
        ref SECURITY_ATTRIBUTES lpThreadAttributes, bool bInheritHandles, uint dwCreationFlags,
        IntPtr lpEnvironment, string lpCurrentDirectory, ref STARTUPINFO lpStartupInfo,
        out PROCESS_INFORMATION lpProcessInformation);
}
"@

        $ShowWindow = switch ($WindowStyle) { 
            "hidden" { "0x0000"; break } # SW_HIDE
            "normal" { "0x0001"; break } # SW_SHOWNORMAL
            default  { "0x0007" } # SW_SHOWMINNOACTIVE
        }

        # Set local environment
        foreach ($Line in $EnvBlock) { 
            if ($Line -like '*=*') { 
                $Name, $Value = $Line -split '=', 2
                [System.Environment]::SetEnvironmentVariable($Name, $Value, 'Process')
            }
        }
        Remove-Variable Name, value -ErrorAction Ignore

        # StartupInfo struct
        $StartupInfo = [STARTUPINFO]::new()
        $StartupInfo.dwFlags = $StartF # StartupInfo.dwFlag
        $StartupInfo.wShowWindow = $ShowWindow # StartupInfo.ShowWindow
        $StartupInfo.lpTitle = $StatusInfo
        $StartupInfo.cb = [System.Runtime.InteropServices.Marshal]::SizeOf($StartupInfo) # Struct size

        # SECURITY_ATTRIBUTES Struct (Process & Thread)
        $SecAttr = [SECURITY_ATTRIBUTES]::new()
        $SecAttr.Length = [System.Runtime.InteropServices.Marshal]::SizeOf($SecAttr)

        # CreateProcess --> lpCurrentDirectory
        if (-not $WorkingDirectory) { $WorkingDirectory = [IntPtr]::Zero }

        # ProcessInfo struct
        $ProcessInfo = [PROCESS_INFORMATION]::new()

        # Force to use conhost, sometimes miners would get started using windows terminal
        $ConHost = "$($ENV:SystemRoot)\System32\conhost.exe"

        # Call CreateProcess
        [Void][Kernel32]::CreateProcess($ConHost, "$ConHost $BinaryPath$ArgumentList", [ref]$SecAttr, [ref]$SecAttr, $false, $CreationFlags, [IntPtr]::Zero, $WorkingDirectory, [ref]$StartupInfo, [ref]$ProcessInfo)

        # Timing issue, some processes are not immediately available on fast computers
        $EndLoop = [DateTime]::Now.AddSeconds(3)
        do { 
            try { 
                # Optimized .NET approach
                if ($ConhostProcess = [System.Diagnostics.Process]::GetProcessById($ProcessInfo.dwProcessId)) { break }
            }
            catch { 
                Start-Sleep -Milliseconds 50
            }
        } while ([DateTime]::Now -lt $EndLoop)

        $EndLoop = [DateTime]::Now.AddSeconds(3)
        do { 
            if ($MinerProcess = (Get-CimInstance Win32_Process -Filter "ParentProcessId = $($ProcessInfo.dwProcessId)")[0]) { break }
            Start-Sleep -Milliseconds 50
        } while ([DateTime]::Now -lt $EndLoop)
        Remove-Variable EndLoop

        if ($null -eq $MinerProcess.Count) { 
            [PSCustomObject]@{ 
                ConhostProcessId = $ProcessInfo.dwProcessId
                MinerProcessId   = $null
            }
            return
        }

        $MinerProcessId = $MinerProcess.ProcessId
        [PSCustomObject]@{ 
            ConhostProcessId = $ProcessInfo.dwProcessId
            MinerProcessId   = $MinerProcessId
        }

        [Void]$ConhostProcess.Handle
        [Void]$ControllerProcess.Handle
        [Void]$MinerProcess.Handle

        do { 
            if ($ControllerProcess.WaitForExit(100)) { 
                # Kill process in bottom up order
                # Some miners, e.g. HellMiner spawn child process(es) that may need separate killing
                [Void](Get-CimInstance Win32_Process -Filter "ParentProcessId = $MinerProcessId").ForEach{ Stop-Process -Id $_.ProcessId -Force -ErrorAction Ignore }
                [Void](Stop-Process -Id $MinerProcessId -Force -ErrorAction Ignore)
                [Void](Stop-Process -Id $ProcessInfo.dwProcessId -Force -ErrorAction Ignore)
                $MinerProcess = $null
                $ControllerProcess = $null
            }
        } while ($ControllerProcess.HasExited -eq $false)
    }
}

function Start-CoreCycle { 

    if (-not $Global:CoreCycleRunspace) { 
        $Global:CoreCycleRunspace = [RunspaceFactory]::CreateRunspace()
        $Global:CoreCycleRunspace.ApartmentState = "STA"
        $Global:CoreCycleRunspace.Name = "CoreCycle"
        $Global:CoreCycleRunspace.ThreadOptions = "ReuseThread"
        $Global:CoreCycleRunspace.Open()

        $Global:CoreCycleRunspace.SessionStateProxy.SetVariable("Config", $Config)
        $Global:CoreCycleRunspace.SessionStateProxy.SetVariable("Session", $Session)
        $Global:CoreCycleRunspace.SessionStateProxy.SetVariable("Stats", $Stats)
        [Void]$Global:CoreCycleRunspace.SessionStateProxy.Path.SetLocation($Session.MainPath)

        $PowerShell = [PowerShell]::Create()
        $PowerShell.Runspace = $Global:CoreCycleRunspace
        [Void]$Powershell.AddScript("$($Session.MainPath)\Includes\CoreCycle.ps1")
        $Global:CoreCycleRunspace | Add-Member PowerShell $PowerShell
    }

    if ($Global:CoreCycleRunspace.Job.IsCompleted -ne $false) { 
        # Remove stats that have been deleted from disk
        try { 
            if ($StatFiles = (Get-ChildItem -Path "Stats" -File).BaseName) { 
                if ($Stats.Keys) { 
                    (Compare-Object -PassThru $StatFiles $Stats.Keys).Where{ $_.SideIndicator -eq "=>" }.ForEach{ $Stats.Remove($_) }
                }
            }
        }
        catch { if ($Error) { $Error.Remove($Error[0]) } }
        Remove-Variable StatFiles -ErrorAction Ignore

        Clear-Miners
        Clear-Pools
        $Session.Remove("PoolDataCollectedTimeStamp")

        $Global:CoreCycleRunspace | Add-Member Job ($Global:CoreCycleRunspace.PowerShell.BeginInvoke()) -Force
        $Global:CoreCycleRunspace | Add-Member StartTime ([DateTime]::Now.ToUniversalTime()) -Force
    }
}

function Clear-Miners { 

    param (
        [Parameter (Mandatory = $false)]
        [Boolean]$KeepMiners = $false
    )

    # Stop all miners
    foreach ($Miner in $Session.Miners.Where{ $_.ProcessJob -or ($_.Status -eq [MinerStatus]::Running -or $_.Status -eq [MinerStatus]::DryRun) }) { 
        $Miner.SetStatus([MinerStatus]::Idle)
        $Session.Devices.Where{ $Miner.DeviceNames -contains $_.Name }.ForEach{ $_.Status = $Miner.Status; $_.StatusInfo = $Miner.StatusInfo; $_.SubStatus = $Miner.SubStatus }
    }
    Remove-Variable Miner -ErrorAction Ignore

    $Session.WatchdogTimers = [System.Collections.Generic.List[PSCustomObject]]::new()

    if (-not $KeepMiners) { $Session.Miners = [Miner[]]@() }
    $Session.MinersBenchmarkingOrMeasuring            = [Miner[]]@()
    $Session.MinersBest                               = [Miner[]]@()
    $Session.MinersBestPerDevice                      = [Miner[]]@()
    $Session.MinersFailed                             = [Miner[]]@()
    $Session.MinersMissingBinary                      = [Miner[]]@()
    $Session.MinersMissingFirewallRule                = [Miner[]]@()
    $Session.MinersMissingPrerequisite                = [Miner[]]@()
    $Session.MinersNeedingBenchmark                   = [Miner[]]@()
    $Session.MinersNeedingPowerConsumptionMeasurement = [Miner[]]@()
    $Session.MinersOptimal                            = [Miner[]]@()
    $Session.MinersRunning                            = [Miner[]]@()

    $Session.MiningEarnings         = [Double]0
    $Session.MiningPowerConsumption = [Double]0
    $Session.MiningPowerCost        = [Double]0
    $Session.MiningProfit           = [Double]0

    $Session.Remove("MinersUpdatedTimestamp")
}

function Clear-Pools { 

    $Session.Pools            = [Pool[]]@()
    $Session.PoolsAdded       = [Pool[]]@()
    $Session.PoolsBest        = [Pool[]]@()
    $Session.PoolsExpired     = [Pool[]]@()
    $Session.PoolsNew         = [Pool[]]@()
    $Session.PoolsUnavailable = [Pool[]]@()
    $Session.PoolsUpdated     = [Pool[]]@()
    $Session.Remove("PoolsUpdatedTimestamp")
}

function Stop-CoreCycle { 

    if ($Global:CoreCycleRunspace) { 
        if ($Global:CoreCycleRunspace.Job.IsCompleted -eq $false) { 
            $Global:CoreCycleRunspace.PowerShell.Stop()

            if ($Session.Timer) { Write-Message -Level Info "Ending cycle." }
        }

        if ($Session.NewMiningStatus -eq "Idle") { 
            Clear-Pools
            Clear-Miners
        }
        else { 
            Clear-Miners -KeepMiners $true
        }

        $Session.Remove("EndCycleTime")
        $Session.Remove("Timer")

        # Must close runspace after miners were stopped, otherwise methods don't work any longer
        $Global:CoreCycleRunspace.PowerShell.Dispose()
        $Global:CoreCycleRunspace.Close()
        $Global:CoreCycleRunspace.Dispose()

        $Global:CoreCycleRunspace.PSObject.Properties.Remove("Job")
        $Global:CoreCycleRunspace.PSObject.Properties.Remove("PowerShell")
        $Global:CoreCycleRunspace.PSObject.Properties.Remove("StartTime")

        Remove-Variable CoreCycleRunspace -Scope Global
    }
}

function Start-Brain { 

    param (
        [Parameter (Mandatory = $false)]
        [String[]]$Name
    )

    if ([System.IO.Directory]::Exists(".\Brains")) { 

        # Starts Brains if necessary
        $BrainsStarted = @()
        $Name.Where{ $Session.Config.PoolsConfig.$_.BrainConfig -and -not $Session.Brains.$_ }.ForEach{ 
            $BrainScript = ".\Brains\$($_).ps1"
            if ([System.IO.File]::Exists($BrainScript)) { 
                $Session.Brains.$_ = [RunspaceFactory]::CreateRunspace()
                $Session.Brains.$_.ApartmentState = "STA"
                $Session.Brains.$_.Name = "Brain_$($_)"
                $Session.Brains.$_.ThreadOptions = "ReuseThread"
                $Session.Brains.$_.Open()

                $Session.Brains.$_.SessionStateProxy.SetVariable("Config", $Config)
                $Session.Brains.$_.SessionStateProxy.SetVariable("Session", $Session)
                $Session.Brains.$_.SessionStateProxy.SetVariable("Stats", $Stats)
                [Void]$Session.Brains.$_.SessionStateProxy.Path.SetLocation($Session.MainPath)

                $PowerShell = [PowerShell]::Create()
                $PowerShell.Runspace = $Session.Brains[$_]
                $Session.Brains.$_ | Add-Member Job ($Powershell.AddScript($BrainScript).BeginInvoke())
                $Session.Brains.$_ | Add-Member PowerShell $PowerShell
                $Session.Brains.$_ | Add-Member StartTime ([DateTime]::Now.ToUniversalTime())

                $BrainsStarted += $_
            }
        }
        if ($BrainsStarted.Count -gt 0) { Write-Message -Level Info "Pool brain backgound process$(if ($BrainsStarted.Count -ne 1) { "es" }) for $($BrainsStarted -join ", " -replace ",([^,]*)$", " &`$1") started." }
    }
    else { 
        Write-Message -Level Error "Failed to start Pool brain backgound process$(if ($BrainsStarted.Count -ne 1) { "es" }). Directory '.\Brains' is missing."
    }
}

function Stop-Brain { 

    param (
        [Parameter (Mandatory = $false)]
        [String[]]$Name = $Session.Brains.Keys
    )

    if ($Name) { 

        $BrainsStopped = @()

        $Name.Where{ $Session.Brains.$_ }.ForEach{ 
            # Stop Brains
            $Session.Brains.$_.PowerShell.Stop()
            $Session.Brains.$_.PowerShell.Runspace.Dispose()
            $Session.Brains.$_.PowerShell.Dispose()
            $Session.Brains.$_.Close()
            $Session.Brains.$_.Dispose()

            $Session.Brains.$_.PSObject.Properties.Remove("Job")
            $Session.Brains.$_.PSObject.Properties.Remove("PowerShell")
            $Session.Brains.$_.PSObject.Properties.Remove("StartTime")

            $Session.Brains.Remove($_)
            $Session.BrainData.Remove($_)

            $BrainsStopped += $_
        }
        if ($BrainsStopped.Count -gt 0) { 
            Write-Message -Level Info "Pool brain backgound process$(if ($BrainsStopped.Count -ne 1) { "es" }) for $(($BrainsStopped | Sort-Object) -join ", " -replace ",([^,]*)$", " &`$1") stopped."
        }
    }
}

function Start-BalancesTracker { 

    if ([System.IO.Directory]::Exists(".\Balances")) { 
        if (-not $Global:BalancesTrackerRunspace) { 
            $Global:BalancesTrackerRunspace = [RunspaceFactory]::CreateRunspace()
            $Global:BalancesTrackerRunspace.ApartmentState = "STA"
            $Global:BalancesTrackerRunspace.Name = "BalancesTracker"
            $Global:BalancesTrackerRunspace.ThreadOptions = "ReuseThread"
            $Global:BalancesTrackerRunspace.Open()

            $Global:BalancesTrackerRunspace.SessionStateProxy.SetVariable("Config", $Config)
            $Global:BalancesTrackerRunspace.SessionStateProxy.SetVariable("Session", $Session)
            [Void]$Global:BalancesTrackerRunspace.SessionStateProxy.Path.SetLocation($Session.MainPath)

            $PowerShell = [PowerShell]::Create()
            $PowerShell.Runspace = $Global:BalancesTrackerRunspace
            [Void]$Powershell.AddScript("$($Session.MainPath)\Includes\BalancesTracker.ps1")
            $Global:BalancesTrackerRunspace | Add-Member PowerShell $PowerShell
        }
        if ($Global:BalancesTrackerRunspace.Job.IsCompleted -ne $false) { 
            $Global:BalancesTrackerRunspace | Add-Member Job ($Global:BalancesTrackerRunspace.PowerShell.BeginInvoke()) -Force
            $Global:BalancesTrackerRunspace | Add-Member StartTime ([DateTime]::Now.ToUniversalTime()) -Force
            $Session.BalancesTrackerRunning = $true

            Write-Message -Level Info "Balances tracker background process started."
        }
    }
    else { 
        Write-Message -Level Error "Failed to start Balances tracker. Directory '.\Balances' is missing."
    }
}

function Stop-BalancesTracker { 

    if ($Global:BalancesTrackerRunspace) { 
        if ($Global:BalancesTrackerRunspace.Job.IsCompleted -eq $false) { 
            $Global:BalancesTrackerRunspace.PowerShell.Stop()

            $Session.BalancesTrackerRunning = $false

            Write-Message -Level Info "Balances tracker background process stopped."
        }

        $Global:BalancesTrackerRunspace.PowerShell.Dispose()
        $Global:BalancesTrackerRunspace.Close()
        $Global:BalancesTrackerRunspace.Dispose()

        $Global:BalancesTrackerRunspace.PSObject.Properties.Remove("Job")
        $Global:BalancesTrackerRunspace.PSObject.Properties.Remove("PowerShell")
        $Global:BalancesTrackerRunspace.PSObject.Properties.Remove("StartTime")

        Remove-Variable BalancesTrackerRunspace -Scope Global
    }
}

function Get-APIdata { 

    param (
        [Parameter (Mandatory = $true)]
        [String[]]$URL,
        [Parameter (Mandatory = $false)]
        [UInt16]$Timeout = 3,
        [Parameter (Mandatory = $false)]
        [UInt16]$Retries = 3,
        [Parameter (Mandatory = $false)]
        [Uint16[]]$TerminatingStatuscode = @(200, 404),
        [Parameter (Mandatory = $false)]
        [String]$Source
        
    )

    if ($Source) { $Source = "$($Source): " }

    $Handler = [System.Net.Http.HttpClientHandler]::new()
    $Handler.ServerCertificateCustomValidationCallback = [System.Net.Http.HttpClientHandler]::DangerousAcceptAnyServerCertificateValidator # Equivalent to -SkipCertificateCheck
    $HttpClient = [System.Net.Http.HttpClient]::new($Handler)
    $HttpClient.DefaultRequestHeaders.CacheControl = [System.Net.Http.Headers.CacheControlHeaderValue]::Parse("no-cache")
    $HttpClient.DefaultRequestHeaders.UserAgent.ParseAdd("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/66.0.3359.181 Safari/537.36")

    do { 
        try { 
            $CancellationTokenSource = [System.Threading.CancellationTokenSource]::new([TimeSpan]::FromSeconds($Timeout))
            Write-Message -Level Debug "$($Source)Querying '$URL'..."
            $Response = $HttpClient.GetAsync($URL, $CancellationTokenSource.Token).GetAwaiter().GetResult()
            Write-Message -Level Debug "$($Source)Response from '$URL' received."
            if ($Response.StatusCode -in $TerminatingStatuscode) { break }
        }
        catch { 
            if ($Response.StatusCode -in $TerminatingStatuscode) { break }
            Start-Sleep -Seconds $Timeout
        }
        $Retries --
    } while ($Retries -gt 0)

    return @{ 
        Data         = $Response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        ReasonPhrase = $Response.ReasonPhrase
        StatusCode   = [UInt16]$Response.StatusCode
    }
}

function Get-Rate { 

    $RatesCacheFileName = "$($Session.MainPath)\Cache\Rates.json"

    $Session.AllCurrencies = @(@($Session.KryptexCurrencies) + @($Session.Config.FIATcurrency) + @($Session.Config.Wallets.psBase.Keys) + @($Session.Config.ExtraCurrencies) + @($Session.BalancesCurrencies) -replace "mBTC", "BTC") | Where-Object { $_ } | Sort-Object -Unique

    $Headers = @{ "Accept" = "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,image/apng,*/*;q=0.8"; "Cache-Control" = "no-cache" }
    $Useragent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/66.0.3359.181 Safari/537.36"

    # Conmarketcap provides FIAT and crypto currency exchange rates
    $URL = "https://pro-api.coinmarketcap.com/public-api/v2/simple/price?symbol"
    Write-Message -Level Info "Loading crypto currency exchange rates from '$URL'..."
    $APIallowedFailureCount = 3
    do { 
        try { Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri "$URL=$($Session.AllCurrencies -join ",")&convert=USD" -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null } catch { if ($Error) { $Error.Remove($Error[0]) } }
        $APIallowedFailureCount --
        if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
    } until (($APIerror.Message -and ($APIerror.Message | ConvertFrom-Json).status.error_code -eq 1022) -or $APIallowedFailureCount -eq 0 -or $APIdata.StatusCode -in @(200, 404, 429) -or $APIerror.Message -eq "The response ended prematurely. (ResponseEnded)")

    if ($APIerror) { 
        Remove-Variable APIerror -ErrorAction Ignore
        # Write-Message -Level Error "Get-Rate: Query to '$URL' failed ($(($APIerror.Message | ConvertFrom-Json).status.error_message))"
    }
    elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CoinMarketCapPriceSymbol = ($APIdata.Content | ConvertFrom-Json).data)) { 
        $Rates = [System.Collections.SortedList]@{ USD = [System.Collections.SortedList]@{ "USD" = 1 } }
        $CoinMarketCapPriceSymbol.ForEach{ $Rates.USD.($_.Symbol) = 1 / [Double]($_.Quotes.Where{ $_.symbol -eq "USD" }.price) } 
    }
    Remove-Variable APIdata, APIerror, CoinMarketCapPriceSymbol -ErrorAction Ignore

    $Session.RatesMissingCurrencies = Compare-Object @($Rates.USD.Keys | Select-Object) @($Session.AllCurrencies | Select-Object) -PassThru
    if ($Session.RatesMissingCurrencies) { 
        # Get FIAT currency exchange rates (Base = USD)
        # The API returns rates as 1 USD = X FIAT. So Price_in_USD = 1 / Rate
        $URL = "https://api.exchangerate.fun/latest"
        Write-Message -Level Info "Loading FIAT currency exchange rates from '$URL'..."
        $APIallowedFailureCount = 3
        do { 
            try { Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null } catch { if ($Error) { $Error.Remove($Error[0]) } }
            $APIallowedFailureCount --
            if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
        } until ($APIdata.StatusCode -in @(200, 404) -or $APIerror.Message -eq "The response ended prematurely. (ResponseEnded)" -or $APIallowedFailureCount -eq 0)

        if ($APIerror) { 
            Remove-Variable APIerror -ErrorAction Ignore
            # Write-Message -Level Error "Get-Rate: Query to '$URL' failed ($($APIerror.Message))"
        }
        elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($FIATexchangeRates = ($APIdata.Content | ConvertFrom-Json).rates)) { 
            if (-not $Rates.USD) { $Rates = [System.Collections.SortedList]@{ USD = [System.Collections.SortedList]@{ "USD" = 1 } } }
            foreach ($Currency in ($Session.RatesMissingCurrencies.Where{ $FIATexchangeRates.$_ -and $_ -ne "USD" -and -not $Rates.USD.$_ })) { 
                $Rates.USD.$Currency = [Double]$FIATexchangeRates.$Currency
            }
            Remove-Variable Currency -ErrorAction Ignore
        }
    }

    $Session.RatesMissingCurrencies = Compare-Object @($Rates.USD.Keys | Select-Object) @($Session.AllCurrencies | Select-Object) -PassThru
    if ($Session.RatesMissingCurrencies) { 
        # Use coinlore as secondary currency exchange rate source
        # Assets does not contain price information
        $URL = "https://api.coinlore.net/api/assets"
        Write-Message -Level Info "Loading crypto currency exchange rates from '$URL'..."
        $APIallowedFailureCount = 3
        do { 
            try { Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null } catch { if ($Error) { $Error.Remove($Error[0]) } }
            $APIallowedFailureCount --
            if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
        } until ($APIdata.StatusCode -in @(200, 404) -or $APIerror.Message -eq "The response ended prematurely. (ResponseEnded)" -or $APIallowedFailureCount -eq 0)

        if ($APIerror) { 
            Remove-Variable APIerror -ErrorAction Ignore
            # Write-Message -Level Error "Get-Rate: Query to '$URL' failed ($($APIerror.Message))"
        }
        elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CoinloreAssetsData = ($APIdata.Content | ConvertFrom-Json).data)) { 
            if ($RelevantIDs = $CoinloreAssetsData.Where{ $_.symbol -in $Session.AllCurrencies}.id) { 
                $URL = "https://api.coinlore.net/api/ticker"
                # Get price information
                $APIallowedFailureCount = 3
                do { 
                    try { Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri "$URL/?id=$(($RelevantIDs | Sort-Object -Unique) -join ',')" -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null } catch { if ($Error) { $Error.Remove($Error[0]) } }
                    $APIallowedFailureCount --
                    if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
                } until ($APIdata.StatusCode -in @(200, 404) -or $APIerror.Message -eq "The response ended prematurely. (ResponseEnded)" -or $APIallowedFailureCount -eq 0)

                if ($APIerror) { 
                    # Write-Message -Level Error "Get-Rate: Query to '$URL' failed ($($APIerror.Message))"
                }
                elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CoinloreTicker = $APIdata.Content | ConvertFrom-Json)) { 
                    if (-not $Rates.USD) { $Rates = [System.Collections.SortedList]@{ USD = [System.Collections.SortedList]@{ "USD" = 1 } } }
                    $CoinloreTicker.ForEach{ 
                        if (-not $Rates.USD.($_.symbol)) { $Rates.USD.($_.symbol) = [Double](1 / $_.price_usd) }
                    }
                }
            }
        }
        Remove-Variable APIdata, APIerror, CoinloreAssetsData, CoinloreTicker, RelevantIDs, URL -ErrorAction Ignore
    }

    $Session.RatesMissingCurrencies = Compare-Object @($Rates.USD.Keys | Select-Object) @($Session.AllCurrencies | Select-Object) -PassThru
    if ($Session.RatesMissingCurrencies) { 
        if ($Session.Config.FIATcurrency -in $Session.RatesMissingCurrencies) { 
            $FallbackCurrency = @(@($Session.Config.ExtraCurrencies) + @("USD")).Where{ $_ -in $Session.FIATcurrencies.Keys -and $Rates.$_ }[0]
            Write-Message -Level Warn "APIs do not provide exchange rate for configured main FIAT currency $($Session.Config.FIATcurrency) ($($Session.FIATcurrencies.($Session.Config.FIATcurrency))). Using $FallbackCurrency ($($Session.FIATcurrencies.$FallbackCurrency)) as fallback."
            $Session.Config.FIATcurrency = $FallbackCurrency
            Remove-Variable FallbackCurrency
        }
    }

    # Need at least USD/BTC conversion rates
    if ($Rates.USD.BTC) {
        $Currencies = $Rates.USD.Keys
        # Add mBTC
        if ($Session.Config.UsemBTC) { 
            $Currencies += "mBTC"
            $Rates.USD."mBTC" = [Double]($Rates.USD.BTC * 1000)
        }

        $Rates.USD.Keys.Where{ $_ -ne "USD" }.ForEach{ 
            $Currency = $_
            $Rates.$Currency = [System.Collections.SortedList]@{ }
            $Rates.USD.Keys.ForEach{ 
                $Rates.$Currency.$_ = [Double]($Rates.USD.$_ / $Rates.USD.$Currency)
            }
        }
        Remove-Variable Currency -ErrorAction Ignore

        Write-Message -Level Verbose "Loaded FIAT and crypto currency exchange rates.$(if ($Session.RatesMissingCurrencies) { " APIs do not provide rates for $($Session.RatesMissingCurrencies -join ", " -replace ",([^,]*)$", " &`$1"). $($Session.Branding.ProductLabel) cannot calculate the FIAT or BTC value for $(if ($Session.RatesMissingCurrencies.Count -ne 1) { "these currencies" } else { "this currency" })." })"
        $Session.Rates = $Rates
        $Session.RefreshTimestamp = (Get-Date -Format "G")
        $Session.RatesUpdated = [DateTime]::Now.ToUniversalTime()
        $Session.Rates | ConvertTo-Json -Depth 5 | Out-File -LiteralPath $RatesCacheFileName -Force -ErrorAction Ignore
        Remove-Variable Currencies, Rates -ErrorAction Ignore
    }

    if (-not $Session.Rates.USD) { 
        $RatesCache = ([System.IO.File]::ReadAllLines($RatesCacheFileName) | ConvertFrom-Json -AsHashtable -ErrorAction Ignore)

        if ($RatesCache.PSObject.Properties.Name) { 
            $Session.Rates = $RatesCache
            Write-Message -Level Warn "Could not load crypto exchange rates. Using cached data from $((Get-Item -Path $RatesCacheFileName).LastWriteTime)."
        }
        else { 
            Write-Message -Level Warn "Could not load crypto currency exchange rates."
        }
        Remove-Variable RatesCacheFileName

        # Trigger next attempt 1 minute before 'normal' refresh
        $Session.RatesUpdated = [DateTime]::Now.ToUniversalTime().AddMinutes($Session.Config.RatesUpdateInterval - 1)
    }
}

function Write-Message { 

    param (
        [Parameter (Mandatory = $true, ValueFromPipeline = $true)]
        [String]$Message,
        [Parameter (Mandatory = $false)]
        [String]$Level = "Info",
        [Parameter (Mandatory = $false)]
        [Boolean]$Console = $true
    )

    $Config = $Session.Config
    if (-not $Config.Keys.Count -or $Config.LogLevel.Contains($Level)) { 

        if ($Message.Contains("`n") -or $Message.Contains("<br>") -or $Message.Contains("&ensp;")) { 
            $Message = $Message -replace "`n|(?:<br>)+|(?:&ensp;)+", " "
        }

        if ($Console -and ($Host.Name -eq "ConsoleHost" -or $Host.Name -eq "Visual Studio Code Host")) { 

            switch ($Level) { 
                "Debug"   { Write-Host $Message -ForegroundColor "Blue"    -NoNewline; break }
                "Error"   { Write-Host $Message -ForegroundColor "Red"     -NoNewline; break }
                "Info"    { Write-Host $Message -ForegroundColor "White"   -NoNewline; break }
                "MemDbg"  { Write-Host $Message -ForegroundColor "Cyan"    -NoNewline; break }
                "Verbose" { Write-Host $Message -ForegroundColor "Yellow"  -NoNewline; break }
                "Warn"    { Write-Host $Message -ForegroundColor "Magenta" -NoNewline }
            }
            $Session.CursorPosition = $Host.UI.RawUI.CursorPosition
            Write-Host ""
        }

        $PaddedLevel = $Level.PadRight(7)
        $FormattedMessage = "[$PaddedLevel] $(([DateTime]::Now).ToString("yyyy-MM-dd HH:mm:ss")) $Message"

        if ($null -ne $Session.TextBoxSystemLog) { 
            $SelectionLength = $Session.TextBoxSystemLog.SelectionLength
            $SelectionStart = $Session.TextBoxSystemLog.SelectionStart

            # Keep only 200 lines, more lines impact performance
            if ($Session.TextBoxSystemLog.Lines.Count -gt 200) { 
                $TextLength = $Session.TextBoxSystemLog.TextLength

                $FirstLineIndexToKeep = $Session.TextBoxSystemLog.GetFirstCharIndexFromLine(50)
                if ($FirstLineIndexToKeep -gt 0) { 
                    $Session.TextBoxSystemLog.Select(0, $FirstLineIndexToKeep)
                    $Session.TextBoxSystemLog.SelectedText = "" # Drops the lines instantly at the Win32 API level
                    $SelectionStart += ($Session.TextBoxSystemLog.TextLength - $TextLength)
                }
            }

            $Session.TextBoxSystemLog.AppendText("`r`n$FormattedMessage")

            if ($SelectionLength -and $SelectionStart -ge 0) { 
                $Session.TextBoxSystemLog.Select($SelectionStart, $SelectionLength)
            }
        }

        # Get mutex. Mutexes are shared across all threads and processes.
        # This lets us ensure only one thread is trying to write to the file at a time.
        $Mutex = [System.Threading.Mutex]::new($false, "$($Session.Branding.ProductLabel)_LogFile")

        # Attempt to aquire mutex, waiting up to 1 second if necessary
        if ($Mutex.WaitOne(1000)) { 
            try { 
                $Session.LogFile = "$($Session.MainPath)\Logs\$($Session.Branding.ProductLabel)_$(Get-Date -Format "yyyy-MM-dd").log"
                [System.IO.File]::AppendAllText($Session.LogFile, $FormattedMessage + [System.Environment]::NewLine)
            }
            catch { if ($Error) { $Error.Remove($Error[0]) } }
            $Mutex.ReleaseMutex()
        }

        $Mutex.Dispose()
    }
}

function Get-TimeSince { 
    # Show friendly time since in days, hours, minutes and seconds

    param (
        [Parameter (Mandatory = $true)]
        [DateTime]$TimeStamp
    )

    $TimeSpan = New-TimeSpan -Start $TimeStamp -End ([DateTime]::Now)
    $TimeSince = ""

    if ($TimeSpan.Days -ge 1)    { $TimeSince = "{0:n0} day$(if ($TimeSpan.Days -ne 1) { "s" })" -f $TimeSpan.Days }
    if ($TimeSpan.Hours -ge 1)   { $TimeSince = "$TimeSince {0:n0} hour$(if ($TimeSpan.Hours -ne 1) { "s" })" -f $TimeSpan.Hours }
    if ($TimeSpan.Minutes -ge 1) { $TimeSince = "$TimeSince {0:n0} minute$(if ($TimeSpan.Minutes -ne 1) { "s" })" -f $TimeSpan.Minutes }
    if ($TimeSpan.Seconds -ge 1) { $TimeSince = "$TimeSince {0:n0} second$(if ($TimeSpan.Seconds -ne 1) { "s" })" -f $TimeSpan.Seconds }
    $TimeSince = if ($TimeSince) { "$TimeSince ago" } else { "just now" }

    return $TimeSince
}

function Merge-Hashtable { 

    param (
        [Parameter (Mandatory = $true)]
        [Object]$HT1,
        [Parameter (Mandatory = $true)]
        [Object]$HT2,
        [Parameter (Mandatory = $false)]
        [Boolean]$Unique = $false
    )

    $HT1 = [System.Collections.SortedList]::New($HT1, [StringComparer]::OrdinalIgnoreCase)
    $HT2 = [System.Collections.SortedList]::New($HT2, [StringComparer]::OrdinalIgnoreCase)

    $HT2.Keys.ForEach{ 
        if ($HT1.$_) { 
            if ($HT1.$_.GetType().Name -eq "Array" -or $HT1.$_.GetType().BaseType -match "array|System\.Array") { 
                if ($HT2.$_) { 
                    $HT1.$_ += $HT2.$_
                    if ($Unique) { $HT1.$_ = ($HT1.$_ | Sort-Object -Unique) -as [Array] }
                }
            }
            if ($HT1.$_.GetType().Name -eq "OrderedHashtable" -or $HT1.$_.GetType().BaseType -match "hashtable|System\.Collections\.Hashtable") { 
                $HT1[$_] = Merge-Hashtable -HT1 $HT1[$_] -HT2 $HT2.$_ -Unique $Unique
            }
        }
        else { 
            $HT1.$_ = $HT2.$_ -as $HT2.$_.GetType()
        }
    }

    return $HT1
}

function Update-ConfigFile { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$ConfigFile
    )

    $Session.ConfigurationHasChangedDuringUpdate = @()

    # NiceHash Internal is no longer available as of November 12, 2024
    if ($Config.PoolName -contains "NiceHash") { 
        if ($null -ne $Config.NiceHashWalletIsInternal -and -not $Config.NiceHashWalletIsInternal) { 
            Write-Message -Level Warn "Configuration changed during update (BalancesTrackerExcludePools 'NiceHash [External]' removed - to mine with NiceHash you must register)."
            $Session.ConfigurationHasChangedDuringUpdate += "- Pool 'NiceHash' [External] removed"
            $Config.PoolName = $Config.PoolName -notmatch "NiceHash"
            $Config.Remove("NiceHashWallet")
        }
    }
    $Config.Remove("NiceHashWalletIsInternal")

    # ZPool24hr & ZPoolPlus removed in v6.9.14
    if ($Config.PoolName -match "ZPool24hr|ZPoolPlus") { 
        Write-Message -Level Warn "Configuration changed during update (Pool 'ZPool24hr' & 'ZPoolPlus' removed)."
        $Session.ConfigurationHasChangedDuringUpdate += "- Pool 'ZPool24hr' & 'ZPoolPlus' removed"
        $Config.PoolName = $Config.PoolName -replace "ZPool24hr|ZPoolPlus", "ZPool"
    }

    $Config.Remove("NiceHashWalletIsInternal")
    # WorkerName must not contain '.'
    if ($Config.WorkerName -match "\.") { 
        $Config.WorkerName = $Config.WorkerName -replace "\."
        $Session.ConfigurationHasChangedDuringUpdate += "- WorkerName adjusted (no '.' allowed)"
    }

    # Removed pools
    ("AHashPool", "BlockMasters", "HiveOn", "MiningPoolHub", "NLPool", "ProHashing", "ZergPool").ForEach{ 
        if ($Config.PoolName -like "$_*") { 
            Write-Message -Level Warn "Configuration changed during update (Pool '$($Config.PoolName -like "$_*" -join "'; '" -replace ",([^,]*)$", " &`$1")' removed)."
            $Session.ConfigurationHasChangedDuringUpdate += "- Pool '$($Config.PoolName -like "$_*" -join "; ")' removed"
            $Config.PoolName = $Config.PoolName -notlike "$_*"
        }
        if ($Config.BalancesTrackerExcludePools -like "$_*") { 
            Write-Message -Level Warn "Configuration changed during update (BalancesTrackerExcludePools '$($Config.BalancesTrackerExcludePools -like "$_*" -join "'; '" -replace ",([^,]*)$", " &`$1")' removed)."
            $Session.ConfigurationHasChangedDuringUpdate += "- BalancesTrackerExcludePools '$($Config.BalancesTrackerExcludePools -like "$_*" -join "; ")' removed"
            $Config.BalancesTrackerExcludePools = $Config.BalancesTrackerExcludePools -notlike "$_*"
        }
    }

    # Available regions have changed
    if ((Get-Region $Config.Region -List) -notcontains $Config.Region) { 
        $OldRegion = $Config.Region
        # Write message about new mining regions
        $Config.Region = switch ($OldRegion) { 
            "Brazil"       { "USA West"; break }
            "Europe East"  { "Europe"; break }
            "Europe North" { "Europe"; break }
            "India"        { "Asia"; break }
            "US"           { "USA West"; break }
            default        { "Europe" }
        }
        Write-Message -Level Warn "Available mining locations have changed during update ($OldRegion -> $($Config.Region))".
        $Session.ConfigurationHasChangedDuringUpdate += "- Available mining locations have changed ($OldRegion -> $($Config.Region))"
        Remove-Variable OldRegion
    }

    # Changed config items
    ($Config.GetEnumerator().Name | Sort-Object).ForEach{ 
        switch ($_) { 
            # To replace a configuration item: 
            # "OldConfigItemName" { $Config.NewConfigItemName = $Config.$_; $Config.Remove($_) }
            "BalancesShowInMainCurrency"     { $Config.BalancesShowInFIATcurrency     = $Config.$_; $Config.Remove($_); break }
            "ExcludeMinerName"               { $Config.$_                             = $Config.$_ -replace '^-'; break }
            "LogBalanceAPIResponse"          { $Config.BalancesTrackerLogAPIResponse  = $Config.$_; $Config.Remove($_); break }
            "LogToScreen"                    { $Config.LogLevel                       = $Config.$_; $Config.Remove($_); break }
            "MainCurrency"                   { $Config.FIATcurrency                   = $Config.$_; $Config.Remove($_); break }
            "PoolAllowedPriceIncreaseFactor" { $Config.PoolAllowedPriceChangeFactor   = $Config.$_; $Config.Remove($_); break }
            "PowerConsumptionIdleSystemW"    { $Config.PowerConsumptionIdleSystem     = $Config.$_; $Config.Remove($_); break }
            "ShowAccuracy"                   { $Config.ShowColumnAccuracy             = $Config.$_; $Config.Remove($_); break }
            "ShowAccuracyColumn"             { $Config.ShowColumnAccuracy             = $Config.$_; $Config.Remove($_); break }
            "ShowAllOptimalMiners"           { $Config.ShowAllOptimalMiners           = $Config.$_; $Config.Remove($_); break }
            "ShowCoinName"                   { $Config.ShowColumnCoinName             = $Config.$_; $Config.Remove($_); break }
            "ShowCoinNameColumn"             { $Config.ShowColumnCoinName             = $Config.$_; $Config.Remove($_); break }
            "ShowCurrency"                   { $Config.ShowColumnCurrency             = $Config.$_; $Config.Remove($_); break }
            "ShowCurrencyColumn"             { $Config.ShowColumnCurrency             = $Config.$_; $Config.Remove($_); break }
            "ShowEarning"                    { $Config.ShowColumnEarnings             = $Config.$_; $Config.Remove($_); break }
            "ShowEarningColumn"              { $Config.ShowColumnEarnings             = $Config.$_; $Config.Remove($_); break }
            "ShowEarningBias"                { $Config.ShowColumnEarningsBias         = $Config.$_; $Config.Remove($_); break }
            "ShowEarningBiasColumn"          { $Config.ShowColumnEarningsBias         = $Config.$_; $Config.Remove($_); break }
            "ShowHashrate"                   { $Config.ShowColumnHashrate             = $Config.$_; $Config.Remove($_); break }
            "ShowHashrateColumn"             { $Config.ShowColumnHashrate             = $Config.$_; $Config.Remove($_); break }
            "ShowMinerFee"                   { $Config.ShowColumnMinerFee             = $Config.$_; $Config.Remove($_); break }
            "ShowMinerFeeColumn"             { $Config.ShowColumnMinerFee             = $Config.$_; $Config.Remove($_); break }
            "ShowPoolFee"                    { $Config.ShowColumnPoolFee              = $Config.$_; $Config.Remove($_); break }
            "ShowPoolFeeColumn"              { $Config.ShowColumnPoolFee              = $Config.$_; $Config.Remove($_); break }
            "ShowProfit"                     { $Config.ShowColumnProfit               = $Config.$_; $Config.Remove($_); break }
            "ShowProfitColumn"               { $Config.ShowColumnProfit               = $Config.$_; $Config.Remove($_); break }
            "ShowProfitBias"                 { $Config.ShowColumnProfitBias           = $Config.$_; $Config.Remove($_); break }
            "ShowProfitBiasColumn"           { $Config.ShowColumnProfitBias           = $Config.$_; $Config.Remove($_); break }
            "ShowPowerConsumption"           { $Config.ShowColumnPowerConsumption     = $Config.$_; $Config.Remove($_); break }
            "ShowPowerConsumptionColumn"     { $Config.ShowColumnPowerConsumption     = $Config.$_; $Config.Remove($_); break }
            "ShowPowerCost"                  { $Config.ShowColumnPowerCost            = $Config.$_; $Config.Remove($_); break }
            "ShowPowerCostColumn"            { $Config.ShowColumnPowerCost            = $Config.$_; $Config.Remove($_); break }
            "ShowPoolBalances"               { $Config.ShowColumnPoolBalances         = $Config.$_; $Config.Remove($_); break }
            "ShowPoolBalancesColumn"         { $Config.ShowColumnPoolBalances         = $Config.$_; $Config.Remove($_); break }
            "ShowUser"                       { $Config.ShowColumnUser                 = $Config.$_; $Config.Remove($_); break }
            "ShowUserColumn"                 { $Config.ShowColumnUser                 = $Config.$_; $Config.Remove($_); break }
            "UnrealMinerEarningFactor"       { $Config.UnrealisticMinerEarningsFactor = $Config.$_; $Config.Remove($_); break }
            "UnrealPoolPriceFactor"          { $Config.UnrealisticPoolPriceFactor     = $Config.$_; $Config.Remove($_); break }

            # Remove unsupported config items
            default { if ($_ -notin @(@($Session.AllCommandLineParameters.psBase.Keys) + @("CryptoCompareAPIKeyParam") + @("DryRun") + @("PoolsConfig"))) { $Config.Remove($_) } }
        }
    }

    if (-not $Session.FreshConfig) { 
        $Config.ConfigFileVersion = $Session.Branding.Version.ToString()
        Write-Configuration -Config $Config
        $Message = "Updated configuration file '$($Session.ConfigFile.Replace("$(Convert-Path ".\")\", ".\"))' to version $($Session.Branding.Version.ToString())."
        if ($Host.Name -match "ConsoleHost|Visual Studio Code Host") { $CursorPosition = $Host.UI.RawUI.CursorPosition }
        Write-Message -Level Verbose $Message
        if ($Host.Name -match "ConsoleHost|Visual Studio Code Host") { 
            try { 
                [Console]::SetCursorPosition($CursorPosition.X + $Message.length, $CursorPosition.y)
                Write-Host " ✔" -ForegroundColor Green
            } catch { if ($Error) { $Error.Remove($Error[0]) } }
        }
    }
}

function Write-Configuration { 

    param (
        [Parameter (Mandatory = $true)]
        [PSCustomObject]$Config
    )

    [Void][System.IO.Directory]::CreateDirectory([System.IO.Path]::Combine($PWD.Path, "Config"))

    if ([System.IO.File]::Exists($Session.ConfigFile)) { 
        Copy-Item -Path $Session.ConfigFile -Destination "$($Session.ConfigFile)_$(Get-Date -Format "yyyy-MM-dd_HH-mm-ss").backup"
        Get-ChildItem -Path "$($Session.ConfigFile)_*.backup" -File | Sort-Object -Property LastWriteTime | Select-Object -SkipLast 10 | Remove-Item -Force -Recurse # Keep 10 backup copies
    }

    $NewConfig = $Config.Clone()

    $NewConfig.Remove("ConfigFile")
    $NewConfig.Remove("PoolsConfig")

    $Session.FreshConfig = $false

    # Get mutex. Mutexes are shared across all threads and processes.
    # This lets us ensure only one thread is trying to write to the file at a time.
    $Mutex = [System.Threading.Mutex]::new($false, "$($Session.Branding.ProductLabel)_ConfigFile")

    # Attempt to aquire mutex, waiting up to 1 second if necessary
    if ($Mutex.WaitOne(1000)) { 
        "// This file was generated by $($Session.Branding.ProductLabel) v$($Session.Branding.Version) on $((Get-Date).ToString())`n// $($Session.Branding.ProductLabel) will automatically add / convert / rename / update new settings when updating to a new version`n$($NewConfig | ConvertTo-Json -Depth 10)" | Out-File -LiteralPath $Session.ConfigFile -Force
        $Mutex.ReleaseMutex()
    }

    $Mutex.Dispose()
}

function Edit-File { 
    # Opens file in notepad. Notepad will remain in foreground until closed.
    param (
        [Parameter (Mandatory = $false)]
        [String]$FileName
    )

    $FileWriteTime = (Get-Item -LiteralPath $FileName).LastWriteTime

    if ($FileName -eq $Session.PoolsConfigFile.Replace($PWD, ".")) { 
        if ([System.IO.File]::Exists($Session.PoolsConfigFile)) { 
            Copy-Item -Path $Session.PoolsConfigFile -Destination "$($Session.PoolsConfigFile)_$(Get-Date -Format "yyyy-MM-dd_HH-mm-ss").backup"
            Get-ChildItem -Path "$($Session.PoolsConfigFile)_*.backup" -File | Sort-Object -Property LastWriteTime | Select-Object -SkipLast 10 | Remove-Item -Force -Recurse # Keep 10 backup copies
        }
        else { 
            Copy-Item -LiteralPath "$PWD\Data\PoolsConfig-Template.json" -Destination $FileName -ErrorAction Ignore
        }
    }

    if ($FileName -eq $Session.ConfigFile.Replace($PWD, ".")) { 
        if ([System.IO.File]::Exists($Session.ConfigFile)) { 
            Copy-Item -Path $Session.ConfigFile -Destination "$($Session.ConfigFile)_$(Get-Date -Format "yyyy-MM-dd_HH-mm-ss").backup"
            Get-ChildItem -Path "$($Session.ConfigFile)_*.backup" -File | Sort-Object -Property LastWriteTime | Select-Object -SkipLast 10 | Remove-Item -Force -Recurse # Keep 10 backup copies
        }
    }

    if (-not ($NotepadProcessId = (Get-CimInstance Win32_Process).Where{ $_.CommandLine -like "*\Notepad.exe* $($FileName)" }[0].ProcessId)) { 
        $NotepadProcessId = (Start-Process -FilePath Notepad.exe -ArgumentList $FileName -PassThru).Id
    }

    # Check if the window is not already in foreground
    $FGWindowPid = [IntPtr]::Zero
    while (Get-Process -Id $NotepadProcessId) { 
        try { 
            if ($MainWindowHandle -le 0) { $MainWindowHandle = (Get-Process -Id $NotepadProcessId -ErrorAction Ignore).MainWindowHandle }
            if ($MainWindowHandle -le 0) { $MainWindowHandle = (Get-Process).Where{ $_.Parent.Id -eq $NotepadProcessId }.MainWindowHandle }

            [Void][Win32]::GetWindowThreadProcessId([Win32]::GetForegroundWindow(), [ref]$FGWindowPid)
            if ($NotepadProcessId -ne $FGWindowPid) { 
                if ([Win32]::GetForegroundWindow() -ne $MainWindowHandle) { 
                    [Void][Win32]::ShowWindowAsync($MainWindowHandle, 6) # SW_MINIMIZE
                    [Void][Win32]::ShowWindowAsync($MainWindowHandle, 9) # SW_RESTORE
                }
            }
            Start-Sleep -Milliseconds 100
        }
        catch { 
            if ($Error) { $Error.Remove($Error[0]) }
        }
    }
    if ((Get-Item -Path $FileName).LastWriteTime -gt $FileWriteTime) { 
        if (($FileName -eq $Session.PoolsConfigFile.Replace($PWD, ".")) -or ($FileName -eq $Session.ConfigFile.Replace($PWD, "."))) { 
            Write-Message -Level Verbose "Configuration saved to '$FileName'. It will become fully active in the next cycle."
            "Configuration saved to '$FileName'.`nIt will become active in the next cycle."
        }
    }
    else { 
        "No changes to '$FileName' were made."
    }
    Remove-Variable FGWindowPid, FileName, FileWriteTime, MainWindowHandle, NotepadProcessId -ErrorAction Ignore
}

function Sort-ComplexObject {
    [CmdletBinding()]
    param (
        [Parameter(ValueFromPipeline)]
        $InputObject
    )

    process {
        if ($null -eq $InputObject) {
            return $null
        }

        # 1. Handle Arrays / Collections (excluding strings and hashtables)
        if ($InputObject -is [System.Collections.IEnumerable] -and $InputObject -isnot [String] -and $InputObject -isnot [Hashtable]) {
            $SortedCollection = foreach ($Item in $InputObject) {
                Sort-ComplexObject -InputObject $Item
            }
            return , $SortedCollection # Unary comma preserves array wrapping
        }

        # 2. Handle Hashtables
        if ($InputObject -is [Hashtable]) {
            $SortedHash = [Ordered]@{ }
            foreach ($Key in ($InputObject.Keys | Sort-Object)) {
                $SortedHash[$Key] = Sort-ComplexObject -InputObject $InputObject[$Key]
            }
            return [PSCustomObject]$SortedHash
        }

        # 3. Handle PSCustomObjects or General Objects with Properties
        if ($InputObject.PSObject -and $InputObject.PSObject.Properties.Count -gt 0) {
            $SortedHash = [Ordered]@{ }
            $SortedProps = $InputObject.PSObject.Properties | Sort-Object Name
            foreach ($Prop in $SortedProps) {
                $SortedHash[$Prop.Name] = Sort-ComplexObject -InputObject $Prop.Value
            }
            return [PSCustomObject]$SortedHash
        }

        # 4. Fallback for Primitives (Strings, Ints, Bools, DateTimes, etc.)
        return $InputObject
    }
}

function Enable-Stat { 
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [String]$Name
    )

    # 1. OPTIMIZATION: Call optimized Get-Stat via correct parameter naming
    $Stat = Get-Stat -Names $Name
    if ($null -ne $Stat) { 

        # 2. OPTIMIZATION: Direct here-string template (Bypasses ConvertTo-Json and pipeline overhead)
        $JsonTemplate = @"
{
  "Name": "$Name",
  "Live": $([Double]$Stat.Live),
  "Minute": $([Double]$Stat.Minute),
  "Minute_Fluctuation": $([Double]$Stat.Minute_Fluctuation),
  "Minute_5": $([Double]$Stat.Minute_5),
  "Minute_5_Fluctuation": $([Double]$Stat.Minute_5_Fluctuation),
  "Minute_10": $([Double]$Stat.Minute_10),
  "Minute_10_Fluctuation": $([Double]$Stat.Minute_10_Fluctuation),
  "Hour": $([Double]$Stat.Hour),
  "Hour_Fluctuation": $([Double]$Stat.Hour_Fluctuation),
  "Day": $([Double]$Stat.Day),
  "Day_Fluctuation": $([Double]$Stat.Day_Fluctuation),
  "Week": $([Double]$Stat.Week),
  "Week_Fluctuation": $([Double]$Stat.Week_Fluctuation),
  "Duration": "$(([TimeSpan]$Stat.Duration).ToString())",
  "Updated": "$(([DateTime]$Stat.Updated).ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ'))",
  "Disabled": false
}
"@

        try { 
            # 3. OPTIMIZATION: High-speed native OS file stream write
            [System.IO.File]::WriteAllText("$PWD\Stats\$Name.txt", $JsonTemplate)

            # Keep global in-memory state tracking mirrors completely synced
            if ($Global:Stats[$Name] -is [Hashtable]) { $Global:Stats[$Name].Disabled = $false }
        }
        catch { if ($Error) { $Error.Remove($Error[0]) } }
    }
}

function Disable-Stat { 
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [String]$Name
    )

    # 1. OPTIMIZATION: Call optimized Get-Stat via correct parameter naming
    $Stat = Get-Stat -Names $Name
    if ($null -eq $Stat) { $Stat = Set-Stat -Name $Name -Value 0 }

    # 2. OPTIMIZATION: Direct here-string template (Bypasses ConvertTo-Json and pipeline delays)
    $JsonTemplate = @"
{
  "Name": "$Name",
  "Live": $([Double]$Stat.Live),
  "Minute": $([Double]$Stat.Minute),
  "Minute_Fluctuation": $([Double]$Stat.Minute_Fluctuation),
  "Minute_5": $([Double]$Stat.Minute_5),
  "Minute_5_Fluctuation": $([Double]$Stat.Minute_5_Fluctuation),
  "Minute_10": $([Double]$Stat.Minute_10),
  "Minute_10_Fluctuation": $([Double]$Stat.Minute_10_Fluctuation),
  "Hour": $([Double]$Stat.Hour),
  "Hour_Fluctuation": $([Double]$Stat.Hour_Fluctuation),
  "Day": $([Double]$Stat.Day),
  "Day_Fluctuation": $([Double]$Stat.Day_Fluctuation),
  "Week": $([Double]$Stat.Week),
  "Week_Fluctuation": $([Double]$Stat.Week_Fluctuation),
  "Duration": "$(([TimeSpan]$Stat.Duration).ToString())",
  "Updated": "$(([DateTime]$Stat.Updated).ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ'))",
  "Disabled": true
}
"@

    try { 
        # 3. OPTIMIZATION: Direct kernel level file write
        [System.IO.File]::WriteAllText("$PWD\Stats\$Name.txt", $JsonTemplate)

        # Keep global in-memory state tracking mirrors completely synced
        if ($Global:Stats[$Name] -is [Hashtable]) { $Global:Stats[$Name].Disabled = $true }
    }
    catch { if ($Error) { $Error.Remove($Error[0]) } }
}

function Set-Stat { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Name,
        [Parameter (Mandatory = $true)]
        [Double]$Value,
        [Parameter (Mandatory = $false)]
        [DateTime]$Updated = ([DateTime]::Now),
        [Parameter (Mandatory = $false)]
        [TimeSpan]$Duration,
        [Parameter (Mandatory = $false)]
        [Boolean]$FaultDetection = $true,
        [Parameter (Mandatory = $false)]
        [Boolean]$ChangeDetection = $false,
        [Parameter (Mandatory = $false)]
        [UInt16]$ToleranceExceeded = 3
    )

    $SmallestValue = 1E-20
    $Stat = Get-Stat -Name $Name
    $Timer = $Updated = $Updated.ToUniversalTime()

    if ($Stat -is [Hashtable] -and -not [Double]::IsNaN($Stat.Minute_Fluctuation)) { 
        if (-not $Stat.Timer) { $Stat.Timer = $Stat.Updated.AddMinutes(-1) }
        if (-not $Duration) { $Duration = $Updated - $Stat.Timer }
        if ($Duration -le 0) { return $Stat }

        if ($ChangeDetection -and $Value -eq [Decimal]$Stat.Live) { $Updated = $Stat.Updated }

        if ($FaultDetection) { 
            $FaultFactor = if ($Name -match ".+_Hashrate$") { 0.1 } else { 0.2 }
            $ToleranceMin = $Stat.Week * (1 - $FaultFactor)
            $ToleranceMax = $Stat.Week * (1 + $FaultFactor)
        }
        else { 
            $ToleranceMin = $ToleranceMax = $Value
        }

        if ($Value -lt $ToleranceMin -or $Value -gt $ToleranceMax) { $Stat.ToleranceExceeded ++ }
        else { $Stat.ToleranceExceeded = [UInt16]0 }

        if ($Value -gt 0 -and $Stat.ToleranceExceeded -gt 0 -and $Stat.ToleranceExceeded -lt $ToleranceExceeded -and $Stat.Week -gt 0) { 
            if ($Name -match ".+_Hashrate$") { 
                Write-Message -Level Warn "Error saving hashrate for '$($Name -replace "_Hashrate$")'. $(($Value | ConvertTo-Hash) -replace " ") is outside fault tolerance ($(($ToleranceMin | ConvertTo-Hash) -replace " ") to $(($ToleranceMax | ConvertTo-Hash) -replace " ")) [Cycle $($Stats.($Stat.Name).ToleranceExceeded) of $ToleranceExceeded until enforced update]."
            }
            elseif ($Name -match ".+_PowerConsumption") { 
                Write-Message -Level Warn "Error saving power consumption for '$($Name -replace "_PowerConsumption$")'. $($Value.ToString("N2"))W is outside fault tolerance ($($ToleranceMin.ToString("N2"))W to $($ToleranceMax.ToString("N2"))W) [Cycle $($Stats.($Stat.Name).ToleranceExceeded) of $ToleranceExceeded until enforced update]."
            }
            return $Stat
        }
        else { 
            if (-not $Stat.Disabled -and ($Value -eq 0 -or $Stat.ToleranceExceeded -ge $ToleranceExceeded -or $Stat.Week_Fluctuation -ge 1)) { 
                if ($Value -gt 0 -and $Stat.ToleranceExceeded -ge $ToleranceExceeded) { 
                    if ($Name -match ".+_Hashrate$") { 
                        Write-Message -Level Warn "Hashrate '$($Name -replace "_Hashrate$")' was forcefully updated. $(($Value | ConvertTo-Hash) -replace " ") was outside fault tolerance ($(($ToleranceMin | ConvertTo-Hash) -replace " ") to $(($ToleranceMax | ConvertTo-Hash) -replace " "))$(if ($Stat.Week_Fluctuation -lt 1) { " for $($Stats.($Stat.Name).ToleranceExceeded) times in a row." })"
                    }
                    elseif ($Name -match ".+_PowerConsumption$") { 
                        Write-Message -Level Warn "Power consumption for '$($Name -replace "_PowerConsumption$")' was forcefully updated. $($Value.ToString("N2"))W was outside fault tolerance ($($ToleranceMin.ToString("N2"))W to $($ToleranceMax.ToString("N2"))W)$(if ($Stat.Week_Fluctuation -lt 1) { " for $($Stats.($Stat.Name).ToleranceExceeded) times in a row." })"
                    }
                }

                Remove-Stat -Name $Name
                $Stat = Set-Stat -Name $Name -Value $Value
            }
            else { 
                $Span_Minute = [Math]::Min($Duration.TotalMinutes / [Math]::Min($Stat.Duration.TotalMinutes, 1), 1)
                $Span_Minute_5 = [Math]::Min(($Duration.TotalMinutes / 5) / [Math]::Min(($Stat.Duration.TotalMinutes / 5), 1), 1)
                $Span_Minute_10 = [Math]::Min(($Duration.TotalMinutes / 10) / [Math]::Min(($Stat.Duration.TotalMinutes / 10), 1), 1)
                $Span_Hour = [Math]::Min($Duration.TotalHours / [Math]::Min($Stat.Duration.TotalHours, 1), 1)
                $Span_Day = [Math]::Min($Duration.TotalDays / [Math]::Min($Stat.Duration.TotalDays, 1), 1)
                $Span_Week = [Math]::Min(($Duration.TotalDays / 7) / [Math]::Min(($Stat.Duration.TotalDays / 7), 1), 1)

                $Stat.Live = $Value
                $Stat.Minute_Fluctuation = ((1 - $Span_Minute) * $Stat.Minute_Fluctuation) + ($Span_Minute * ([Math]::Abs($Value - $Stat.Minute) / [Math]::Max([Math]::Abs($Stat.Minute), $SmallestValue)))
                $Stat.Minute = (1 - $Span_Minute) * $Stat.Minute + $Span_Minute * $Value
                $Stat.Minute_5_Fluctuation = (1 - $Span_Minute_5) * $Stat.Minute_5_Fluctuation + $Span_Minute_5 * ([Math]::Abs($Value - $Stat.Minute_5) / [Math]::Max([Math]::Abs($Stat.Minute_5), $SmallestValue))
                $Stat.Minute_5 = (1 - $Span_Minute_5) * $Stat.Minute_5 + $Span_Minute_5 * $Value
                $Stat.Minute_10_Fluctuation = (1 - $Span_Minute_10) * $Stat.Minute_10_Fluctuation + $Span_Minute_10 * ([Math]::Abs($Value - $Stat.Minute_10) / [Math]::Max([Math]::Abs($Stat.Minute_10), $SmallestValue))
                $Stat.Minute_10 = (1 - $Span_Minute_10) * $Stat.Minute_10 + $Span_Minute_10 * $Value
                $Stat.Hour_Fluctuation = (1 - $Span_Hour) * $Stat.Hour_Fluctuation + $Span_Hour * ([Math]::Abs($Value - $Stat.Hour) / [Math]::Max([Math]::Abs($Stat.Hour), $SmallestValue))
                $Stat.Hour = (1 - $Span_Hour) * $Stat.Hour + $Span_Hour * $Value
                $Stat.Day_Fluctuation = (1 - $Span_Day) * $Stat.Day_Fluctuation + $Span_Day * ([Math]::Abs($Value - $Stat.Day) / [Math]::Max([Math]::Abs($Stat.Day), $SmallestValue))
                $Stat.Day = (1 - $Span_Day) * $Stat.Day + $Span_Day * $Value
                $Stat.Week_Fluctuation = (1 - $Span_Week) * $Stat.Week_Fluctuation + $Span_Week * ([Math]::Abs($Value - $Stat.Week) / [Math]::Max([Math]::Abs($Stat.Week), $SmallestValue))
                $Stat.Week = (1 - $Span_Week) * $Stat.Week + $Span_Week * $Value
                $Stat.Duration = $Stat.Duration + $Duration
                $Stat.Updated = $Updated
                $Stat.Timer = $Timer
                $Stat.ToleranceExceeded = [UInt16]0
            }
        }
    }
    else { 
        if (-not $Duration) { $Duration = [TimeSpan]::FromMinutes(1) }

        $Global:Stats[$Name] = $Stat = @{ 
            Name                  = $Name
            Live                  = [Double]$Value
            Minute                = [Double]$Value
            Minute_Fluctuation    = [Double]0
            Minute_5              = [Double]$Value
            Minute_5_Fluctuation  = [Double]0
            Minute_10             = [Double]$Value
            Minute_10_Fluctuation = [Double]0
            Hour                  = [Double]$Value
            Hour_Fluctuation      = [Double]0
            Day                   = [Double]$Value
            Day_Fluctuation       = [Double]0
            Week                  = [Double]$Value
            Week_Fluctuation      = [Double]0
            Duration              = [TimeSpan]$Duration
            Updated               = [DateTime]$Updated
            Disabled              = [Boolean]$false
            Timer                 = [DateTime]$Timer
            ToleranceExceeded     = [UInt16]0
        }
    }

    # Get mutex. Mutexes are shared across all threads and processes.
    # This lets us ensure only one thread is trying to write to the file at a time.
    $Mutex = [System.Threading.Mutex]::new($false, "$($Session.Branding.ProductLabel)_Set-Stat")

    # Attempt to aquire mutex, waiting up to 1 second if necessary
    if ($Mutex.WaitOne(1000)) { 
        try { 
            # OPTIMIZATION: String template formatting bypasses ConvertTo-Json cmdlet processing overhead entirely!
            $JsonTemplate = @"
{
"Name": "$Name",
"Live": $([Double]$Stat.Live),
"Minute": $([Double]$Stat.Minute),
"Minute_Fluctuation": $([Double]$Stat.Minute_Fluctuation),
"Minute_5": $([Double]$Stat.Minute_5),
"Minute_5_Fluctuation": $([Double]$Stat.Minute_5_Fluctuation),
"Minute_10": $([Double]$Stat.Minute_10),
"Minute_10_Fluctuation": $([Double]$Stat.Minute_10_Fluctuation),
"Hour": $([Double]$Stat.Hour),
"Hour_Fluctuation": $([Double]$Stat.Hour_Fluctuation),
"Day": $([Double]$Stat.Day),
"Day_Fluctuation": $([Double]$Stat.Day_Fluctuation),
"Week": $([Double]$Stat.Week),
"Week_Fluctuation": $([Double]$Stat.Week_Fluctuation),
"Duration": "$(([TimeSpan]$Stat.Duration).ToString())",
"Updated": "$(([DateTime]$Stat.Updated).ToString('yyyy-MM-ddTHH:mm:ss.fffffffZ'))",
"Disabled": $([String]$Stat.Disabled.ToString().ToLower())
}
"@

            # Native direct disk flush
            [System.IO.File]::WriteAllText("$PWD\Stats\$Name.txt", $JsonTemplate)
        }
        catch { 
            if ($Error) { $Error.Remove($Error[0]) }
        }
        finally { 
            $Mutex.ReleaseMutex()
        }
    }

    $Mutex.Dispose()

    return $Stat
}

function Get-Stat { 

    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $false)]
        [String[]]$Names
    )

    if ($null -eq $Names) { 
        $StatsPath = "$PWD\Stats"
        if ([System.IO.Directory]::Exists($StatsPath)) { 
            $Names = [System.IO.Directory]::GetFiles($StatsPath, "*.txt") | ForEach-Object { 
                [System.IO.Path]::GetFileNameWithoutExtension($_)
            }
        }
        else { 
            return
        }
    }

    foreach ($Name in $Names) { 

        if ($Global:Stats[$Name] -isnot [Hashtable]) { 
            $FilePath = "$PWD\Stats\$Name.txt"

            try { 
                if (-not [System.IO.File]::Exists($FilePath)) { continue }
                $FileText = [System.IO.File]::ReadAllText($FilePath)
                if ([String]::IsNullOrWhiteSpace($FileText)) { continue }

                $Stat = $FileText | ConvertFrom-Json -ErrorAction Stop
                $Global:Stats[$Name] = @{ 
                    Name                  = $Name
                    Live                  = [Double]$Stat.Live
                    Minute                = [Double]$Stat.Minute
                    Minute_Fluctuation    = [Double]$Stat.Minute_Fluctuation
                    Minute_5              = [Double]$Stat.Minute_5
                    Minute_5_Fluctuation  = [Double]$Stat.Minute_5_Fluctuation
                    Minute_10             = [Double]$Stat.Minute_10
                    Minute_10_Fluctuation = [Double]$Stat.Minute_10_Fluctuation
                    Hour                  = [Double]$Stat.Hour
                    Hour_Fluctuation      = [Double]$Stat.Hour_Fluctuation
                    Day                   = [Double]$Stat.Day
                    Day_Fluctuation       = [Double]$Stat.Day_Fluctuation
                    Week                  = [Double]$Stat.Week
                    Week_Fluctuation      = [Double]$Stat.Week_Fluctuation
                    Duration              = [TimeSpan]$Stat.Duration
                    Updated               = [DateTime]$Stat.Updated
                    Disabled              = [Boolean]$Stat.Disabled
                    ToleranceExceeded     = [UInt16]0
                }
            }
            catch { 
                Write-Message -Level Warn "Stat file '$Name' is corrupt and will be reset."
                Remove-Stat $Name
                if ($Error) { $Error.Remove($Error[0]) }
            }
        }

        $Global:Stats[$Name]
    }
}

function Remove-Stat { 

    param (
        [Parameter (Mandatory = $true)]
        [String[]]$Names
    )

    $Names.ForEach{ 
        Remove-Item -LiteralPath "Stats\$_.txt" -Force -Confirm:$false -ErrorAction Ignore
        $Global:Stats.Remove($_)
    }
}

function Invoke-TcpRequest { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Server,
        [Parameter (Mandatory = $true)]
        [Int]$Port,
        [Parameter (Mandatory = $true)]
        [String]$Request,
        [Parameter (Mandatory = $true)]
        [UInt16]$Timeout, # seconds
        [Parameter (Mandatory = $false)]
        [Switch]$ReadToEnd
    )

    try { 
        # Prerequisites: Ensure $Timeout (in seconds), $Server, and $Port are defined
        $TimeoutMilliseconds = $Timeout * 1000

        # 1. Instantiate the client directly
        $Client = [System.Net.Sockets.TcpClient]::new()

        # 2. Set timeouts for subsequent read/write operations
        $Client.SendTimeout = $TimeoutMilliseconds
        $Client.ReceiveTimeout = $TimeoutMilliseconds

        # 3. FAST & NON-BLOCKING CONNECT (The biggest bottleneck fix)
        # ConnectAsync returns a Task. We wait for it with a strict timeout.
        $ConnectTask = $Client.ConnectAsync($Server, $Port)

        if ($ConnectTask.Wait($TimeoutMilliseconds)) { 
            # 4. Stream aquisition
            $Stream = $Client.GetStream()
            $Reader = [IO.StreamReader]::new($Stream)
            $Writer = [IO.StreamWriter]::new($Stream)
            $Writer.WriteLine($Request)
            $Writer.Flush()
            if ($ReadToEnd) { return $Reader.ReadToEnd() } else { return $Reader.ReadLine() }
        }
    }
    catch { if ($Error) { $Error.Remove($Error[0]) } }
    finally { 
        if ($null -ne $Reader) { $Reader.Dispose() }
        if ($null -ne $Writer) { $Writer.Dispose() }
        if ($null -ne $Stream) { $Stream.Dispose() }
        if ($null -ne $Client) { $Client.Dispose() }
    }
}

function Get-CpuId { 
    # Brief : gets CPUID (CPU name and registers)

    # Name
    $Name = "" # not implemented
    # Vendor
    $Vendor = "" # not implemented

    $Info = [CpuID]::Invoke(0)
    # Convert 16 bytes to 4 ints for compatibility with existing code
    $Info = [Int[]]@(
        [BitConverter]::ToInt32($Info, 0 * 4)
        [BitConverter]::ToInt32($Info, 1 * 4)
        [BitConverter]::ToInt32($Info, 2 * 4)
        [BitConverter]::ToInt32($Info, 3 * 4)
    )

    $nIds = $Info[0]

    $Info = [CpuID]::Invoke(0x80000000)
    $nExIds = [BitConverter]::ToUInt32($Info, 0 * 4) # Not sure as to why 'nExIds' is unsigned; may not be necessary
    # Convert 16 bytes to 4 ints for compatibility with existing code
    $Info = [Int[]]@(
        [BitConverter]::ToInt32($Info, 0 * 4)
        [BitConverter]::ToInt32($Info, 1 * 4)
        [BitConverter]::ToInt32($Info, 2 * 4)
        [BitConverter]::ToInt32($Info, 3 * 4)
    )

    # Detect Features
    $Features = @{ }
    if ($nIds -ge 0x00000001) { 

        $Info = [CpuID]::Invoke(0x00000001)
        # convert 16 bytes to 4 ints for compatibility with existing code
        $Info = [Int[]]@(
            [BitConverter]::ToInt32($Info, 0 * 4)
            [BitConverter]::ToInt32($Info, 1 * 4)
            [BitConverter]::ToInt32($Info, 2 * 4)
            [BitConverter]::ToInt32($Info, 3 * 4)
        )

        $Features.AES    = ($Info[2] -band ([Int]1 -shl 25)) -ne 0
        $Features.AVX    = ($Info[2] -band ([Int]1 -shl 28)) -ne 0
        $Features.FMA3   = ($Info[2] -band ([Int]1 -shl 12)) -ne 0
        $Features.MMX    = ($Info[3] -band ([Int]1 -shl 23)) -ne 0
        $Features.RDRAND = ($Info[2] -band ([Int]1 -shl 30)) -ne 0
        $Features.SSE    = ($Info[3] -band ([Int]1 -shl 25)) -ne 0
        $Features.SSE2   = ($Info[3] -band ([Int]1 -shl 26)) -ne 0
        $Features.SSE3   = ($Info[2] -band ([Int]1 -shl 00)) -ne 0
        $Features.SSSE3  = ($Info[2] -band ([Int]1 -shl 09)) -ne 0
        $Features.SSE41  = ($Info[2] -band ([Int]1 -shl 19)) -ne 0
        $Features.SSE42  = ($Info[2] -band ([Int]1 -shl 20)) -ne 0
    }

    if ($nIds -ge 0x00000007) { 

        $Info = [CpuID]::Invoke(0x00000007)
        # Convert 16 bytes to 4 ints for compatibility with existing code
        $Info = [Int[]]@(
            [BitConverter]::ToInt32($Info, 0 * 4)
            [BitConverter]::ToInt32($Info, 1 * 4)
            [BitConverter]::ToInt32($Info, 2 * 4)
            [BitConverter]::ToInt32($Info, 3 * 4)
        )

        $Features.ADX              = ($Info[1] -band ([Int]1 -shl 19)) -ne 0
        $Features.AVX2             = ($Info[1] -band ([Int]1 -shl 05)) -ne 0
        $Features.AVX512_BITALG    = ($Info[2] -band ([Int]1 -shl 12)) -ne 0
        $Features.AVX512_F         = ($Info[1] -band ([Int]1 -shl 16)) -ne 0
        $Features.AVX512_CD        = ($Info[1] -band ([Int]1 -shl 28)) -ne 0
        $Features.AVX512_PF        = ($Info[1] -band ([Int]1 -shl 26)) -ne 0
        $Features.AVX512_ER        = ($Info[1] -band ([Int]1 -shl 27)) -ne 0
        $Features.AVX512_VL        = ($Info[1] -band ([Int]1 -shl 31)) -ne 0
        $Features.AVX512_BW        = ($Info[1] -band ([Int]1 -shl 30)) -ne 0
        $Features.AVX512_DQ        = ($Info[1] -band ([Int]1 -shl 17)) -ne 0
        $Features.AVX512_IFMA      = ($Info[1] -band ([Int]1 -shl 21)) -ne 0
        $Features.AVX512_VBMI      = ($Info[2] -band ([Int]1 -shl 01)) -ne 0
        $Features.AVX512_VPOPCNTDQ = ($Info[2] -band ([Int]1 -shl 14)) -ne 0
        $Features.AVX512_4FMAPS    = ($Info[3] -band ([Int]1 -shl 02)) -ne 0
        $Features.AVX512_4VNNIW    = ($Info[3] -band ([Int]1 -shl 03)) -ne 0
        $Features.AVX512_VNNI      = ($Info[2] -band ([Int]1 -shl 11)) -ne 0
        $Features.AVX512_VBMI2     = ($Info[2] -band ([Int]1 -shl 06)) -ne 0
        $Features.AVX512_VPCLMUL   = ($Info[2] -band ([Int]1 -shl 10)) -ne 0
        $Features.BMI1             = ($Info[1] -band ([Int]1 -shl 03)) -ne 0
        $Features.BMI2             = ($Info[1] -band ([Int]1 -shl 08)) -ne 0
        $Features.GFNI             = ($Info[2] -band ([Int]1 -shl 08)) -ne 0
        $Features.MPX              = ($Info[1] -band ([Int]1 -shl 14)) -ne 0
        $Features.RDSEED           = ($Info[1] -band ([Int]1 -shl 18)) -ne 0
        $Features.RDPID            = ($Info[2] -band ([Int]1 -shl 22)) -ne 0
        $Features.PREFETCHWT1      = ($Info[2] -band ([Int]1 -shl 00)) -ne 0
        $Features.SHA              = ($Info[1] -band ([Int]1 -shl 29)) -ne 0
        $Features.VAES             = ($Info[2] -band ([Int]1 -shl 09)) -ne 0
    }

    if ($nExIds -ge 0x80000001) { 

        $Info = [CpuID]::Invoke(0x80000001)
        # Convert 16 bytes to 4 ints for compatibility with existing code
        $Info = [Int[]]@(
            [BitConverter]::ToInt32($Info, 0 * 4)
            [BitConverter]::ToInt32($Info, 1 * 4)
            [BitConverter]::ToInt32($Info, 2 * 4)
            [BitConverter]::ToInt32($Info, 3 * 4)
        )

        $Features.x64       = ($Info[3] -band ([Int]1 -shl 29)) -ne 0
        $Features.ABM       = ($Info[2] -band ([Int]1 -shl 05)) -ne 0
        $Features.FMA4      = ($Info[2] -band ([Int]1 -shl 16)) -ne 0
        $Features.PREFETCHW = ($Info[2] -band ([Int]1 -shl 08)) -ne 0
        $Features.SSE4a     = ($Info[2] -band ([Int]1 -shl 06)) -ne 0
        $Features.XOP       = ($Info[2] -band ([Int]1 -shl 11)) -ne 0
    }

    # Wrap data into PSObject
    return [PSCustomObject]@{ 
        Vendor   = $Vendor
        Name     = $Name
        Features = ($Features.psBase.Keys | Sort-Object).ForEach{ if ($Features.$_) { $_ } }
    }
}

function Get-GPUArchitectureAMD { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Model,
        [Parameter (Mandatory = $false)]
        [String]$Architecture = ""
    )

    $Model = $Model -replace "[^A-Z0-9]"
    $Architecture = $Architecture -replace ":.+$" -replace "[^A-Za-z0-9]+"

    foreach ($GPUArchitecture in $Session.GPUArchitectureDbAMD.PSObject.Properties) { 
        if ($Architecture -match $GPUArchitecture.Value) { return $GPUArchitecture.Name }
    }

    return $Architecture
}

function Get-GPUArchitectureNvidia { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Model,
        [Parameter (Mandatory = $false)]
        [String]$ComputeCapability = ""
    )

    $Model = $Model -replace "[^A-Z0-9]"
    $ComputeCapability = $ComputeCapability -replace "[^\d\.]"

    foreach ($GPUArchitecture in $Session.GPUArchitectureDbNvidia.PSObject.Properties) { 
        if ($GPUArchitecture.Value.Compute -contains $ComputeCapability) { return $GPUArchitecture.Name }
    }

    foreach ($GPUArchitecture in $GPUArchitectureDbNvidia.PSObject.Properties) { 
        if ($Model -match $GPUArchitecture.Value.Model) { return $GPUArchitecture.Name }
    }

    return "Other"
}

function Get-Device { 

    $Devices = @()

    $Id             = 0
    $Type_Id        = @{ }
    $Vendor_Id      = @{ }
    $Type_Vendor_Id = @{ }

    $Slot             = 0
    $Type_Slot        = @{ }
    $Vendor_Slot      = @{ }
    $Type_Vendor_Slot = @{ }

    $Index             = 0
    $Type_Index        = @{ }
    $Vendor_Index      = @{ }
    $Type_Vendor_Index = @{ }

    $PlatformId            = 0
    $PlatformId_Index      = @{ }
    $Type_PlatformId_Index = @{ }

    $UnsupportedCPUVendorID = 100
    $UnsupportedGPUVendorID = 100

    # Collect DXGI adapters, WDDM memory counters, and active monitors (safe if native type isn't loaded)
    $DxgiAdapters = @()
    $Targets      = @()
    if ('GpuUnifiedNative' -as [Type]) {
        $DxgiAdapters = @([GpuUnifiedNative]::GetDxgiAdapters())
        $Targets      = @([GpuUnifiedNative]::GetActiveTargets())
    }

    $MemCounters = @(Get-CimInstance -Namespace root\cimv2 -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory -ErrorAction SilentlyContinue)

    # Index active monitors by LUID
    $MonitorsByLuid = @{}
    foreach ($Target in $Targets) {
        if (-not $MonitorsByLuid.ContainsKey($Target.LuidKey)) {
            $MonitorsByLuid[$Target.LuidKey] = [System.Collections.Generic.HashSet[string]]::new()
        }
        [Void]$MonitorsByLuid[$Target.LuidKey].Add($Target.MonitorName)
    }

    # Index WDDM memory counters by LUID
    $MemByLuid = @{}
    foreach ($MemCounter in $MemCounters) {
        if ($MemCounter.Name -match 'luid_0x([0-9a-fA-F]+)_0x([0-9a-fA-F]+)') {
            $Key = ([Convert]::ToUInt64($Matches[1], 16) -shl 32) -bor [Convert]::ToUInt64($Matches[2], 16)
            if (-not $MemByLuid.ContainsKey($Key)) { $MemByLuid[$Key] = $MemCounter }
        }
    }

    $UsedDxgiIndices = [System.Collections.Generic.HashSet[int]]::new()

    # Get WDDM data
    try { 
        (Get-CimInstance Win32_Processor).ForEach{ 
            $Device_CIM = [CimInstance]::new($_)

            # Add normalised values
            $Devices += $Device = [Device]@{ 
                Bus           = $null
                Name          = $null
                Memory        = $null
                MemoryGiB     = $null
                MemoryGiBfree = $null
                Model         = $Device_CIM.Name
                Type          = "CPU"
                Vendor        = $(
                    switch -Regex ($Device_CIM.Manufacturer) { 
                        "Advanced Micro Devices" { "AMD"; break }
                        "AMD"                    { "AMD"; break }
                        "Intel"                  { "INTEL"; break }
                        "NVIDIA"                 { "NVIDIA"; break }
                        "Microsoft"              { "MICROSOFT"; break }
                        default                  { $Device_CIM.Manufacturer -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                    }
                )
            }

            $Device.Id             = [UInt16]$Id
            $Device.Type_Id        = [UInt16]$Type_Id.($Device.Type)
            $Device.Vendor_Id      = [UInt16]$Vendor_Id.($Device.Vendor)
            $Device.Type_Vendor_Id = [UInt16]$Type_Vendor_Id.($Device.Type).($Device.Vendor)

            $Device.Name  = "$($Device.Type)#$('{0:D2}' -f $Device.Type_Id)"
            $Device.Model = (($Device.Model -split " " -replace "Processor", "CPU" -replace "Graphics", "GPU") -notmatch $Device.Type -notmatch $Device.Vendor -notmatch "@" -notmatch ".*[MG]Hz") -join " " -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "^\s*" -replace "[^ A-Z0-9\.]" -replace " \s+" -replace "\s*$"

            if (-not $Type_Vendor_Id.($Device.Type)) { $Type_Vendor_Id.($Device.Type) = @{ } }

            $Id ++
            $Vendor_Id.($Device.Vendor) ++
            $Type_Vendor_Id.($Device.Type).($Device.Vendor) ++
            if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Type_Id.($Device.Type) ++ }

            # Read CPU features
            $Device.CPUfeatures = $Session.CPUfeatures

            # Add raw data
            $Device.CIM = $Device_CIM
        }

        # Reading all PnpDevices is faster (https://www.erwinmcm.com/speed-tip-for-pnp-powershell/)
        $PnpDevices = Get-PnpDevice -Class Display

        (Get-CimInstance CIM_VideoController).ForEach{ 
            $Device_CIM = [CimInstance]::new($_)
            $Device_PNP = [PSCustomObject]@{ }

            ($PnpDevices.Where{ $_.DeviceID -eq $Device_CIM.PNPDeviceID } | Get-PnpDeviceProperty).ForEach{ $Device_PNP | Add-Member $_.KeyName $_.Data }
            $Device_Reg = (Get-ItemProperty "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\$($Device_PNP.DEVPKEY_Device_Driver)").PSObject.Copy()

            # Match CIM controller to DXGI adapter via PCI IDs first, then description fallback
            $VenId       = if ($Device_CIM.PNPDeviceID -match 'VEN_([0-9A-F]{4})') { [Convert]::ToUInt32($Matches[1], 16) } else { $null }
            $DevId       = if ($Device_CIM.PNPDeviceID -match 'DEV_([0-9A-F]{4})') { [Convert]::ToUInt32($Matches[1], 16) } else { $null }
            $SubId       = if ($Device_CIM.PNPDeviceID -match 'SUBSYS_([0-9A-F]{8})') { [Convert]::ToUInt32($Matches[1], 16) } else { $null }
            $NormCimName = ($Device_CIM.Name -replace '\s+', ' ').Trim()

            $DxMatch = $DxgiAdapters | Where-Object { -not $UsedDxgiIndices.Contains($_.Index) -and $null -ne $VenId -and $_.VendorId -eq $VenId -and $null -ne $DevId -and $_.DeviceId -eq $DevId -and (-not $SubId -or -not $_.SubSysId -or $_.SubSysId -eq $SubId) } | Select-Object -First 1
            if (-not $DxMatch) { $DxMatch = $DxgiAdapters | Where-Object {-not $UsedDxgiIndices.Contains($_.Index) -and (($_.Description -replace '\s+', ' ').Trim() -eq $NormCimName -or ($_.Description -replace '\s+', ' ').Trim() -like "*$NormCimName*" -or $NormCimName -like "*$(($_.Description -replace '\s+', ' ').Trim())*") } | Select-Object -First 1 }
            if ($DxMatch) { [Void]$UsedDxgiIndices.Add($DxMatch.Index) }
            Remove-Variable DevId, NormCimName, SubId, VenId

            $Counter    = if ($DxMatch -and $MemByLuid.ContainsKey($DxMatch.LuidKey)) { $MemByLuid[$DxMatch.LuidKey] } else { $null }
            $RegBytes   = if ($Device_Reg -and $Device_Reg.PSObject.Properties['HardwareInformation.qwMemorySize']) { [UInt64]$Device_Reg.'HardwareInformation.qwMemorySize' } else { [UInt64]0 }
            $CimBytes   = if ($Device_CIM.AdapterRAM) { [UInt64]$Device_CIM.AdapterRAM } else { [UInt64]0 }
            $DxgiBytes  = if ($DxMatch) { [UInt64]$DxMatch.DedicatedVideoMemory } else { [UInt64]0 }
            $TotalBytes = [Math]::Max($CimBytes, [Math]::Max($RegBytes, $DxgiBytes))
            $UsedBytes  = if ($Counter -and $null -ne $Counter.DedicatedUsage) { [UInt64]$Counter.DedicatedUsage } else { [UInt64]0 }
            $FreeBytes  = [Math]::Max(0.0, ([Double]$TotalBytes - [Double]$UsedBytes))
            $Devices += $Device = [Device]@{ 
                Bus           = $(if ($Device_PNP.DEVPKEY_Device_BusNumber -is [UInt64] -or $Device_PNP.DEVPKEY_Device_BusNumber -is [UInt32]) { [Int64]$Device_PNP.DEVPKEY_Device_BusNumber })
                Name          = $null
                Memory        = $TotalBytes
                MemoryGiB     = [Double]($TotalBytes / 0.05GB / 20) # Round to nearest 50MB
                MemoryGiBfree = [Double]($FreeBytes / 0.05GB / 20) # Round to nearest 50MB
                Model         = $Device_CIM.Name
                Type          = "GPU"
                Vendor        = $(
                    switch -Regex ([String]$Device_CIM.AdapterCompatibility) { 
                        "Advanced Micro Devices" { "AMD"; break }
                        "AMD"                    { "AMD"; break }
                        "Intel"                  { "INTEL"; break }
                        "NVIDIA"                 { "NVIDIA"; break }
                        "Microsoft"              { "MICROSOFT"; break }
                        default                  { $Device_CIM.AdapterCompatibility -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                    }
                )
            }
            Remove-Variable CimBytes, Counter, DxgiAdapters, DxgiBytes, DxMatch, FreeBytes, MemByLuid, RegBytes, TotalBytes, UsedBytes

            $Device.Id             = [UInt16]$Id
            $Device.Type_Id        = [UInt16]$Type_Id.($Device.Type)
            $Device.Vendor_Id      = [UInt16]$Vendor_Id.($Device.Vendor)
            $Device.Type_Vendor_Id = [UInt16]$Type_Vendor_Id.($Device.Type).($Device.Vendor)

            # Unsupported devices start from DeviceID 100 (to not disrupt device order when running in a Citrix or RDP session)
            if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $Device.Type_Id)" }
            elseif ($Device.Type -eq "CPU") { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedCPUVendorID ++)" }
            else { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedGPUVendorID ++)" }

            $Device.Model = (((($Device.Model -split " " -replace "Processor", "CPU" -replace "Graphics", "GPU") -notmatch $Device.Type -notmatch $Device.Vendor -notmatch "$([UInt64]($Device.Memory/1GB))GB") -join " " -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "^\s*" -replace "[^ A-Z0-9\.]" -replace " \s+") + " ($([UInt64]($Device.Memory/1GB))GB)") -replace "\s*$"

            if (-not $Type_Vendor_Id.($Device.Type)) { $Type_Vendor_Id.($Device.Type) = @{ } }

            $Id ++
            $Vendor_Id.($Device.Vendor) ++
            $Type_Vendor_Id.($Device.Type).($Device.Vendor) ++
            if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Type_Id.($Device.Type) ++ }

            # Add raw data
            $Device.CIM = $Device_CIM
            # $Device.PNP = $Device_PNP
            # $Device.Reg = $Device_Reg
        }
        Remove-Variable UsedDxgiIndices -ErrorAction Ignore
    }
    catch { 
        Write-Message -Level Warn "WDDM device detection has failed: $($_.Exception.Message)"
        if ($Session.ErrorLogFile) {
            "$(Get-Date -Format 'yyyy-MM-dd_HH:mm:ss')" >> $Session.ErrorLogFile
            $_.Exception | Format-List -Force >> $Session.ErrorLogFile
            $_.InvocationInfo | Format-List -Force >> $Session.ErrorLogFile
        }
    }
    Remove-Variable Device_CIM, Device_PNP, Device_Reg, PnpDevices -ErrorAction Ignore

    # Get OpenCL data
    [OpenCl.Platform]::GetPlatformIDs().ForEach{ 
        try { 
            $OpenCLplatform = $_
            # Skip devices with negative PCIbus
            ([OpenCl.Device]::GetDeviceIDs($_, [OpenCl.DeviceType]::All).Where{ $_.PCIbus -ge 0 }.ForEach{ $_ | ConvertTo-Json -EnumsAsStrings -WarningAction SilentlyContinue } | Select-Object -Unique).ForEach{ 
                $Device_OpenCL = $_ | ConvertFrom-Json -ErrorAction Ignore

                # Add normalised values
                $Device = [Device]@{ 
                    Bus       = $(if ($Device_OpenCL.PCIBus -is [Int64] -or $Device_OpenCL.PCIBus -is [Int32]) { [Int64]$Device_OpenCL.PCIBus })
                    Name          = $null
                    Memory        = [UInt64]$Device_OpenCL.GlobalMemSize
                    MemoryGiBfree = [Double]([Math]::Round($Device_OpenCL.GlobalMemSize / 0.05GB) / 20) # Round to nearest 50MB
                    Model         = $Device_OpenCL.Name
                    Type          = $(
                        switch -Regex ([String]$Device_OpenCL.Type) { 
                            "CPU"   { "CPU"; break }
                            "GPU"   { "GPU"; break }
                            default { [String]$Device_OpenCL.Type -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                        }
                    )
                    Vendor        = $(
                        switch -Regex ([String]$Device_OpenCL.Vendor) { 
                            "Advanced Micro Devices" { "AMD"; break }
                            "AMD"                    { "AMD"; break }
                            "Intel"                  { "INTEL"; break }
                            "NVIDIA"                 { "NVIDIA"; break }
                            "Microsoft"              { "MICROSOFT"; break }
                            default                  { [String]$Device_OpenCL.Vendor -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                        }
                    )
                }

                $Device.Id             = [UInt16]$Id
                $Device.Type_Id        = [UInt16]$Type_Id.($Device.Type)
                $Device.Vendor_Id      = [UInt16]$Vendor_Id.($Device.Vendor)
                $Device.Type_Vendor_Id = [UInt16]$Type_Vendor_Id.($Device.Type).($Device.Vendor)

                # Unsupported devices start from DeviceID 100 (to not disrupt device order when running in a Citrix or RDP session)
                if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $Device.Type_Id)" }
                elseif ($Device.Type -eq "CPU") { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedCPUVendorID ++)" }
                else { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedGPUVendorID ++)" }

                $Device.Model = (((($Device.Model -split " " -replace "Processor", "CPU" -replace "Graphics", "GPU") -notmatch $Device.Type -notmatch $Device.Vendor -notmatch "$([UInt64]($Device.Memory/1GB))GB") -join " " -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "^\s*" -replace "[^ A-Z0-9\.]" -replace " \s+") + " ($([UInt64]($Device.Memory/1GB))GB)") -replace "\s*$"

                if (-not $Type_Vendor_Id.($Device.Type)) { $Type_Vendor_Id.($Device.Type) = @{ } }

                if ($Devices.Where{ $_.Type -eq $Device.Type -and $_.Bus -eq $Device.Bus }) { $Device = [Device]($Devices.Where{ $_.Type -eq $Device.Type -and $_.Bus -eq $Device.Bus } | Select-Object) }
                elseif ($Device.Type -eq "GPU" -and $Session.SupportedGPUDeviceVendors -contains $Device.Vendor) { 
                    $Devices += $Device

                    if (-not $Type_Vendor_Index.($Device.Type)) { $Type_Vendor_Index.($Device.Type) = @{ } }

                    $Id ++
                    $Vendor_Id.($Device.Vendor) ++
                    $Type_Vendor_Id.($Device.Type).($Device.Vendor) ++
                    $Type_Id.($Device.Type) ++
                }

                # Add OpenCL specific data
                $Device.Index                 = [UInt16]$Index
                $Device.Type_Index            = [UInt16]$Type_Index.($Device.Type)
                $Device.Vendor_Index          = [UInt16]$Vendor_Index.($Device.Vendor)
                $Device.Type_Vendor_Index     = [UInt16]$Type_Vendor_Index.($Device.Type).($Device.Vendor)
                $Device.PlatformId            = [UInt16]$PlatformId
                $Device.PlatformId_Index      = [UInt16]$PlatformId_Index.($PlatformId)
                $Device.Type_PlatformId_Index = [UInt16]$Type_PlatformId_Index.($Device.Type).($PlatformId)

                # Add raw data
                $Device.OpenCL = $Device_OpenCL

                if ($Device.OpenCL.PlatForm.Name -eq "NVIDIA CUDA") { $Device.CUDAversion = ([System.Version]($Device.OpenCL.PlatForm.Version -replace ".+CUDA ")) }

                if (-not $Type_Vendor_Index.($Device.Type)) { $Type_Vendor_Index.($Device.Type) = @{ } }
                if (-not $Type_PlatformId_Index.($Device.Type)) { $Type_PlatformId_Index.($Device.Type) = @{ } }

                $Index ++
                $Type_Index.($Device.Type) ++
                $Vendor_Index.($Device.Vendor) ++
                $Type_Vendor_Index.($Device.Type).($Device.Vendor) ++
                $PlatformId_Index.($PlatformId) ++
                $Type_PlatformId_Index.($Device.Type).($PlatformId) ++
            }
            $PlatformId ++
        }
        catch { 
            Write-Message -Level Warn "Device detection for OpenCL platform '$($OpenCLplatform.Version)' has failed."
            "$(Get-Date -Format "yyyy-MM-dd_HH:mm:ss")" >> $Session.ErrorLogFile
            $_.Exception | Format-List -Force >> $Session.ErrorLogFile
            $_.InvocationInfo | Format-List -Force >> $Session.ErrorLogFile
        }
    }
    Remove-Variable Device, OpenCLplatform -ErrorAction Ignore

    ($Devices.Where{ $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64] } | Sort-Object -Property Bus).ForEach{ 
        if ($_.Type -eq "GPU") { 
            if ($_.Vendor -eq "NVIDIA") { $_.Architecture = (Get-GPUArchitectureNvidia -Model $_.Model -ComputeCapability $_.OpenCL.DeviceCapability) }
            elseif ($_.Vendor -eq "AMD") { $_.Architecture = (Get-GPUArchitectureAMD -Model $_.Model -Architecture $_.OpenCL.Architecture) }
            else { $_.Architecture = "Other" }
        }

        $_.Slot             = [UInt16]$Slot
        $_.Type_Slot        = [UInt16]$Type_Slot.($_.Type)
        $_.Vendor_Slot      = [UInt16]$Vendor_Slot.($_.Vendor)
        $_.Type_Vendor_Slot = [UInt16]$Type_Vendor_Slot.($_.Type).($_.Vendor)

        if (-not $Type_Vendor_Slot.($_.Type)) { $Type_Vendor_Slot.($_.Type) = @{ } }

        $Slot ++
        $Type_Slot.($_.Type) ++
        $Vendor_Slot.($_.Vendor) ++
        $Type_Vendor_Slot.($_.Type).($_.Vendor) ++
    }

    $Devices.Where{ $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64] }.ForEach{ 
        $Device = $_

        $Device.Bus_Index          = @($Devices.Where{ $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64] }.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
        $Device.Bus_Type_Index     = @($Devices.Where{ $_.Type -eq $Device.Type -and $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64]}.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
        $Device.Bus_Vendor_Index   = @($Devices.Where{ $_.Vendor -eq $Device.Vendor -and $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64]}.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
        $Device.Bus_Platform_Index = @($Devices.Where{ $_.Platform -eq $Device.Platform -and $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64]}.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
    }

    $Devices
}

function Get-Device2 { 

    $Devices = @()

    $Id             = 0
    $Type_Id        = @{ }
    $Vendor_Id      = @{ }
    $Type_Vendor_Id = @{ }

    $Slot             = 0
    $Type_Slot        = @{ }
    $Vendor_Slot      = @{ }
    $Type_Vendor_Slot = @{ }

    $Index             = 0
    $Type_Index        = @{ }
    $Vendor_Index      = @{ }
    $Type_Vendor_Index = @{ }

    $PlatformId            = 0
    $PlatformId_Index      = @{ }
    $Type_PlatformId_Index = @{ }

    $UnsupportedCPUVendorID = 100
    $UnsupportedGPUVendorID = 100

    # Collect DXGI adapters, CIM_VideoController, WDDM memory counters, and active monitors
    $DxgiAdapters = @([GpuUnifiedNative]::GetDxgiAdapters())

    $MemCounters = @(Get-CimInstance -Namespace root\cimv2 -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory -ErrorAction SilentlyContinue)
    $Targets     = @([GpuUnifiedNative]::GetActiveTargets())

    # Index active monitors by LUID
    $MonitorsByLuid = @{}
    foreach ($Target in $Targets) {
        if (-not $MonitorsByLuid.ContainsKey($Targets.LuidKey)) {
            $MonitorsByLuid[$t.LuidKey] = [System.Collections.Generic.HashSet[string]]::new()
        }
        [Void]$MonitorsByLuid[$t.LuidKey].Add($Targets.MonitorName)
    }

    # Index WDDM memory counters by LUID
    $MemByLuid = @{}
    foreach ($MemCounter in $MemCounters) {
        if ($MemCounter.Name -match 'luid_0x([0-9a-fA-F]+)_0x([0-9a-fA-F]+)') {
            $Key = ([Convert]::ToUInt64($Matches[1], 16) -shl 32) -bor [Convert]::ToUInt64($Matches[2], 16)
            if (-not $MemByLuid.ContainsKey($key)) { $MemByLuid[$key] = $MemCounter }
        }
    }

    # Get WDDM data
    try { 
        (Get-CimInstance Win32_Processor).ForEach{ 
            $Device_CIM = [CimInstance]::new($_)

            # Add normalised values
            $Devices += $Device = [Device]@{ 
                Bus           = $null
                Name          = $null
                Memory        = $null
                MemoryGiB     = $null
                MemoryGiBfree = $null
                Model         = $Device_CIM.Name
                Type          = "CPU"
                Vendor        = $(
                    switch -Regex ($Device_CIM.Manufacturer) { 
                        "Advanced Micro Devices" { "AMD"; break }
                        "AMD"                    { "AMD"; break }
                        "Intel"                  { "INTEL"; break }
                        "NVIDIA"                 { "NVIDIA"; break }
                        "Microsoft"              { "MICROSOFT"; break }
                        default                  { $Device_CIM.Manufacturer -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                    }
                )
            }

            $Device.Id             = [UInt16]$Id
            $Device.Type_Id        = [UInt16]$Type_Id.($Device.Type)
            $Device.Vendor_Id      = [UInt16]$Vendor_Id.($Device.Vendor)
            $Device.Type_Vendor_Id = [UInt16]$Type_Vendor_Id.($Device.Type).($Device.Vendor)

            $Device.Name  = "$($Device.Type)#$('{0:D2}' -f $Device.Type_Id)"
            $Device.Model = (($Device.Model -split " " -replace "Processor", "CPU" -replace "Graphics", "GPU") -notmatch $Device.Type -notmatch $Device.Vendor -notmatch "@" -notmatch ".*[MG]Hz") -join " " -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "^\s*" -replace "[^ A-Z0-9\.]" -replace " \s+" -replace "\s*$"

            if (-not $Type_Vendor_Id.($Device.Type)) { $Type_Vendor_Id.($Device.Type) = @{ } }

            $Id ++
            $Vendor_Id.($Device.Vendor) ++
            $Type_Vendor_Id.($Device.Type).($Device.Vendor) ++
            if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Type_Id.($Device.Type) ++ }

            # Read CPU features
            $Device.CPUfeatures = $Session.CPUfeatures

            # Add raw data
            $Device.CIM = $Device_CIM
        }

        # Reading all PnpDevices is faster (https://www.erwinmcm.com/speed-tip-for-pnp-powershell/)
        $PnpDevices = Get-PnpDevice -Class Display

        # Live WDDM GPU memory counters (index by LUID)
        $CountersByLuid = @{ }

        (Get-CimInstance CIM_VideoController).ForEach{ 
            $Device_CIM = [CimInstance]::new($_)
            $Device_PNP = [PSCustomObject]@{ }

            if ($Counter.Name -match 'luid_0x([0-9a-fA-F]+)_0x([0-9a-fA-F]+)') {
                $Hi = [Convert]::ToUInt64($Matches[1], 16)
                $Lo = [Convert]::ToUInt64($Matches[2], 16)
                $Key = ($Hi -shl 32) -bor $Lo
                if (-not $CountersByLuid.ContainsKey($Key)) {
                    $CountersByLuid[$Key] = $Counter
                }
            }

            ($PnpDevices.Where{ $_.DeviceID -eq $Device_CIM.PNPDeviceID } | Get-PnpDeviceProperty).ForEach{ $Device_PNP | Add-Member $_.KeyName $_.Data }
            $Device_Reg = (Get-ItemProperty "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\$($Device_PNP.DEVPKEY_Device_Driver)").PSObject.Copy()

            $TotalBytes = [Math]::Max([UInt64]$Device_CIM.AdapterRAM, [uInt64]$Device_Reg.'HardwareInformation.qwMemorySize')
            # Need to find a better way to find free mem 
            # $UsedBytes  = $FreeMemCounterSamples[[UInt16]$Type_Id.("GPU")].CookedValue
            $FreeBytes  = $TotalBytes  #if ($TotalBytes -gt $UsedBytes) { $TotalBytes - $UsedBytes } else { 0 }

            $Devices += $Device = [Device]@{ 
                Bus       = $(
                    if ($Device_PNP.DEVPKEY_Device_BusNumber -is [UInt64] -or $Device_PNP.DEVPKEY_Device_BusNumber -is [UInt32]) { 
                        [Int64]$Device_PNP.DEVPKEY_Device_BusNumber
                    }
                )
                Name          = $null
                Memory        = [Math]::Max([UInt64]$Device_CIM.AdapterRAM, [UInt64]$Device_Reg.'HardwareInformation.qwMemorySize')
                MemoryGiB     = [Double]($TotalBytes / 0.05GB / 20) # Round to nearest 50MB
                MemoryGiBfree = [Double]($FreeBytes / 0.05GB / 20) # Round to nearest 50MB
                Model         = $Device_CIM.Name
                Type          = "GPU"
                Vendor        = $(
                    switch -Regex ([String]$Device_CIM.AdapterCompatibility) { 
                        "Advanced Micro Devices" { "AMD"; break }
                        "AMD"                    { "AMD"; break }
                        "Intel"                  { "INTEL"; break }
                        "NVIDIA"                 { "NVIDIA"; break }
                        "Microsoft"              { "MICROSOFT"; break }
                        default                  { $Device_CIM.AdapterCompatibility -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                    }
                )
            }

            $Device.Id             = [UInt16]$Id
            $Device.Type_Id        = [UInt16]$Type_Id.($Device.Type)
            $Device.Vendor_Id      = [UInt16]$Vendor_Id.($Device.Vendor)
            $Device.Type_Vendor_Id = [UInt16]$Type_Vendor_Id.($Device.Type).($Device.Vendor)

            # Unsupported devices start from DeviceID 100 (to not disrupt device order when running in a Citrix or RDP session)
            if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $Device.Type_Id)" }
            elseif ($Device.Type -eq "CPU") { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedCPUVendorID ++)" }
            else { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedGPUVendorID ++)" }

            $Device.Model = (((($Device.Model -split " " -replace "Processor", "CPU" -replace "Graphics", "GPU") -notmatch $Device.Type -notmatch $Device.Vendor -notmatch "$([UInt64]($Device.Memory/1GB))GB") -join " " -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "^\s*" -replace "[^ A-Z0-9\.]" -replace " \s+") + " ($([UInt64]($Device.Memory/1GB))GB)") -replace "\s*$"

            if (-not $Type_Vendor_Id.($Device.Type)) { $Type_Vendor_Id.($Device.Type) = @{ } }

            $Id ++
            $Vendor_Id.($Device.Vendor) ++
            $Type_Vendor_Id.($Device.Type).($Device.Vendor) ++
            if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Type_Id.($Device.Type) ++ }

            # Add raw data
            $Device.CIM = $Device_CIM
            # $Device.PNP = $Device_PNP
            # $Device.Reg = $Device_Reg
        }
    }
    catch { 
        Write-Message -Level Warn "WDDM device detection has failed."
    }
    Remove-Variable Device_CIM, Device_PNP, Device_Reg, PnpDevices -ErrorAction Ignore

    # Get OpenCL data
    [OpenCl.Platform]::GetPlatformIDs().ForEach{ 
        try { 
            $OpenCLplatform = $_
            # Skip devices with negative PCIbus
            ([OpenCl.Device]::GetDeviceIDs($_, [OpenCl.DeviceType]::All).Where{ $_.PCIbus -ge 0 }.ForEach{ $_ | ConvertTo-Json -EnumsAsStrings -WarningAction SilentlyContinue } | Select-Object -Unique).ForEach{ 
                $Device_OpenCL = $_ | ConvertFrom-Json -ErrorAction Ignore

                # Add normalised values
                $Device = [Device]@{ 
                    Bus       = $(
                        if ($Device_OpenCL.PCIBus -is [Int64] -or $Device_OpenCL.PCIBus -is [Int32]) { 
                            [Int64]$Device_OpenCL.PCIBus
                        }
                    )
                    Name          = $null
                    Memory        = [UInt64]$Device_OpenCL.GlobalMemSize
                    MemoryGiBfree = [Double]([Math]::Round($Device_OpenCL.GlobalMemSize / 0.05GB) / 20) # Round to nearest 50MB
                    Model         = $Device_OpenCL.Name
                    Type          = $(
                        switch -Regex ([String]$Device_OpenCL.Type) { 
                            "CPU"   { "CPU"; break }
                            "GPU"   { "GPU"; break }
                            default { [String]$Device_OpenCL.Type -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                        }
                    )
                    Vendor        = $(
                        switch -Regex ([String]$Device_OpenCL.Vendor) { 
                            "Advanced Micro Devices" { "AMD"; break }
                            "AMD"                    { "AMD"; break }
                            "Intel"                  { "INTEL"; break }
                            "NVIDIA"                 { "NVIDIA"; break }
                            "Microsoft"              { "MICROSOFT"; break }
                            default                  { [String]$Device_OpenCL.Vendor -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "[^A-Z0-9]" }
                        }
                    )
                }

                $Device.Id             = [UInt16]$Id
                $Device.Type_Id        = [UInt16]$Type_Id.($Device.Type)
                $Device.Vendor_Id      = [UInt16]$Vendor_Id.($Device.Vendor)
                $Device.Type_Vendor_Id = [UInt16]$Type_Vendor_Id.($Device.Type).($Device.Vendor)

                # Unsupported devices start from DeviceID 100 (to not disrupt device order when running in a Citrix or RDP session)
                if ($Session."Supported$($Device.Type)DeviceVendors" -contains $Device.Vendor) { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $Device.Type_Id)" }
                elseif ($Device.Type -eq "CPU") { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedCPUVendorID ++)" }
                else { $Device.Name = "$($Device.Type)#$('{0:D2}' -f $UnsupportedGPUVendorID ++)" }

                $Device.Model = (((($Device.Model -split " " -replace "Processor", "CPU" -replace "Graphics", "GPU") -notmatch $Device.Type -notmatch $Device.Vendor -notmatch "$([UInt64]($Device.Memory/1GB))GB") -join " " -replace "\(R\)|\(TM\)|\(C\)|Series|GeForce|Radeon|Intel" -replace "^\s*" -replace "[^ A-Z0-9\.]" -replace " \s+") + " ($([UInt64]($Device.Memory/1GB))GB)") -replace "\s*$"

                if (-not $Type_Vendor_Id.($Device.Type)) { $Type_Vendor_Id.($Device.Type) = @{ } }

                if ($Devices.Where{ $_.Type -eq $Device.Type -and $_.Bus -eq $Device.Bus }) { $Device = [Device]($Devices.Where{ $_.Type -eq $Device.Type -and $_.Bus -eq $Device.Bus } | Select-Object) }
                elseif ($Device.Type -eq "GPU" -and $Session.SupportedGPUDeviceVendors -contains $Device.Vendor) { 
                    $Devices += $Device

                    if (-not $Type_Vendor_Index.($Device.Type)) { $Type_Vendor_Index.($Device.Type) = @{ } }

                    $Id ++
                    $Vendor_Id.($Device.Vendor) ++
                    $Type_Vendor_Id.($Device.Type).($Device.Vendor) ++
                    $Type_Id.($Device.Type) ++
                }

                # Add OpenCL specific data
                $Device.Index                 = [UInt16]$Index
                $Device.Type_Index            = [UInt16]$Type_Index.($Device.Type)
                $Device.Vendor_Index          = [UInt16]$Vendor_Index.($Device.Vendor)
                $Device.Type_Vendor_Index     = [UInt16]$Type_Vendor_Index.($Device.Type).($Device.Vendor)
                $Device.PlatformId            = [UInt16]$PlatformId
                $Device.PlatformId_Index      = [UInt16]$PlatformId_Index.($PlatformId)
                $Device.Type_PlatformId_Index = [UInt16]$Type_PlatformId_Index.($Device.Type).($PlatformId)

                # Add raw data
                $Device.OpenCL = $Device_OpenCL

                if ($Device.OpenCL.PlatForm.Name -eq "NVIDIA CUDA") { $Device.CUDAversion = ([System.Version]($Device.OpenCL.PlatForm.Version -replace ".+CUDA ")) }

                if (-not $Type_Vendor_Index.($Device.Type)) { $Type_Vendor_Index.($Device.Type) = @{ } }
                if (-not $Type_PlatformId_Index.($Device.Type)) { $Type_PlatformId_Index.($Device.Type) = @{ } }

                $Index ++
                $Type_Index.($Device.Type) ++
                $Vendor_Index.($Device.Vendor) ++
                $Type_Vendor_Index.($Device.Type).($Device.Vendor) ++
                $PlatformId_Index.($PlatformId) ++
                $Type_PlatformId_Index.($Device.Type).($PlatformId) ++
            }
            $PlatformId ++
        }
        catch { 
            Write-Message -Level Warn "Device detection for OpenCL platform '$($OpenCLplatform.Version)' has failed."
            "$(Get-Date -Format "yyyy-MM-dd_HH:mm:ss")" >> $Session.ErrorLogFile
            $_.Exception | Format-List -Force >> $Session.ErrorLogFile
            $_.InvocationInfo | Format-List -Force >> $Session.ErrorLogFile
        }
    }
    Remove-Variable Device, OpenCLplatform -ErrorAction Ignore

    ($Devices.Where{ $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64] } | Sort-Object -Property Bus).ForEach{ 
        if ($_.Type -eq "GPU") { 
            if ($_.Vendor -eq "NVIDIA") { $_.Architecture = (Get-GPUArchitectureNvidia -Model $_.Model -ComputeCapability $_.OpenCL.DeviceCapability) }
            elseif ($_.Vendor -eq "AMD") { $_.Architecture = (Get-GPUArchitectureAMD -Model $_.Model -Architecture $_.OpenCL.Architecture) }
            else { $_.Architecture = "Other" }
        }

        $_.Slot             = [UInt16]$Slot
        $_.Type_Slot        = [UInt16]$Type_Slot.($_.Type)
        $_.Vendor_Slot      = [UInt16]$Vendor_Slot.($_.Vendor)
        $_.Type_Vendor_Slot = [UInt16]$Type_Vendor_Slot.($_.Type).($_.Vendor)

        if (-not $Type_Vendor_Slot.($_.Type)) { $Type_Vendor_Slot.($_.Type) = @{ } }

        $Slot ++
        $Type_Slot.($_.Type) ++
        $Vendor_Slot.($_.Vendor) ++
        $Type_Vendor_Slot.($_.Type).($_.Vendor) ++
    }

    $Devices.Where{ $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64] }.ForEach{ 
        $Device = $_

        $Device.Bus_Index          = @($Devices.Where{ $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64] }.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
        $Device.Bus_Type_Index     = @($Devices.Where{ $_.Type -eq $Device.Type -and $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64]}.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
        $Device.Bus_Vendor_Index   = @($Devices.Where{ $_.Vendor -eq $Device.Vendor -and $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64]}.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
        $Device.Bus_Platform_Index = @($Devices.Where{ $_.Platform -eq $Device.Platform -and $_.Model -notlike "Remote Display Adapter*" -and $_.Vendor -ne "CitrixSystemsInc" -and $_.Bus -is [Int64]}.Bus | Sort-Object).IndexOf([UInt16]$Device.Bus)
    }

    $Devices
}

filter ConvertTo-Hash { 
    # OPTIMIZATION 1: Early null, zero, and boundary validations
    if ($null -eq $_ -or [Double]::IsNaN($_)) { return "n/a" }

    $AbsVal = [Math]::Abs([Double]$_)
    if ($AbsVal -eq 0.0) { return "0.00 h/s" }

    # OPTIMIZATION 2: Inline array lookup map via high-speed string chars
    # Index 0 is an empty space for base hash values
    $Units = " kMGTPEZY" # k(ilo) in small letters, see https://en.wikipedia.org/wiki/Metric_prefix

    # OPTIMIZATION 3: High-speed value scaling loop (Bypasses [Math]::Log and [Math]::Pow)
    $Base1000 = 0
    $ScaledValue = $AbsVal

    while ($ScaledValue -ge 1000.0 -and $Base1000 -lt 8) { 
        $ScaledValue /= 1000.0
        $Base1000++
    }

    # Restore negative sign if the initial value was below zero
    if ([Double]$_ -lt 0.0) { $ScaledValue = -$ScaledValue }

    # OPTIMIZATION 4: Branch formatting layouts directly to avoid dynamic parsing engine strings
    $UnitChar = $Units[$Base1000]

    if ($ScaledValue -lt 10.0) { return "{0:n3} {1}h/s" -f $ScaledValue, $UnitChar }

    return "{0:n2} {1}h/s" -f $ScaledValue, $UnitChar
}

function Get-DecimalsFromValue { 
    # Used to limit the absolute length of a number
    # The larger the value, the less decimal digits are returned
    # Maximal $DecimalsMax are returned

    param (
        [Parameter (Mandatory = $true)]
        [Double]$Value,
        [Parameter (Mandatory = $true)]
        [UInt16]$DecimalsMax
    )

    return [Math]::Max($DecimalsMax - [Math]::Floor([Math]::Abs($Value)).ToString().Length + 1, 0)
}

function Get-Combination { 

    param (
        [Parameter (Mandatory = $true)]
        [Array]$Value,
        [Parameter (Mandatory = $false)]
        [UInt16]$SizeMax = $Value.Count,
        [Parameter (Mandatory = $false)]
        [UInt16]$SizeMin = 1
    )

    $Combination = [PSCustomObject]@{ }

    for ($I = 0; $I -lt $Value.Count; $I ++) { 
        $Combination | Add-Member @{ [Math]::Pow(2, $I) = $Value[$I] }
    }

    $CombinationKeys = $Combination.PSObject.Properties.Name

    for ($I = $SizeMin; $I -le $SizeMax; $I ++) { 
        $X = [Math]::Pow(2, $I) - 1

        while ($X -le [Math]::Pow(2, $Value.Count) - 1) { 
            [PSCustomObject]@{ 
                Combination = $CombinationKeys.Where{ $_ -band $X }.ForEach{ $Combination.$_ }
            }
            $Smallest = $X -band -$X
            $Ripple = $X + $Smallest
            $NewSmallest = $Ripple -band -$Ripple
            $Ones = ($NewSmallest / $Smallest -shr 1) - 1
            $X = $Ripple -bor $Ones
        }
    }
}

function Get-Algorithm { 

    param (
        [Parameter (Mandatory = $false)]
        [String]$Algorithm
    )

    $Algorithm = $Algorithm -replace "[^a-z0-9]+"

    if ($Session.Algorithms[$Algorithm]) { return $Session.Algorithms[$Algorithm] }

    return (Get-Culture).TextInfo.ToTitleCase($Algorithm.ToLower())
}

function Get-Region { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Region,
        [Parameter (Mandatory = $false)]
        [Switch]$List = $false
    )

    if ($List) { return $Session.Regions[$Region] }

    if ($Session.Regions[$Region]) { return $Session.Regions[$Region][0] }

    return $Region
}

function Add-CoinName { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Currency,
        [Parameter (Mandatory = $true)]
        [String]$CoinName
    )

    if (-not $Session.CoinNames[$Currency]) { 

        # Get mutex. Mutexes are shared across all threads and processes.
        # This lets us ensure only one thread is trying to write to the file at a time.
        $Mutex = [System.Threading.Mutex]::new($false, "$($Session.Branding.ProductLabel)_Add-CoinName")

        # Attempt to aquire mutex, waiting up to 1 second if necessary. If aquired, update the file and release mutex
        if ($Mutex.WaitOne(1000)) { 
            if ($CoinName = ($CoinName.Trim() -replace "[^A-Z0-9 \$\.]" -replace "coin$", " Coin" -replace "bit coin$", "Bitcoin" -replace "ERC20$" , " ERC20" -replace "TRC20$" , " TRC20" -replace " \s+" )) { 
                $Session.CoinNames[$Currency] = $CoinName
                $Session.CoinNames | ConvertTo-Json | Out-File -Path ".\Data\CoinNames.json" -ErrorAction Ignore -Force
            }
            $Mutex.ReleaseMutex()
        }

        $Mutex.Dispose()
    }
}

function Add-CurrencyAlgorithm { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$Algorithm,
        [Parameter (Mandatory = $true)]
        [String]$Currency
    )

    if (-not $Session.CurrencyAlgorithm[$Currency]) { 

        # Get mutex. Mutexes are shared across all threads and processes.
        # This lets us ensure only one thread is trying to write to the file at a time.
        $Mutex = [System.Threading.Mutex]::new($false, "$($Session.Branding.ProductLabel)_Add-CurrencyAlgorithm")

        # Attempt to aquire mutex, waiting up to 1 second if necessary. If aquired, update the file and release mutex
        if ($Mutex.WaitOne(1000)) { 
            if (-not $Session.CurrencyAlgorithm[$Currency]) { 
                $Session.CurrencyAlgorithm[$Currency] = Get-Algorithm $Algorithm
                $Session.CurrencyAlgorithm | ConvertTo-Json | Out-File -Path ".\Data\CurrencyAlgorithm.json" -ErrorAction Ignore -Force
            }
            $Mutex.ReleaseMutex()
        }

        $Mutex.Dispose()
    }
}

function Get-CurrencyFromAlgorithm { 

    param (
        [Parameter (Mandatory = $false)]
        [String]$Algorithm
    )

    # Workaround for 'An error occurred while enumerating through a collection: Collection was modified after the enumerator was instantiated.'
    # [array]... evaluates the keys at that exact millisecond and puts them in a separate, unmodifiable list
    return ([Array]$Session.CurrencyAlgorithm.Keys).Where{ $Session.CurrencyAlgorithm.$_ -eq $Algorithm }
}

function Get-EquihashCoinPers { 

    param (
        [Parameter (Mandatory = $false)]
        [String]$Command = "",
        [Parameter (Mandatory = $false)]
        [String]$Currency = "",
        [Parameter (Mandatory = $false)]
        [String]$DefaultCommand = ""
    )

    if ($Currency) { 
        if ($Session.EquihashCoinPers[$Currency]) { 
            return "$($Command)$($Session.EquihashCoinPers[$Currency])"
        }
    }

    return $DefaultCommand
}

function Get-PoolBaseName { 

    param (
        [Parameter (Mandatory = $false)]
        [String[]]$PoolNames
    )

    return ($PoolNames -replace "24hr$|plus$")
}

function Get-Version { 

    $Headers = @{ "Accept" = "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,image/apng,*/*;q=0.8"; "Cache-Control" = "no-cache" }
    $Useragent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/66.0.3359.181 Safari/537.36"

    $URL = "https://raw.githubusercontent.com/UselessGuru/UG-Miner/main/Version.txt"
    $APIallowedFailureCount = 3
    do { 
        try { Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null } catch { if ($Error) { $Error.Remove($Error[0]) } }
        $APIallowedFailureCount --
    } until ($APIdata.StatusCode -in @(200, 404) -or $APIerror.Message -eq "The response ended prematurely. (ResponseEnded)" -or $APIallowedFailureCount -eq 0)

    if (-not $APIError -and ($UpdateVersion = $APIdata.Content | ConvertFrom-Json)) { 
        $Session.CheckedForUpdate = [DateTime]::Now

        if ($Session.Branding.ProductLabel -and [System.Version]$UpdateVersion.Version -gt $Session.Branding.Version) { 
            if ($UpdateVersion.AutoUpdate) { 
                if ($Session.Config.AutoUpdate) { 
                    Write-Message -Level Verbose "Version checker: New version v$($UpdateVersion.Version) found. Starting update..."
                    try { 
                        [Console]::SetCursorPosition($Session.CursorPosition.X, $Session.CursorPosition.Y)
                        Write-Host " ✔" -ForegroundColor Green
                    } catch { if ($Error) { $Error.Remove($Error[0]) } }
                    Initialize-AutoUpdate -UpdateVersion $UpdateVersion
                }
                else { 
                    Write-Message -Level Verbose "Version checker: New version v$($UpdateVersion.Version) found. Auto Update is disabled in config - You must update manually."
                    try { 
                        [Console]::SetCursorPosition($Session.CursorPosition.X, $Session.CursorPosition.Y)
                        Write-Host " ✔" -ForegroundColor Green
                    } catch { if ($Error) { $Error.Remove($Error[0]) } }
                }
            }
            else { 
                Write-Message -Level Verbose "Version checker: New version is available. v$($UpdateVersion.Version) does not support auto-update. You must update manually."
                try { 
                    [Console]::SetCursorPosition($Session.CursorPosition.X, $Session.CursorPosition.Y)
                    Write-Host " ✔" -ForegroundColor Green
                } catch { if ($Error) { $Error.Remove($Error[0]) } }
            }
            if ($Session.Config.ShowChangeLog) { 
                Start-Process "https://github.com/UselessGuru/UG-Miner/releases/tag/v$($UpdateVersion.Version)"
            }
        }
        else { 
            Write-Message -Level Verbose "Version checker: $($Session.Branding.ProductLabel) v$($Session.Branding.Version) is current - no update available."
            try { 
                [Console]::SetCursorPosition($Session.CursorPosition.X, $Session.CursorPosition.Y)
                Write-Host " ✔" -ForegroundColor Green
            } catch { if ($Error) { $Error.Remove($Error[0]) } }
        }
    }
    else { 
        Write-Message -Level Warn "Version checker could not contact update server.$(if ($APIerror) { " ($($APIerror.Message))" })"
        try { 
            [Console]::SetCursorPosition($Session.CursorPosition.X, $Session.CursorPosition.Y)
            Write-Host " ✖" -ForegroundColor Red
        } catch { if ($Error) { $Error.Remove($Error[0]) } }
    }
}

function Initialize-AutoUpdate { 

    param (
        [Parameter (Mandatory = $true)]
        [PSCustomObject]$UpdateVersion
    )

    Set-Location $Session.MainPath
    if (-not [System.IO.File]::Exists(".\AutoUpdate")) { [Void](New-Item -Path . -Name "AutoUpdate" -ItemType Directory) }
    if (-not [System.IO.File]::Exists(".\Logs")) { [Void](New-Item -Path . -Name "Logs" -ItemType Directory) }

    $UpdateLog = ".\Logs\AutoUpdateLog_$(Get-Date -Format "yyyy-MM-dd_HH-mm-ss").txt"
    $UpdateScript = ".\AutoUpdate\$($UpdateVersion.UpdateScript -replace ".+/")"
    $UpdateScriptURL = $UpdateVersion.UpdateScript

    # Download update script
    try { 
        $CursorPosition = $Host.UI.RawUI.CursorPosition
        "Downloading update script '$($UpdateScript)'..." | Tee-Object -FilePath $UpdateLog -Append | Write-Message -Level Verbose
        try { 
            Invoke-WebRequest -Uri $UpdateScriptURL -OutFile $UpdateScript -TimeoutSec 15 2>$null 3>$null 4>$null 5>$null 6>$null
            [Console]::SetCursorPosition((31  + $UpdateScript.length), $CursorPosition.y)
            Write-Host " ✔" -ForegroundColor Green
        }
        catch { 
            [Console]::SetCursorPosition((31 + $UpdateScript.length), $CursorPosition.y)
            Write-Host " ✖" -ForegroundColor Red
        }
        $CursorPosition = $Host.UI.RawUI.CursorPosition
       "Executing update script '$($UpdateScript)'..." | Tee-Object -FilePath $UpdateLog -Append | Write-Message -Level Verbose
        try { 
            . $UpdateScript
            [Console]::SetCursorPosition((29 + $UpdateScript.length), $CursorPosition.y)
            Write-Host " ✔" -ForegroundColor Green
        }
        catch { 
            [Console]::SetCursorPosition((29 + $UpdateScript.length), $CursorPosition.y)
            Write-Host " ✖" -ForegroundColor Red
            "Error executing update script '$($UpdateScript)'. Please update manually." | Tee-Object -FilePath $UpdateLog -Append | Write-Message -Level Verbose
        }
    }
    catch { 
        try { 
            [Console]::SetCursorPosition(29, $CursorPosition.y)
            Write-Host " ✖" -ForegroundColor Red
        }
        catch { if ($Error) { $Error.Remove($Error[0]) } }
        "Downloading update script failed. Cannot complete auto-update :-(" | Tee-Object -FilePath $UpdateLog -Append | Write-Message -Level Error
    }
}

function Update-PoolWatchdog { 

    param (
        [Parameter (Mandatory = $true)]
        $Pools
    )

    # Apply watchdog to pools
    if ($Session.Config.Watchdog -and $Session.Config.PoolName.Count -gt 1) { 
        # We assume that miner is up and running, so watchdog timer is not relevant
        if ($RelevantWatchdogTimers = $Session.WatchdogTimers.Where{ $_.MinerName -notin $Session.MinersRunning }) { 
            # Only pools with a corresponding watchdog timer object are of interest
            if ($RelevantPools = $Pools.Where{ $RelevantWatchdogTimers.PoolName -contains $_.Name }) { 

                # Add miner reason "Pool suspended by watchdog 'all algorithms'", only if more than one pool
                ($RelevantWatchdogTimers | Group-Object -Property PoolName).ForEach{ 
                    if ($Session.Config.PoolName.Count -gt 1 -and $_.Count -ge 2 * $Session.WatchdogCount * ($_.Group.DeviceNames | Sort-Object -Unique).Count) { 
                        $Group = $_.Group
                        if ($PoolsToSuspend = $RelevantPools.Where{ $_.Name -eq $Group[0].PoolName }) { 
                            $PoolsToSuspend.ForEach{ [Void]$_.Reasons.Add("Pool suspended by watchdog [all algorithms]") }
                            Write-Message -Level Warn "Pool '$($Group[0].PoolName) [all algorithms]' is suspended by watchdog until $(($Group.Kicked | Sort-Object -Top 1).AddSeconds($Session.WatchdogReset).ToLocalTime().ToString("T"))."
                        }
                    }
                }
                Remove-Variable Group, PoolsToSuspend -ErrorAction Ignore

                if ($RelevantPools = $RelevantPools.Where{ -not ($_.Reasons -match "Pool suspended by watchdog .+") }) { 
                    # Add miner reason "Pool suspended by watchdog 'Algorithm [AlgorithmVariant]'"
                    ($RelevantWatchdogTimers | Group-Object -Property PoolName, AlgorithmVariant).ForEach{ 
                        if ($_.Count -ge 2 * $Session.WatchdogCount * ($_.Group.DeviceNames | Sort-Object -Unique).Count) { 
                            $Group = $_.Group
                            if ($PoolsToSuspend = $RelevantPools.Where{ $_.Name -eq $Group[0].PoolName -and $_.AlgorithmVariant -eq $Group[0].AlgorithmVariant }) { 
                                $PoolsToSuspend.ForEach{ [Void]$_.Reasons.Add("Pool suspended by watchdog [Algorithm $($Group[0].AlgorithmVariant)]") }
                                Write-Message -Level Warn "Pool '$($Group[0].PoolName) [Algorithm $($Group[0].AlgorithmVariant)]' is suspended by watchdog until $(($Group.Kicked | Sort-Object -Top 1).AddSeconds($Session.WatchdogReset).ToLocalTime().ToString("T"))."
                            }
                        }
                    }
                    Remove-Variable Group, PoolsToSuspend -ErrorAction Ignore
                }
            }
            Remove-Variable RelevantPools 
        }
        Remove-Variable RelevantWatchdogTimers
    }

    return $Pools
}

function Test-IsPrime { 

    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [long]$Number
    )

    process { 
        # 1. Eliminate numbers less than or equal to 1
        if ($Number -le 1) { return $false }

        # 2. Check the only even prime
        if ($Number -eq 2) { return $true }

        # 3. Eliminate all other even numbers instantly
        if (($Number -band 1) -eq 0) { return $false }

        # 4. Trial division up to the square root
        # We step by 2 (checking only odd numbers: 3, 5, 7, etc.)
        $Boundary = [Math]::Sqrt($Number)

        # Using a raw .NET-style while loop for maximum execution speed
        $i = 3
        while ($i -le $Boundary) { 
            if (($Number % $i) -eq 0) { 
                return $false
            }
            $i += 2
        }

        return $true
    }
}

function Update-AllDAGdata { 

    param (
        [Parameter (Mandatory = $true)]
        [System.Management.Automation.OrderedHashtable]$DAGdata
    )

    # Update on script start, once every 24hrs or if unable to get data from source on last attempt
    $URL = "https://whattomine.com/coins.json"
    if ($DAGdata.Updated.$URL -lt $Session.ScriptStartTime.AddMinutes(-3) -or $DAGdata.Updated.$URL -lt [DateTime]::Now.ToUniversalTime().AddDays(-1)) { 
        # Get block data for from whattomine.com
        $APIallowedFailureCount = 3
        do { 
            try { 
                Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null
            }
            catch { 
                Remove-Variable APIerror -ErrorAction Ignore
                if ($Error) { $Error.Remove($Error[0]) } 
            }
            $APIallowedFailureCount --
            if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
        } until ($APIdata.StatusCode -in @(200, 404) -or $APIallowedFailureCount -eq 0)

        if ($APIerror) { 
            Write-Message -Level Error "Update-AllDAGdata: Query to '$URL' failed ($($APIerror.Message))"
        }
        elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CurrencyDAGdataResponse = $APIdata.Content | ConvertFrom-Json)) { 
            if ($CurrencyDAGdataResponse.coins.PSObject.Properties.Name) { 
                $CurrencyDAGdataResponse.coins.PSObject.Properties.Name.Where{ $CurrencyDAGdataResponse.coins.$_.tag -ne "NICEHASH" }.ForEach{ 
                    if ($AlgorithmNorm = Get-Algorithm $CurrencyDAGdataResponse.coins.$_.algorithm) { 
                        $Currency = $CurrencyDAGdataResponse.coins.$_.tag
                        Add-CoinName -Currency $Currency -CoinName $($_ -replace '-.+$')
                        if ($AlgorithmNorm -match $Session.RegexAlgoHasDAG) { 
                            if ([UInt64]($CurrencyDAGdataResponse.coins.$_.last_block) -ge $DAGdata.Currency.$Currency.BlockHeight) { 
                                $CurrencyDAGdata = Get-DAGdata -BlockHeight $CurrencyDAGdataResponse.coins.$_.last_block -Algorithm $AlgorithmNorm -Currency $Currency -EpochReserve 2
                                if ($CurrencyDAGdata.BlockHeight -and $CurrencyDAGdata.Algorithm -match $Session.RegexAlgoHasDAG) { 
                                    $CurrencyDAGdata.Updated = [DateTime]::Now.ToUniversalTime()
                                    $CurrencyDAGdata.URL     = $URL

                                    $DAGdata.Currency.$Currency = $CurrencyDAGdata
                                }
                                else { 
                                    Write-Message -Level Warn "Failed to load DAG data for '$Currency' from '$URL'."
                                }
                            }
                        }
                    }
                }
                $DAGdata.Updated.$URL = ([DateTime]::Now.ToUniversalTime())
                Write-Message -Level Info "Loaded DAG data from '$URL'..."
            }
            else { 
                Write-Message -Level Warn "Failed to load DAG data from '$URL'."
            }
        }
        else { 
            Write-Message -Level Warn "Failed to load DAG data from '$URL'."
        }
    }

    # Update on script start, once every 24hrs or if unable to get data from source on last attempt
    $URL = "https://pool.rplant.xyz/api/currencies"
    if ($DAGdata.Updated.$URL -lt $Session.ScriptStartTime.AddMinutes(-3) -or $DAGdata.Updated.$URL -lt [DateTime]::Now.ToUniversalTime().AddDays(-1)) { 
        # Get block data for from whattomine.com
        $APIallowedFailureCount = 3
        do { 
            try {
                Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null
            }
            catch { 
                Remove-Variable APIerror -ErrorAction Ignore
                if ($Error) { $Error.Remove($Error[0]) }
            }
            $APIallowedFailureCount --
            if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
        } until ($APIdata.StatusCode -in @(200, 404) -or $APIallowedFailureCount -eq 0)

        if ($APIerror) { 
            Write-Message -Level Error "Update-AllDAGdata: Query to '$URL' failed ($($APIerror.Message))"
        }
        elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CurrencyDAGdataResponse = $APIdata.Content | ConvertFrom-Json)) { 
            if ($CurrencyDAGdataResponse.PSObject.Properties.Name) { 
                $CurrencyDAGdataResponse.PSObject.Properties.Name.ForEach{ 
                    $Currency = $_
                    if ($AlgorithmNorm = Get-Algorithm $CurrencyDAGdataResponse.$Currency.algo) { 
                        Add-CoinName -Currency $Currency -CoinName $($CurrencyDAGdataResponse.$Currency.Name -replace '-.+$')
                        if ($AlgorithmNorm -match $Session.RegexAlgoHasDAG) { 
                            if ([UInt64]($CurrencyDAGdataResponse.$Currency.height) -ge $DAGdata.Currency.$Currency.BlockHeight) { 
                                $CurrencyDAGdata = Get-DAGdata -BlockHeight $CurrencyDAGdataResponse.$Currency.height -Algorithm $AlgorithmNorm -Currency $Currency -EpochReserve 2
                                if ($CurrencyDAGdata.BlockHeight -and $CurrencyDAGdata.Algorithm -match $Session.RegexAlgoHasDAG) { 
                                    $CurrencyDAGdata.Updated = [DateTime]::Now.ToUniversalTime()
                                    $CurrencyDAGdata.URL     = $URL

                                    $DAGdata.Currency.$Currency = $CurrencyDAGdata
                                }
                                else { 
                                    Write-Message -Level Warn "Failed to load DAG data for '$Currency' from '$URL'."
                                }
                            }
                        }
                    }
                }
                $DAGdata.Updated.$URL = ([DateTime]::Now.ToUniversalTime())
                Write-Message -Level Info "Loaded DAG data from '$URL'..."
            }
            else { 
                Write-Message -Level Warn "Failed to load DAG data from '$URL'."
            }
        }
        else { 
            Write-Message -Level Warn "Failed to load DAG data from '$URL'."
        }
    }

    # ZPool also supplies SCC DAG data
    $Currency = "SCC"
    if (-not $Session.BrainData.ZPool.Where{ $_.Currency -eq $Currency }) { 
        # Update on script start, once every 24hrs or if unable to get data from source on last attempt
        if ($Session.CurrencyAlgorithm[$Currency]) { 
            $URL = "https://www.coinexplorer.net/api/v1/SCC/block/latest"
            if ($DAGdata.Currency.$Currency.Updated -lt $Session.ScriptStartTime.AddMinutes(-3) -or $DAGdata.Updated.$URL -lt [DateTime]::Now.ToUniversalTime().AddDays(-1)) { 
                # Get block data from StakeCube block explorer
                $APIallowedFailureCount =3
                do { 
                    try {
                        Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null
                    }
                    catch { 
                        Remove-Variable APIerror -ErrorAction Ignore
                        if ($Error) { $Error.Remove($Error[0]) }
                    }
                    $APIallowedFailureCount --
                    if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
                } until ($APIdata.StatusCode -in @(200, 404) -or $APIallowedFailureCount -eq 0)

                if ($APIerror) { 
                    Write-Message -Level Error "Update-AllDAGdata: Query to '$URL' failed ($($APIerror.Message))"
                }
                elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CurrencyDAGdataResponse = [UInt64](($APIdata.Content | ConvertFrom-Json).result.height))) { 
                    if ($CurrencyDAGdataResponse -gt $DAGdata.Currency.$Currency.BlockHeight) { 
                        $CurrencyDAGdata = Get-DAGdata -BlockHeight $CurrencyDAGdataResponse -Currency $Currency -EpochReserve 2
                        if ($CurrencyDAGdata.Epoch) { 
                            $CurrencyDAGdata.Updated = [DateTime]::Now.ToUniversalTime()
                            $CurrencyDAGdata.URL     = $URL

                            $DAGdata.Currency.$Currency = $CurrencyDAGdata
                            $DAGdata.Updated.$URL = ([DateTime]::Now.ToUniversalTime())
                            Write-Message -Level Info "Loaded DAG data from '$URL'..."
                        }
                        else { 
                            Write-Message -Level Warn "Failed to load DAG data for '$Currency' from '$URL'."
                        }
                    }
                }
                else { 
                    Write-Message -Level Warn "Failed to load DAG data from '$URL'."
                }
            }
        }
    }

    # ZPool also supplies PHI DAG data
    $Currency = "PHI"
    if (-not $Session.BrainData.ZPool.Where{ $_.Currency -eq $Currency }) { 
        # Update on script start, once every 24hrs or if unable to get data from source on last attempt
        if ($Session.CurrencyAlgorithm[$Currency]) { 
            $URL = "https://explorer.phicoin.net/api/getblockcount"
            if ($DAGdata.Currency.$Currency.Updated -lt $Session.ScriptStartTime.AddMinutes(-3) -or $DAGdata.Updated.$URL -lt [DateTime]::Now.ToUniversalTime().AddDays(-1)) { 
                # Get block data from PHI block explorer
                $APIallowedFailureCount = 3
                do { 
                    try {
                        Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null
                    }
                    catch { 
                        Remove-Variable APIerror -ErrorAction Ignore
                        if ($Error) { $Error.Remove($Error[0]) }
                    }
                    $APIallowedFailureCount --
                    if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
                } until ($APIdata.StatusCode -in @(200, 404) -or $APIallowedFailureCount -eq 0)

                if ($APIerror) { 
                    Write-Message -Level Error "Update-AllDAGdata: Query to '$URL' failed ($($APIerror.Message))"
                }
                elseif ($APIdata.Content -gt $DAGdata.Currency.$Currency.BlockHeight) { 
                    $CurrencyDAGdata = Get-DAGdata -BlockHeight $APIdata.Content -Currency $Currency -EpochReserve 0
                    if ($CurrencyDAGdata.Epoch -ge 0) { 
                        $CurrencyDAGdata.Updated = [DateTime]::Now.ToUniversalTime()
                        $CurrencyDAGdata.URL     = $URL

                        $DAGdata.Currency.$Currency = $CurrencyDAGdata
                        $DAGdata.Updated.$URL = ([DateTime]::Now.ToUniversalTime())
                        Write-Message -Level Info "Loaded DAG data from '$URL'..."
                    }
                    else { 
                        Write-Message -Level Warn "Failed to load DAG data for '$Currency' from '$URL'."
                    }
                }
                else { 
                    Write-Message -Level Warn "Failed to load DAG data from '$URL'."
                }
            }
        }
    }

    # Zpool also supplies MEWC DAG data
    # pool.rplant.xyz also provides DAG information
    $Currency = "MEWC"
    if (-not $Session.BrainData.ZPool.Where{ $_.Currency -eq $Currency }) { 
        # Update on script start, once every 24hrs or if unable to get data from source on last attempt
        if ($Session.CurrencyAlgorithm[$Currency]) { 
            $URL = "https://api.mewccrypto.com/mining-info"
            if ($DAGdata.Currency.$Currency.Updated -lt $Session.ScriptStartTime.AddMinutes(-3) -or $DAGdata.Updated.$URL -lt [DateTime]::Now.ToUniversalTime().AddDays(-1)) { 
                # Get block data from MeowCoin block explorer
                $APIallowedFailureCount = 3
                do { 
                    try {
                        Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null
                    }
                    catch { 
                        Remove-Variable APIerror -ErrorAction Ignore
                        if ($Error) { $Error.Remove($Error[0]) }
                    }
                    $APIallowedFailureCount --
                    if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
                } until ($APIdata.StatusCode -in @(200, 404) -or $APIallowedFailureCount -eq 0)

                if ($APIerror) { 
                    Write-Message -Level Error "Update-AllDAGdata: Query to '$URL' failed ($($APIerror.Message))"
                }
                elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CurrencyDAGdataResponse = [UInt64]($APIdata.Content | ConvertFrom-Json).block_height)) { 
                    if ($CurrencyDAGdataResponse -gt $DAGdata.Currency.$Currency.BlockHeight) { 
                        $CurrencyDAGdata = Get-DAGdata -BlockHeight $CurrencyDAGdataResponse -Currency $Currency -EpochReserve 2
                        if ($CurrencyDAGdata.Epoch -ge 0) { 
                            $CurrencyDAGdata.Updated = [DateTime]::Now.ToUniversalTime()
                            $CurrencyDAGdata.URL     = $URL

                            $DAGdata.Currency.$Currency = $CurrencyDAGdata
                            $DAGdata.Updated.$URL = ([DateTime]::Now.ToUniversalTime())
                            Write-Message -Level Info "Loaded DAG data from '$URL'..."
                        }
                        else { 
                            Write-Message -Level Warn "Failed to load DAG data for '$Currency' from '$URL'."
                        }
                    }
                }
                else { 
                    Write-Message -Level Warn "Failed to load DAG data from '$URL'."
                }
            }
        }
    }

    # Update on script start, once every 24hrs or if unable to get data from source on last attempt
    # pool.rplant.xyz also provides DAG information
    $Currency = "LAX"
    if ($Session.CurrencyAlgorithm[$Currency]) { 
        $URL = "https://explorer.parallaxchain.org/api/v2/stats"
        if ($DAGdata.Currency.$Currency.Updated -lt $Session.ScriptStartTime.AddMinutes(-3) -or $DAGdata.Updated.$URL -lt [DateTime]::Now.ToUniversalTime().AddDays(-1)) { 
            # Get block data from Parallax block explorer
            $APIallowedFailureCount = 3
            do { 
                try {
                    Remove-Variable APIerror -ErrorAction Ignore; $APIdata = Invoke-WebRequest -Uri $URL -TimeoutSec 3 -Headers $Headers -UserAgent $UserAgent -AllowInsecureRedirect -SkipCertificateCheck -ErrorAction Ignore -ErrorVariable APIerror 2>$null 3>$null 4>$null 5>$null 6>$null
                }
                catch { 
                    Remove-Variable APIerror -ErrorAction Ignore
                    if ($Error) { $Error.Remove($Error[0]) }
                }
                $APIallowedFailureCount --
                if (-not $APIdata -and $APIallowedFailureCount -gt 0) { Start-Sleep -Seconds 3 }
            } until ($APIdata.StatusCode -in @(200, 404) -or $APIallowedFailureCount -eq 0)

            if ($APIerror) { 
                Write-Message -Level Error "Update-AllDAGdata: Query to '$URL' failed ($($APIerror.Message))"
            }
            elseif ($APIdata.Content -and (Test-Json $APIdata.Content -ErrorAction Ignore) -and ($CurrencyDAGdataResponse = [UInt64](($APIdata.Content | ConvertFrom-Json).total_blocks))) { 
                if ($CurrencyDAGdataResponse -gt $DAGdata.Currency.$Currency.BlockHeight) { 
                    $CurrencyDAGdata = Get-DAGdata -BlockHeight $CurrencyDAGdataResponse -Currency $Currency -EpochReserve 2
                    if ($CurrencyDAGdata.Epoch -ge 0) { 
                        $CurrencyDAGdata.Updated = [DateTime]::Now.ToUniversalTime()
                        $CurrencyDAGdata.URL     = $URL

                        $DAGdata.Currency.$Currency = $CurrencyDAGdata
                        $DAGdata.Updated.$URL       = ([DateTime]::Now.ToUniversalTime())
                        Write-Message -Level Info "Loaded DAG data from '$URL'..."
                    }
                    else { 
                        Write-Message -Level Warn "Failed to load DAG data for '$Currency' from '$URL'."
                    }
                }
            }
        }
    }

    if ($DAGdata.Updated.Keys.Where{ $DAGdata.Updated.$_ -gt $Session.Timer }) { 
        # At least one DAG was updated, get maximum DAG size per algorithm
        $CurrencyDAGdataKeys = @($DAGdata.Currency.Keys) # Store as array to avoid error 'An error occurred while enumerating through a collection: Collection was modified; enumeration operation may not execute.'

        foreach ($Algorithm in @($CurrencyDAGdataKeys.ForEach{ $DAGdata.Currency.$_.Algorithm }) | Select-Object -Unique) { 
            $DAGdata.Algorithm.$Algorithm = [System.Collections.SortedList]@{ 
                BlockHeight = [UInt32]($CurrencyDAGdataKeys.Where{ $DAGdata.Currency.$_.Algorithm -eq $Algorithm }.ForEach{ $DAGdata.Currency.$_.BlockHeight } | Measure-Object -Maximum).Maximum
                DAGsize     = [UInt64]($CurrencyDAGdataKeys.Where{ $DAGdata.Currency.$_.Algorithm -eq $Algorithm }.ForEach{ $DAGdata.Currency.$_.DAGsize } | Measure-Object -Maximum).Maximum
                Epoch       = [UInt16]($CurrencyDAGdataKeys.Where{ $DAGdata.Currency.$_.Algorithm -eq $Algorithm }.ForEach{ $DAGdata.Currency.$_.Epoch } | Measure-Object -Maximum).Maximum
            }
            $DAGdata.Algorithm.$Algorithm.Algorithm = $Algorithm
            $DAGdata.Algorithm.$Algorithm.Currency = [String]($CurrencyDAGdataKeys.Where{ $DAGdata.Currency.$_.DAGsize -eq $DAGdata.Algorithm.$Algorithm.DAGsize -and $DAGdata.Currency.$_.Algorithm -eq $Algorithm })
            $DAGdata.Algorithm.$Algorithm.CoinName = [String]$Session.CoinNames[$DAGdata.Algorithm.$Algorithm.Currency]
            $DAGdata.Algorithm.$Algorithm.Updated  = [DateTime]$DAGData.Currency[$DAGdata.Algorithm.$Algorithm.Currency].Updated
            $DAGdata.Algorithm.$Algorithm.URL      = [String]$DAGData.Currency[$DAGdata.Algorithm.$Algorithm.Currency].URL
        }

        # Add default '*' (equal to highest)
        $DAGdata.Currency."*" = [System.Collections.SortedList]@{ 
            BlockHeight = [UInt32]($CurrencyDAGdataKeys.ForEach{ $DAGdata.Currency.$_.BlockHeight } | Measure-Object -Maximum).Maximum
            Currency    = "*"
            DAGsize     = [UInt64]($CurrencyDAGdataKeys.ForEach{ $DAGdata.Currency.$_.DAGsize } | Measure-Object -Maximum).Maximum
            Epoch       = [UInt16]($CurrencyDAGdataKeys.ForEach{ $DAGdata.Currency.$_.Epoch } | Measure-Object -Maximum).Maximum
        }
        $DAGdata | ConvertTo-Json -Depth 5 | Out-File -LiteralPath ".\Data\DAGdata.json" -Force
    }

    return $DAGdata
}

function Get-DAGdata { 

    param (
        [Parameter (Mandatory = $true)]
        [UInt32]$BlockHeight,
        [Parameter (Mandatory = $true)]
        [String]$Currency,
        [Parameter (Mandatory = $false)]
        [String]$Algorithm = $Session.CurrencyAlgorithm[$Currency],
        [Parameter (Mandatory = $false)]
        [Int16]$EpochReserve = 0
    )

    if ($Algorithm) { 
        $Epoch = Get-DAGepoch -BlockHeight $BlockHeight -Algorithm $Algorithm -EpochReserve $EpochReserve

        return [System.Collections.SortedList]@{ 
            Algorithm   = $Algorithm
            BlockHeight = [UInt32]$BlockHeight
            CoinName    = [String]$Session.CoinNames[$Currency]
            Currency    = $Currency
            DAGsize     = [UInt64](Get-DAGSize -Epoch $Epoch -Currency $Currency)
            Epoch       = [UInt32]$Epoch
        }
    }

    return [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase)
}

function Get-DAGsize { 

    param (
        [Parameter (Mandatory = $true)]
        [UInt32]$Epoch,
        [Parameter (Mandatory = $true)]
        [String]$Currency
    )

    switch ($Currency) { 
        "CFX" { 
            $DatasetBytesInit = 4GB
            $DatasetBytesGrowth = 16MB
            $MixBytes = 256
            $Size = $DatasetBytesInit + ($DatasetBytesGrowth * $Epoch) - $MixBytes
            while (-not (Test-IsPrime ($Size / $MixBytes))) { 
                $Size -= 2 * $MixBytes
            }
            break
        }
        "ERG" { 
            # https://github.com/RainbowMiner/RainbowMiner/issues/2102
            $Size = 64MB
            $BlockHeight = [Math]::Min($BlockHeight, 4198400)
            if ($BlockHeight -ge 614400) { 
                $P = [Math]::Floor(($BlockHeight - 614400) / 51200) + 1
                while ($P-- -gt 0) { 
                    $Size = [Math]::Floor($Size / 100) * 105
                }
            }
            $Size *= 31
            break
        }
        "EVR" { 
            $DatasetBytesInit = 3GB
            $DatasetBytesGrowth = 8MB
            $MixBytes = 128
            $Size = $DatasetBytesInit + ($DatasetBytesGrowth * $Epoch) - $MixBytes
            while (-not (Test-IsPrime ($Size / $MixBytes))) { 
                $Size -= 2 * $MixBytes
            }
            break
        }
        "IRON" { 
            # IRON (FishHash) has a static DAG size of 4608MB (Ethash epoch 448, https://github.com/iron-fish/fish-hash/blob/main/FishHash.pdf Chapter 4)
            $Size = 4608MB
            break
        }
        "KLS" { 
            # KLS (KarlsenHash) is based on FishHash and has a static DAG size of 4608MB (Ethash epoch 448, https://github.com/iron-fish/fish-hash/blob/main/FishHash.pdf Chapter 4)
            $Size = 4608MB
            break
        }
        "MEWC" { 
            if ($Epoch -ge 110) { $Epoch *= 4 } # https://github.com/Meowcoin-Foundation/meowpowminer/blob/6e1f38c1550ab23567960699ba1c05aad3513bcd/libcrypto/ethash.hpp#L48 & https://github.com/Meowcoin-Foundation/meowpowminer/blob/6e1f38c1550ab23567960699ba1c05aad3513bcd/libcrypto/ethash.cpp#L249C1-L254C6
            $DatasetBytesInit = 1GB
            $DatasetBytesGrowth = 8MB
            $MixBytes = 128
            $Size = $DatasetBytesInit + ($DatasetBytesGrowth * $Epoch) - $MixBytes
            while (-not (Test-IsPrime ($Size / $MixBytes))) { 
                $Size -= 2 * $MixBytes
            }
            break
        }
        default { 
            $DatasetBytesInit = 1GB
            $DatasetBytesGrowth = 8MB
            $MixBytes = 128
            $Size = $DatasetBytesInit + ($DatasetBytesGrowth * $Epoch) - $MixBytes
            while (-not (Test-IsPrime ($Size / $MixBytes))) { 
                $Size -= 2 * $MixBytes
            }
        }
    }

    return [UInt64]$Size
}

function Get-DAGepoch { 

    param (
        [Parameter (Mandatory = $true)]
        [UInt32]$BlockHeight,
        [Parameter (Mandatory = $true)]
        [String]$Algorithm,
        [Parameter (Mandatory = $true)]
        [UInt16]$EpochReserve
    )

    switch ($Algorithm) { 
        "Autolykos2" { $BlockHeight -= 416768; break } # Epoch 0 starts @ 417792
        "FiroPow"    { if ($BlockHeight -gt 1205100) { return 700 } } # https://github.com/firoorg/firo/pull/1648/commits/436d5627bb9b9be6d32f4a24c2fc611e79325189 & https://github.com/firoorg/firo/commit/a3a4be2685ca99b1343de81367596655617a2974
        "FishHash"   { return 448 } # IRON (FishHash) has static DAG size of 4608MB (Ethash epoch 448, https://github.com/iron-fish/fish-hash/blob/main/FishHash.pdf Chapter 4)
        "PhiHash"    { return [Math]::Floor(((Get-Date) - [DateTime]::ParseExact("11/06/2023", "MM/dd/yyyy", $null)).TotalDays / 365.25) - 1 }
        default      { }
    }

    return [Math]::Floor($BlockHeight / (Get-DAGepochLength -BlockHeight $BlockHeight -Algorithm $Algorithm)) + $EpochReserve
}

function Get-DAGepochLength { 

    param (
        [Parameter (Mandatory = $true)]
        [UInt32]$BlockHeight,
        [Parameter (Mandatory = $true)]
        [String]$Algorithm
    )

    switch ($Algorithm) { 
        "Autolykos2"      { return 1024 }
        "EtcHash"         { if ($BlockHeight -ge 11700000) { return 60000 } else { return 30000 } }
        "EthashSHA256"    { return 4000 }
        "EvrProgPow"      { return 12000 }
        "FiroPow"         { return 1300 }
        "KawPow"          { return 7500 }
        "MeowPow"         { return 7500 } # https://github.com/Meowcoin-Foundation/meowpowminer/blob/6e1f38c1550ab23567960699ba1c05aad3513bcd/libcrypto/ethash.hpp#L32
        "Octopus"         { return 524288 }
        "PhiHash"         { return 7500 } # https://github.com/PhicoinProject/phihashminer_v2/blob/main/README.md
        "SCCpow"          { return 3240 } # https://github.com/stakecube/sccminer/commit/16bdfcaccf9cba555f87c05f6b351e1318bd53aa#diff-200991710fe4ce846f543388b9b276e959e53b9bf5c7b7a8154b439ae8c066aeR32
        "ProgPowTelestai" { return 12000 }
        default           { return 30000 }
    }
}

function Get-Median { 

    param (
        [Parameter (Mandatory = $true)]
        [Double[]]$Numbers
    )

    $Numbers = $Numbers | Sort-Object
    $Count = $Numbers.Count

    if ($Count % 2 -eq 0) { 
        # Even number of elements, median is the average of the two middle elements
        return ($Numbers[$Count / 2 - 1] + $Numbers[$Count / 2]) / 2
    }
    else { 
        # Odd number of elements, median is the middle element
        return $Numbers[($Count - 1) / 2]
    }
}

function Hide-Console { 
    # https://stackoverflow.com/questions/3571627/show-hide-the-console-window-of-a-c-sharp-console-application
    if ($host.Name -eq "ConsoleHost") { 
        if ($ConsoleWindowHandle = [Console.Window]::GetConsoleWindow()) { 
            # 0 = SW_HIDE
            [Void][Console.Window]::ShowWindow($ConsoleWindowHandle, 0)
        }
    }
}

function Show-Console { 
    # https://stackoverflow.com/questions/3571627/show-hide-the-console-window-of-a-c-sharp-console-application
    if ($host.Name -eq "ConsoleHost") { 
        if ($ConsoleWindowHandle = [Console.Window]::GetConsoleWindow()) { 
            # 5 = SW_SHOW
            [Void][Console.Window]::ShowWindow($ConsoleWindowHandle, 5)
        }
    }
}

function Start-APIserver { 

    if ($Session.APIport -and $Session.Config.APIport -ne $Session.APIport) { 
        # API port has changed; must stop all running miners
        if ($Session.MinersRunning) { 
            Write-Message -Level Info "API port has changed. Stopping all running miners..."
            Stop-CoreCycle
            Start-CoreCycle
        }
        Stop-APIserver
    }

    if (-not $Global:APIrunspace) { 

        $TCPclient = [System.Net.Sockets.TCPClient]::new()
        $AsyncResult = $TCPclient.BeginConnect("127.0.0.1", $Session.Config.APIport, $null, $null)
        if ($AsyncResult.AsyncWaitHandle.WaitOne(100)) { 
            Write-Message -Level Error "Error starting API on TCP port $($Session.Config.APIport). Port is in use."
            $Session.MinerBaseAPIport = 4000
            Write-Message -Level Warn "Using TCP port $(if ($Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count -eq 1) { $Session.MinerBaseAPIport } else { "range $($Session.MinerBaseAPIport) - $($Session.MinerBaseAPIport + $Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count - 1)" }) for miner API communication."
            [Void]$TCPclient.Dispose()

            return
        }
        Remove-Variable AsyncResult, TCPClient

        # Setup runspace to launch the API server in a separate thread
        $Global:APIrunspace = [RunspaceFactory]::CreateRunspace()
        $Global:APIrunspace.ApartmentState = "STA"
        $Global:APIrunspace.Name = "APIServer"
        $Global:APIrunspace.ThreadOptions = "ReuseThread"
        $Global:APIrunspace.Open()

        $Global:APIrunspace.SessionStateProxy.SetVariable("Config", $Config)
        $Global:APIrunspace.SessionStateProxy.SetVariable("Session", $Session)
        $Global:APIrunspace.SessionStateProxy.SetVariable("Stats", $Stats)
        [Void]$Global:APIrunspace.SessionStateProxy.Path.SetLocation($Session.MainPath)

        $PowerShell = [PowerShell]::Create()
        $PowerShell.Runspace = $Global:APIrunspace
        [Void]$Powershell.AddScript("$($Session.MainPath)\Includes\APIserver.ps1")
        $Global:APIrunspace | Add-Member PowerShell $PowerShell

        # Initialize API and web GUI
        Write-Message -Level Verbose "Starting API and web GUI..."
        $Global:APIrunspace | Add-Member Job ($Global:APIrunspace.PowerShell.BeginInvoke())
        $Global:APIrunspace | Add-Member StartTime ([DateTime]::Now.ToUniversalTime())

        # Wait for API to get ready
        $RetryCount = 3
        while (-not ($Session.APIversion) -and $RetryCount -gt 0) { 
            Start-Sleep -Seconds 1
            try { 
                if ($Session.APIversion = [Version](Invoke-RestMethod "http://localhost:$($Session.Config.APIport)/apiversion" -TimeoutSec 1 -ErrorAction Stop 2>$null 3>$null 4>$null 5>$null 6>$null)) { 
                    $Session.APIport = $Session.Config.APIport
                    if ($Session.Config.APIlogfile) { "$(Get-Date -Format "yyyy-MM-dd HH:mm:ss"): API (version $($Session.APIversion)) started." | Out-File $Session.Config.APIlogfile -Force -ErrorAction Ignore }
                    $Session.MinerBaseAPIport = $Session.APIport + 1
                    Write-Message -Level Info "API and web GUI is running on http://localhost:$($Session.APIport). Using TCP port $(if ($Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count -eq 1) { $Session.MinerBaseAPIport } else { "range $($Session.MinerBaseAPIport) - $($Session.MinerBaseAPIport + $Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count - 1)" }) for miner API communication."
                    # Start Web GUI (show configuration edit if no existing config)
                    if ($Session.Config.WebGUI) { Start-Process "http://localhost:$($Session.APIport)$(if ($Session.FreshConfig -or $Session.ConfigurationHasChangedDuringUpdate) { "/configedit.html" })" }
                    break
                }
            }
            catch { if ($Error) { $Error.Remove($Error[0]) } }
            $RetryCount--
        }

        if ($Session.APIversion) { 
            $Session.MinerBaseAPIport = $Session.Config.MinerBaseAPIport
        }
        else { 
            Write-Message -Level Error "Error starting API on TCP port $($Session.Config.APIport)."
            $Session.MinerBaseAPIport = 4000
            Write-Message -Level Warn "Using TCP port $(if ($Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count -eq 1) { $Session.MinerBaseAPIport } else { "range $($Session.MinerBaseAPIport) - $($Session.MinerBaseAPIport + $Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count)" }) for miner API communication."
        }
    }
}

function Stop-APIserver { 

    if ($Global:APIrunspace.Job.IsCompleted -eq $false) { 

        if ($Session.APIserver.IsListening) { 
            $Session.APIserver.Stop()
            if (-not $Session.MinerBaseAPIport) { $Session.MinerBaseAPIport = 4000 }
            Write-Message -Level Verbose "Stopped API and web GUI on TCP port $($Session.APIport). Using TCP port $(if ($Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count -eq 1) { $Session.MinerBaseAPIport } else { "range $($Session.MinerBaseAPIport) - $($Session.MinerBaseAPIport + $Session.Devices.Where{ $_.State -ne [DeviceState]::Unsupported }.Count - 1)" }) for miner API communication."
        }

        $Session.APIserver.Close()
        $Session.APIserver.Dispose()

        $Global:APIrunspace.PowerShell.Stop()
        $Global:APIrunspace.PSObject.Properties.Remove("StartTime")

        $Session.Remove("APIport")
        $Session.Remove("APIversion")
    }

    $Session.MinerBaseAPIport = $Session.Config.MinerBaseAPIport

    if ($Global:APIrunspace) { 

        $Global:APIrunspace.PSObject.Properties.Remove("Job")

        $Global:APIrunspace.PowerShell.Dispose()
        $Global:APIrunspace.PowerShell = $null
        $Global:APIrunspace.Close()
        $Global:APIrunspace.Dispose()

        Remove-Variable APIrunspace -Scope Global
    }
}

function Set-MinerEnabled { 

    param (
        [Parameter (Mandatory = $true)]
        [Miner]$Miner
    )

    foreach ($Worker in $Miner.Workers) { 
        Enable-Stat -Name "$($Miner.Name)_$($Worker.Pool.Algorithm)_Hashrate"
    }

    $Miner.Disabled = $false
    $Miner.Reasons.Where{ $_ -notlike "Unrealistic *" }.ForEach{ [Void]$Miner.Reasons.Remove({ $_ }) }
    if (-not $Miner.Reasons.Count) { $Miner.Available = $true }
}

function Set-MinerDisabled { 

    param (
        [Parameter (Mandatory = $true)]
        [Miner]$Miner
    )

    foreach ($Worker in $Miner.Workers) { 
        Disable-Stat -Name "$($Miner.Name)_$($Worker.Pool.Algorithm)_Hashrate"
        $Worker.Disabled = $false
    }

    $Miner.Available = $false
    $Miner.Disabled = $true
    if (-not $Miner.Reasons.Contains("Disabled by user")) { [Void]$Miner.Reasons.Add("Disabled by user") }
}

function Set-MinerFailed { 

    param (
        [Parameter (Mandatory = $true)]
        [Miner]$Miner
    )

    foreach ($Worker in $Miner.Workers) { 
        Set-Stat -Name "$($Miner.Name)_$($Worker.Pool.Algorithm)_Hashrate" -Value 0 -FaultDetection $false
        $Worker.Hashrate            = [Double]::NaN
        $Worker.Disabled            = $false
        $Worker.Earnings            = [Double]::NaN
        $Worker.Earnings_Accuracy   = [Double]::NaN
        $Worker.Earnings_Bias       = [Double]::NaN
        $Worker.Fee                 = 0
        $Worker.Hashrate            = [Double]::NaN
        $Worker.TotalMiningDuration = [TimeSpan]0
    }
    Remove-Variable Worker

    # Clear power consumption
    Remove-Stat -Name "$($Miner.Name)_PowerConsumption"
    $Miner.PowerConsumption = $Miner.PowerCost = $Miner.Profit = $Miner.Profit_Bias = $Miner.Earnings = $Miner.Earnings_Bias = [Double]::NaN

    if (-not $Miner.Reasons.Contains("0 h/s stat file")) { [Void]$Miner.Reasons.Add("0 h/s stat file") }
    $Miner.Available = $false
}

function Set-MinerReBenchmark { 

    param (
        [Parameter (Mandatory = $true)]
        [Miner]$Miner
    )

    if ($Miner.IsBenchmarkingOrMeasuring) { Return }

    $Miner.Data = [System.Collections.Generic.HashSet[PSCustomObject]]::new()

    foreach ($Worker in $Miner.Workers) { 
        Remove-Stat -Name "$($Miner.Name)_$($Worker.Pool.Algorithm)_Hashrate"
        $Worker.Disabled            = $false
        $Worker.Earnings            = [Double]::NaN
        $Worker.Earnings_Accuracy   = [Double]::NaN
        $Worker.Earnings_Bias       = [Double]::NaN
        $Worker.Fee                 = 0
        $Worker.Hashrate            = [Double]::NaN
        $Worker.TotalMiningDuration = [TimeSpan]0
    }
    Remove-Variable Worker

    Remove-Stat -Name "$($Miner.Name)_PowerConsumption"
    $Miner.Activated               = 0 # To allow $Session.WatchdogCount + 1 attempts
    $Miner.Available               = $true
    $Miner.Benchmark               = $true
    $Miner.Earnings                = [Double]::NaN
    $Miner.Earnings_Accuracy       = [Double]::NaN
    $Miner.Earnings_Bias           = [Double]::NaN
    $Miner.PowerCost               = [Double]::NaN
    $Miner.PowerConsumption        = [Double]::NaN
    $Miner.PowerConsumption_Live   = [Double]::NaN
    $Miner.Profit                  = [Double]::NaN
    $Miner.Profit_Bias             = [Double]::NaN
    $Miner.Hashrates_Live          = @($this.Workers.ForEach{ [Double]::NaN })
    $Miner.MeasurePowerConsumption = $true
    $Miner.Reasons                 = [System.Collections.Generic.SortedSet[String]]::new()

    # Remove watchdog
    $Session.WatchdogTimers = $Session.WatchdogTimers.Where{ $_.MinerName -ne $Miner.Name }
}

function Set-MinerMeasurePowerConsumption { 

    param (
        [Parameter (Mandatory = $true)]
        [Miner]$Miner
    )

    if ($Miner.IsBenchmarkingOrMeasuring) { Return }

    $Miner.Data = [System.Collections.Generic.HashSet[PSCustomObject]]::new()

    # Clear power consumption
    Remove-Stat -Name "$($Miner.Name)_PowerConsumption"
    $Miner.PowerConsumption = $Miner.PowerCost = $Miner.Profit = $Miner.Profit_Bias = [Double]::NaN

    $Miner.Available               = $true
    $Miner.Activated               = 0 # To allow $Session.WatchdogCount + 1 attempts
    $Miner.MeasurePowerConsumption = $true
    $Miner.Reasons                 = [System.Collections.Generic.SortedSet[String]]::new()

    # Remove watchdog
    $Session.WatchdogTimers = $Session.WatchdogTimers.Where{ $_.MinerName -ne $Miner.Name }
}

function Exit-UGminer { 

if ($LegacyGUIelements.TabControl) { $LegacyGUIelements.TabControl.SelectTab(0) }

    Write-Message -Level Info "Shutting down $($Session.Branding.ProductLabel)..."
    $Session.NewMiningStatus = "Idle"

    Stop-CoreCycle
    Stop-Brain
    Stop-BalancesTracker

    Write-Message -Level Info "$($Session.Branding.ProductLabel) has shut down."
    Start-Sleep -Seconds 2
    Stop-LogReader
    Stop-Process $PID -Force
}

function Read-Config { 

    param (
        [Parameter (Mandatory = $true)]
        [String]$ConfigFile,
        [Parameter (Mandatory = $true)]
        [String]$PoolsConfigFile
    )

    function Read-ConfigFiles { 

        param (
            [Parameter (Mandatory = $true)]
            [String]$ConfigFile,
            [Parameter (Mandatory = $true)]
            [String]$PoolsConfigFile
        )

        function Get-DefaultConfig { 

            $DefaultConfig = @{ }
            $DefaultConfig.ConfigFileVersion = $Session.Branding.Version.ToString()

            # Add default config items
            $Session.AllCommandLineParameters.psBase.Keys.Where{ $_ -notin $DefaultConfig.psBase.Keys }.ForEach{ 
                $Value = $Session.AllCommandLineParameters.$_
                if ($Value -is [Switch]) { $Value = [Boolean]$Value }
                $DefaultConfig.$_ = $Value
            }

            return $DefaultConfig
        }

        function Get-PoolsConfig { 

            # # Load default pool data
            $Session.PoolData = [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase)
            # (Get-ChildItem -Path ".\Data\PoolData_*.json" | Sort-Object -Property BaseName).Where{ ($_.BaseName -replace "PoolData_") -in (Get-PoolBaseName $Config.PoolName) }.ForEach{ 
            (Get-ChildItem -Path ".\Data\PoolData_*.json" | Sort-Object -Property BaseName).ForEach{ 
                $Session.PoolData.$($_.BaseName -replace "PoolData_") = [System.Collections.SortedList]::New(([System.IO.File]::ReadAllLines($_.ResolvedTarget) | ConvertFrom-Json -AsHashtable | Select-Object), [StringComparer]::OrdinalIgnoreCase)
            }
            $Session.PoolBaseNames = @($Session.PoolData.Keys)
            $Session.PoolVariants = @(($Session.PoolBaseNames.ForEach{ $Session.PoolData.$_.Variant.Keys }.Where{ [System.IO.File]::Exists("$PWD\Pools\$(Get-PoolBaseName $_).ps1") }) | Sort-Object -Unique)
            if (-not $Session.PoolVariants) { 
                Write-Message -Level Error "Terminating error - cannot continue! File '.\Data\PoolData.json' is not a valid $($Session.Branding.ProductLabel) JSON data file. Please restore it from your original download."
                [Void](New-Object -ComObject Wscript.Shell).Popup("File '.\Data\PoolData.json' is not a valid $($Session.Branding.ProductLabel) JSON data file.`nPlease restore it from your original download.`n`n$($Session.Branding.ProductLabel) will shut down.", 0, "Terminating error - cannot continue!", 4112)
                exit
            }

            # Build in memory pool config
            $PoolsConfig = [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase)
            ((Get-ChildItem .\Pools\*.ps1 -File).BaseName | Sort-Object -Unique).ForEach{ 
                $PoolName = $_
                $PoolConfig = [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase)
                if ($PoolConfig = $Session.PoolData.$PoolName.Clone()) { 

                    # Merge default config data with custom pool config
                    if ($Config.PoolsConfig.$PoolName) { $PoolConfig = Merge-Hashtable -HT1 $PoolConfig -HT2 $Config.PoolsConfig.$PoolName -Unique $true }

                    if (-not $PoolConfig.EarningsAdjustmentFactor) { $PoolConfig.EarningsAdjustmentFactor = $ConfigFromFile.EarningsAdjustmentFactor }
                    if ($PoolConfig.EarningsAdjustmentFactor -le 0 -or $PoolConfig.EarningsAdjustmentFactor -gt 10) { 
                        $PoolConfig.EarningsAdjustmentFactor = $ConfigFromFile.EarningsAdjustmentFactor
                        Write-Message -Level Warn "Earnings adjustment factor (value: $($PoolConfig.EarningsAdjustmentFactor)) for pool '$PoolName' is not within supported range (0 - 10); using default value $($PoolConfig.EarningsAdjustmentFactor)."
                    }

                    if (-not $PoolConfig.WorkerName) { $PoolConfig.WorkerName = $ConfigFromFile.WorkerName.Replace(".","") }
                    if (-not $PoolConfig.WorkerName) { $PoolConfig.WorkerName = ([System.Net.Dns]::GetHostName()).Replace(".","") }
                    if (-not $PoolConfig.BalancesKeepAlive) { $PoolConfig.BalancesKeepAlive = $PoolData.$PoolName.BalancesKeepAlive }

                    $PoolConfig.Region = $PoolConfig.Region.Where{ (Get-Region $_) -notin @($PoolConfig.ExcludeRegion) }

                    switch ($PoolName) { 
                        "Kryptex" { 
                            if (-not $PoolConfig.UserName -and $ConfigFromFile.KryptexUserName) { $PoolConfig.UserName = $ConfigFromFile.KryptexUserName }
                            elseif (-not $PoolConfig.Wallets) { $PoolConfig.Wallets = $ConfigFromFile.Wallets }
                            break
                        }
                        "MiningDutch" { 
                            if ((-not $PoolConfig.PayoutCurrency) -or $PoolConfig.PayoutCurrency -eq "[Default]") { $PoolConfig.PayoutCurrency = $ConfigFromFile.PayoutCurrency }
                            if (-not $PoolConfig.UserName) { $PoolConfig.UserName = $ConfigFromFile.MiningDutchUserName }
                            break
                        }
                        "MiningPoolHub" { 
                            if (-not $PoolConfig.UserName) { $PoolConfig.UserName = $ConfigFromFile.MiningPoolHubUserName }
                            break
                        }
                        "NiceHash" { 
                            if ($ConfigFromFile.NiceHashWallet) { $PoolConfig.Wallets = @{ "BTC" = $ConfigFromFile.NiceHashWallet } }
                            break
                        }
                        default { 
                            if ((-not $PoolConfig.PayoutCurrency) -or $PoolConfig.PayoutCurrency -eq "[Default]") { $PoolConfig.PayoutCurrency = $ConfigFromFile.PayoutCurrency }
                            if (-not $PoolConfig.Wallets) { $PoolConfig.Wallets = $ConfigFromFile.Wallets }
                        }
                    }
                    $PoolsConfig.$PoolName = $PoolConfig
                }
            }
            Remove-Variable PoolConfig, PoolName -ErrorAction Ignore

            return $PoolsConfig
        }

        # Load the configuration
        $ConfigFromFile = [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase)
        if ([System.IO.File]::Exists($ConfigFile)) { 
            try { 
                $ConfigFromFile = [System.Collections.SortedList]::New(([System.IO.File]::ReadAllLines($ConfigFile) | ConvertFrom-Json -AsHashtable | Select-Object), [StringComparer]::OrdinalIgnoreCase)
            }
            catch { if ($Error) { $Error.Remove($Error[0]) } }

            if ($ConfigFromFile.Keys.Count -eq 0) { 
                $CorruptConfigFile = "$($ConfigFile)_$(Get-Date -Format "yyyy-MM-dd_HH-mm-ss").corrupt"
                Move-Item -Path $ConfigFile $CorruptConfigFile -Force
                if ($Config.psBase.Keys.Count -gt 0) { 
                    Write-Message -Level Error "Configuration file '$($ConfigFile.Replace($PWD, "."))' is corrupt and was renamed to '$($CorruptConfigFile.Replace($PWD, "."))'. Using previous configuration values."
                    Write-Configuration -Config $Config
                    $Session.ConfigTimestamp = (Get-Item -Path $Session.ConfigFile).LastWriteTime
                    continue
                }
                else { 
                    Write-Host "Configuration file '$($ConfigFile.Replace($PWD, "."))' is corrupt and was renamed to '$($CorruptConfigFile.Replace($PWD, "."))'. Creating a new configuration using default values." -ForegroundColor "Red"
                    Write-Host
                    $ConfigFromFile = Get-DefaultConfig
                }
            }
            else { 
                $Session.ConfigTimestamp = (Get-Item -Path $Session.ConfigFile).LastWriteTime
                ($Session.AllCommandLineParameters.Keys | Sort-Object).ForEach{ 
                    if ($ConfigFromFile.Keys -contains $_) { 
                        # Upper / lower case conversion of variable keys (Only visually important, config item names are actually not case sensitive)
                        $Value = $ConfigFromFile.$_
                        $ConfigFromFile.Remove($_)
                        if ($Session.AllCommandLineParameters.$_ -is [Switch]) { 
                            $ConfigFromFile.$_ = [Boolean]$Value
                        }
                        elseif ($Session.AllCommandLineParameters.$_ -is [Array]) { 
                            $ConfigFromFile.$_ = [System.Collections.Generic.SortedSet[Object]]($Value)
                        }
                        elseif ($Session.AllCommandLineParameters.$_ -is [Hashtable]) { 
                            $ConfigFromFile.$_ = [System.Collections.SortedList]::New($Value, [StringComparer]::OrdinalIgnoreCase)
                        }
                        else { 
                            $ConfigFromFile.$_ = $Value -as $Session.AllCommandLineParameters.$_.GetType().Name
                        }
                    }
                    else { 
                        # Config parameter not in config file - use hardcoded value
                        $Value = $Session.AllCommandLineParameters.$_
                        if ($Value -is [Switch]) { $Value = [Boolean]$Value }
                        $ConfigFromFile.$_ = $Value
                    }
                }

                if ($ConfigFromFile.EarningsAdjustmentFactor -le 0 -or $ConfigFromFile.EarningsAdjustmentFactor -gt 10) { 
                    $ConfigFromFile.EarningsAdjustmentFactor = $Session.AllCommandLineParameters.EarningsAdjustmentFactor
                    Write-Message -Level Warn "Configured EarningsAdjustmentFactor value $($ConfigFromFile.EarningsAdjustmentFactor) is not within supported range (0 - 10). Using default value $($Session.AllCommandLineParameters.EarningsAdjustmentFactor)."
                }
                if ($ConfigFromFile.PoolAllowedPriceChangeFactor -le 2 -or $ConfigFromFile.EarningsAdjustmentFactor -gt 99) { 
                    $ConfigFromFile.PoolAllowedPriceChangeFactor = $Session.AllCommandLineParameters.PoolAllowedPriceChangeFactor
                    Write-Message -Level Warn "Configured PoolAllowedPriceChangeFactor value $($ConfigFromFile.PoolAllowedPriceChangeFactor) is not within supported range (1 - 99). Using default value $($Session.AllCommandLineParameters.PoolAllowedPriceChangeFactor)."
                }
                if ($ConfigFromFile.CPUMiningReserveCPUcore -lt 0 -or $ConfigFromFile.CPUMiningReserveCPUcore -gt [Environment]::ProcessorCount) { 
                    $ConfigFromFile.CPUMiningReserveCPUcore = $Session.AllCommandLineParameters.CPUMiningReserveCPUcore
                    Write-Message -Level Warn "Configured CPUMiningReserveCPUcore value $($ConfigFromFile.CPUMiningReserveCPUcore) is not within supported range (0 - $([Environment]::ProcessorCount)). Using default value $($Session.AllCommandLineParameters.CPUMiningReserveCPUcore)."
                }

            }
        }
        else { 
            $ConfigFromFile = Get-DefaultConfig
        }

        # Must update existing thread safe variable. Recreation breaks updates to instances in other threads
        $ConfigFromFile.Keys.ForEach{ $Global:Config.$_ = $ConfigFromFile.$_ }

        # Build custom pools configuration, create case insensitive hashtable (https://stackoverflow.com/questions/24054147/powershell-hash-tables-double-key-error-a-and-a)
        if ($PoolsConfigFile -and [System.IO.File]::Exists($PoolsConfigFile)) { 
            try { 
                [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase) # as case insensitve sorted hashtable
                $Config.PoolsConfig = [System.Collections.SortedList]::New(([System.IO.File]::ReadAllLines($PoolsConfigFile) | ConvertFrom-Json -AsHashtable | Select-Object), [StringComparer]::OrdinalIgnoreCase)
            }
            catch { 
                $Config.PoolsConfig = [System.Collections.SortedList]::New([StringComparer]::OrdinalIgnoreCase) # as case insensitive sorted hashtable
                Write-Message -Level Warn "Pools configuration file '$($PoolsConfigFile.Replace("$(Convert-Path ".\")\", ".\"))' is corrupt. Will use default values."
            }
        }

        $Global:Config.PoolsConfig = Get-PoolsConfig

        $Session.ConfigTimestamp = [DateTime]::Now.ToUniversalTime()

        # Write config file in case they do not exist already
        if (-not $Session.FreshConfig) { 
            if (-not [System.IO.File]::Exists($Session.ConfigFile)) { 
                $Session.ConfigTimestamp = (Get-Item -Path $Session.ConfigFile).LastWriteTime.ToUniversalTime()
            }
        }
    }

    # Read-Config will read and apply configuration if configuration files have changed
    if ((Get-Item -Path $ConfigFile -ErrorAction Ignore).LastWriteTime.ToUniversalTime() -gt $Session.ConfigTimestamp -or ([System.IO.File]::Exists($PoolsConfigFile) -and (Get-Item -Path $PoolsConfigFile -ErrorAction Ignore).LastWriteTime.ToUniversalTime() -gt $Session.ConfigTimestamp)) { 

        if ($Session.Config) { Write-Message -Level Verbose "Activating changed configuration..." }

        Read-ConfigFiles -ConfigFile $ConfigFile -PoolsConfigFile $PoolsConfigFile

        if ($Config.APIport -lt 1024) { 
            $Config.APIPort = 3990
            Write-Message -Level Warn "API port in stored configuration is invalid. Will use default TCP port $($Config.APIPort)."
        }

        if ($Config.IdleDetection -ne $Session.Config.IdleDetection) { 
            if ($Config.IdleDetection) { 
                Write-Message -Level Verbose "Idle detection is enabled. Mining will get suspended on any keyboard or mouse activity."
            }
            elseif ($Session.MiningStatus) { 
                Write-Message -Level Verbose "Idle detection is disabled."
            }
        }

        $Session.Config = $Config.Clone()
        $Session.Config.MinerBaseAPIport = $Session.Config.APIport + 1

        if ($Session.APIport -and $Session.Config.APIport -ne $Session.APIport) { $Session.RefreshNeeded = $true }
    }
}

function Get-ObsoleteMinerStats { 
    $StatFiles = @(Get-ChildItem ".\Stats\*" -Include "*_Hashrate.txt", "*_PowerConsumption.txt").BaseName
    $MinerNames = @(Get-ChildItem ".\Miners\*.ps1").BaseName

    return @($StatFiles.Where{ (($_ -split "-")[0, 1] -join "-") -notin $MinerNames })
}

function Start-LogReader { 
    # Start log reader (SnakeTail) [https://github.com/snakefoot/snaketail-net]
    if ($Session.Config.LogViewerExe -and $Session.Config.LogViewerConfig) { 

        $Session.Config.LogViewerConfig = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Session.Config.LogViewerConfig)
        $Session.Config.LogViewerExe = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Session.Config.LogViewerExe)

        if (-not (Get-CimInstance Win32_Process).Where{ $_.CommandLine -eq """$($Session.Config.LogViewerExe)"" $($Session.Config.LogViewerConfig)" }) { & $($Session.Config.LogViewerExe) $($Session.Config.LogViewerConfig) }
    }
}

function Stop-LogReader { 
    if ($Session.Config.LogViewerExe -and $Session.Config.LogViewerConfig -and (Get-CimInstance Win32_Process).Where{ $_.CommandLine -eq """$($Session.Config.LogViewerExe)"" $($Session.Config.LogViewerConfig)" }) { 
        try { 
            (Get-CimInstance Win32_Process).Where{ $_.CommandLine -eq """$($Session.Config.LogViewerExe)"" $($Session.Config.LogViewerConfig)" }.ProcessId | ForEach-Object { Stop-Process -Id $_ }
        } catch { if ($Error) { $Error.Remove($Error[0]) } }
    }
}