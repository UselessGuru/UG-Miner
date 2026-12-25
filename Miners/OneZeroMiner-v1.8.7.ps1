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
Version:        6.9.15
Version date:   2026/12/25
#>

# Efficiency improvement for 30xx, 40xx, and 50xx series
# Performance improvement for 20xx and CMP 40/50hx ( lock the memory clock to 810/405 )
# Performance improvement for cmp100-210
# Added support for Zstd compression of proofs (saves bandwidth and helps with latency on the pools that support it)

# Added a new feature --power-save (eg: --power-save 1 or --power-save *,1,2)

# It takes a level between 1 and 3 and works on top of your OC settings and might save some watts on all algos.  Works better with a locked core clock.
# power-save is highly recommended to be tried on 5070 ti, 5080, 5090, 20xx series and CMP cards(non hbm) . Lower end 50xx series cards seems to be only working with driver version 610.43.03 (other drivers might just crash) and it doesn't help them much.
# Higher levels are not always better. for 30xx and 40xx series, the effect is more subtle and level 1 might be better than level 2 (These cards only have two levels)
# It can potentially lead to crashes and stability issues like other overclock settings.

# Added --vcore-offset(e.g. -12.5)  and --vcore-target( e.g. 768.75)

# These are another way of adjusting the V/F curve. You typically can get the same result with just locking core clock and adding a core offset.

# Efficiency improvement for 20xx, 30xx, 40xx, and 50xx cards
# Added support for non-tensor-core Turing and Pascal GPUs (1660 Ti, 1080 Ti, etc. lock memory to 810/405)
# Added api control commands pause/resume/exit for controlling the miner and switching to other tasks. 
# A new option --api-control has been added that must be set to enable the command endpoints.
# example: curl -X POST http://127.0.0.1:3001/pause
# Added poolside hashrate visible on the API. 
# This is a different method of calculating hashrate based on the accepted shares and their difficulty
# sample command to see it: curl -s http://127.0.0.1:3001/ | jq '.algos[].pool_hashrate' (change 3001 to the api port. The hiveos custom package uses port 63002)
# Fixed power-save issue on drivers 620+
# Improved power save for low end 50xx series cards (5070 and lower)
# Minor bug fixes

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.Type -eq "AMD" -or ($_.Type -eq "NVIDIA" -and $_.OpenCL.ComputeCapability -ge "6.0" -and $_.OpenCL.DriverVersion -ge [System.Version]"528.33.00") })) { return }

$URL = "https://github.com/OneZeroMiner/onezerominer/releases/download/v1.8.7/onezerominer-win64-1.8.7.zip"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\onezerominer.exe"
$DeviceEnumerator = "Bus_Type_Index"

$Algorithms = @( 
    @{ Algorithms = @("CrypticHashV2", "");    Type = "AMD"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo cryptix_ox8") }
    @{ Algorithms = @("DynexSolve", "");       Type = "AMD"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 120); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo dynex") }
    @{ Algorithms = @("Parano1d", "");         Type = "AMD"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 15);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo noid") }
#   @{ Algorithms = @("Poseidon2", "");        Type = "AMD"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo quantus") } # AMD not supported (yet?) / [quantus] Failed to initialize workers: Unsupported vendor
    @{ Algorithms = @("QHash", "");            Type = "AMD"; Fee = @(0.03); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo qhash") }
    @{ Algorithms = @("Qhash", "XelisHashV3"); Type = "AMD"; Fee = @(0.03); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo qhash", " --a2 xelishashv3") }
    @{ Algorithms = @("XelisHashV3", "");      Type = "AMD"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @()); Arguments = @(" --algo xelishashv3") }

    @{ Algorithms = @("CrypticHashV2", "");    Type = "NVIDIA"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo cryptix_ox8") }
    @{ Algorithms = @("DynexSolve", "");       Type = "NVIDIA"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 120); ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo dynex") }
    @{ Algorithms = @("Parano1d", "");         Type = "NVIDIA"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 15);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo noid") }
    @{ Algorithms = @("PearlHash", "");        Type = "NVIDIA"; Fee = @(0.03); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = "^Pascal$|^Turing$"; ExcludePools = @(@(), @()); Arguments = @(" --algo pearlhash") }
    @{ Algorithms = @("Poseidon2", "");        Type = "NVIDIA"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo quantus") }
    @{ Algorithms = @("QHash", "");            Type = "NVIDIA"; Fee = @(0.03); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo qhash") }
    @{ Algorithms = @("Qhash", "XelisHashV3"); Type = "NVIDIA"; Fee = @(0.03); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo qhash", " --a2 xelishashv3") }
    @{ Algorithms = @("XelisHashV3", "");      Type = "NVIDIA"; Fee = @(0.02); MinMemGiBfree = 2; WarmupTimes = @(180, 10);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @()); Arguments = @(" --algo xelishashv3") }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithms[0]] }
$Algorithms = $Algorithms.Where{ -not $_.Algorithms[1] -or $MinerPools[1][$_.Algorithms[1]] }

if ($Algorithms) { 

    ($Devices | Group-Object -Property Type, Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model
        $Type = $MinerDevices[0].Type

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.Where{ $_.Type -eq $Type }.ForEach{ 
            $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                $ExcludePools = $_.ExcludePools
                foreach ($Pool0 in $MinerPools[0][$_.Algorithms[0]].Where{ $ExcludePools[0] -notcontains $_.Name }) { 
                    foreach ($Pool1 in $MinerPools[1][$_.Algorithms[1]].Where{ $ExcludePools[1] -notcontains $_.Name }) { 

                        $MinMemGiBfree = $_.MinMemGiBfree
                        if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                            $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool0.AlgorithmVariant)$(if ($Pool1) { "&$($Pool1.AlgorithmVariant)" })"

                            $Arguments = "$($_.Arguments[0]) --pool stratum$(if ($Pool0.PoolPorts[1]) { "+ssl://$($Pool0.Host):$($Pool0.PoolPorts[1])" } else { "://$($Pool0.Host):$($Pool0.PoolPorts[0])" }) --wallet $($Pool0.User) --pass $($Pool0.Pass)"

                            if (($_.Algorithms[1])) { $Arguments = "$Arguments$($_.Arguments[1]) --o2 stratum$(if ($Pool1.PoolPorts[1]) { "+ssl://$($Pool1.Host):$($Pool1.PoolPorts[1])" } else { "://$($Pool1.Host):$($Pool1.PoolPorts[0])" }) --w2 $($Pool1.User) --p2 $($Pool1.Pass)" }

                            @{ 
                                API         = "OneZero"
                                Arguments   = "$Arguments$(if (($Pool0.PoolPorts[1] -or $Pool1.PoolPorts[1]) -and $Session.Config.SSLallowSelfSignedCertificate) { " --no-cert-validation" }) --api-port $MinerAPIPort --hashrate-avg 5 --disable-telemetry --devices $(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ } -join ',')"
                                DeviceNames = $AvailableMinerDevices.Name
                                DownloadURL = $URL
                                Fee         = $_.Fee # Dev fee
                                Name        = $MinerName
                                Path        = $Path
                                Port        = $MinerAPIPort
                                Type        = $Type
                                WarmupTimes = $_.WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                                Workers     = @(($Pool0, $Pool1).ForEach{ if ($_) { @{ Pool = $_ } } })
                            }
                        }
                    }
                }
            }
        }
    }
}