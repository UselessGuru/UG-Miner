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
Version:        6.9.11
Version date:   2026/12/10
#>

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.OpenCL.ComputeCapability -ge "5.0" -and $_.Architecture -ne "Other" })) { return }

$URL = switch ($Session.DriverVersion.CUDA) { 
    { $_ -ge [System.Version]"11.4" } { "https://github.com/UselessGuru/UG-Miner-Binaries/releases/download/CryptoDredge/CryptoDredge_0.27.0_cuda_11.4_windows.zip"; break }
    default { return }
}
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\CryptoDredge.exe"
$DeviceEnumerator = "Type_Vendor_Index"

$Algorithms = @(
    @{ Algorithm = "Argon2d4096";       Fee = @(0.01); MinMemGiBfree = 2;    WarmupTimes = @(60, 0);  ExcludePools = @();                            Arguments = " --algo argon2d4096 --intensity 8" }
    @{ Algorithm = "Argon2d500";        Fee = @(0.01); MinMemGiBfree = 2;    WarmupTimes = @(60, 0);  ExcludePools = @();                            Arguments = " --algo argon2d-dyn --intensity 6" }
    @{ Algorithm = "Argon2dNim";        Fee = @(0.01); MinMemGiBfree = 2;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo argon2d-nim --intensity 6" }
    @{ Algorithm = "Argon2Chukwa";      Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo chukwa --intensity 8" }
    @{ Algorithm = "Argon2ChukwaV2";    Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo chukwa2 --intensity 8" }
    @{ Algorithm = "CryptonightCcx";    Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo cnconceal --intensity 8" }
    @{ Algorithm = "CryptonightGpu";    Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo cngpu --intensity 8" }
    @{ Algorithm = "CryptonightHeavy";  Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo cnheavy --intensity 8" }
    @{ Algorithm = "CryptonightTurtle"; Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo cnturtle --intensity 8" }
    @{ Algorithm = "CryptonightUpx";    Fee = @(0.01); MinMemGiBfree = 2;    WarmupTimes = @(30, 0);  ExcludePools = @();                            Arguments = " --algo cnupx2 --intensity 8" }
    @{ Algorithm = "CryptonightXhv";    Fee = @(0.01); MinMemGiBfree = 1;    WarmupTimes = @(75, 15); ExcludePools = @();                            Arguments = " --algo cnhaven --intensity 8" }
    @{ Algorithm = "Ethash";            Fee = @(0.01); MinMemGiBfree = 1.25; WarmupTimes = @(45, 0);  ExcludePools = @("MiningPoolHub", "NiceHash"); Arguments = " --algo ethash" }
    @{ Algorithm = "FiroPow";           Fee = @(0.01); MinMemGiBfree = 1.25; WarmupTimes = @(45, 0);  ExcludePools = @();                            Arguments = " --algo firopow" }
    @{ Algorithm = "KawPow";            Fee = @(0.01); MinMemGiBfree = 1.25; WarmupTimes = @(45, 0);  ExcludePools = @();                            Arguments = " --algo kawpow --intensity 8" } # TTMiner-v5.0.3 is fastest
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm] }
$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm].PoolPorts[0] }

if ($Algorithms) { 

    ($Devices | Group-Object -Property Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.ForEach{ 
            $MinComputeCapability = $_.MinComputeCapability
            if ($SupportedMinerDevices = $MinerDevices.Where{ [Double]$_.OpenCL.ComputeCapability -ge $MinComputeCapability }) { 

                $ExcludePools = $_.ExcludePools
                foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $_.PoolPorts[0] -and $ExcludePools -notcontains $_.Name }) { 

                    $MinMemGiBfree = $_.MinMemGiBfree + $Pool.DAGsizeGiB
                    if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                        $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($_.Algorithm)"

                        # Allow more time to build larger DAGs, must use type cast to keep values in $_
                        $WarmupTimes = [UInt16[]]$_.WarmupTimes
                        $WarmupTimes[0] += [UInt16]($Pool.DAGsizeGiB * 2)
                        
                        $Arguments = "$($_.Arguments) --url stratum+tcp://$($Pool.Host):$($Pool.PoolPorts[0]) --user $($Pool.User) --pass $($Pool.Pass)"
                        @{ 
                            API         = "CcMiner"
                            Arguments   = "$Arguments --cpu-priority $($Session.Config.GPUMinerProcessPriority + 2) --no-watchdog --no-crashreport --retries 1 --retry-pause 1 --api-type ccminer-tcp --api-bind 127.0.0.1:$($MinerAPIPort) --device $(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ } -join ',')"
                            DeviceNames = $AvailableMinerDevices.Name
                            DownloadURL = $URL
                            Fee         = $_.Fee # Dev fee
                            Name        = $MinerName
                            Path        = $Path
                            Port        = $MinerAPIPort
                            Type        = "NVIDIA"
                            WarmupTimes = $WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                            Workers     = @(@{ Pool = $Pool })
                        }
                    }
                }
            }
        }
    }
}