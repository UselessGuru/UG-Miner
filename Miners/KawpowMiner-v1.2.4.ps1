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
Version:        6.9.10
Version date:   2026/12/05
#>

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.Type -eq "AMD" -or $_.OpenCL.ComputeCapability -ge "5.0" })) { return }

$URL = "https://github.com/UselessGuru/UG-Miner-Binaries/releases/download/KawpowMiner/KawpowMiner_v1.2.4.zip"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\kawpowminer.exe"
$DeviceEnumerator = "Type_Vendor_Slot"

$Algorithms = @(
    @{ Algorithm = "KawPow"; Type = "AMD"; MinMemGiBfree = 0.93; WarmupTimes = @(60, 10); ExcludeGPUarchitectures = " "; ExcludePools = @(); Arguments = " --opencl --opencl-devices" }

    @{ Algorithm = "KawPow"; Type = "NVIDIA"; MinMemGiBfree = 0.93; WarmupTimes = @(60, 10); ExcludeGPUarchitectures = " "; ExcludePools = @(); Arguments = " --cuda --cuda-devices" }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithm] }

if ($Algorithms) { 

    ($Devices | Group-Object -Property Type, Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model
        $Type = $MinerDevices[0].Type

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.Where{ $_.Type -eq $Type }.ForEach{ 
            # $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            # if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 
            if ($SupportedMinerDevices = $MinerDevices) { 

                # $ExcludePools = $_.ExcludePools
                # foreach ($Pool in $MinerPools[0][$_.Algorithm].Where{ $ExcludePools -notcontains $_.Name }) { 
                foreach ($Pool in $MinerPools[0][$_.Algorithm]) { 
                    $MinMemGiBfree = $_.MinMemGiBfree + $Pool.DAGsizeGiB
                    if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                        $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool.AlgorithmVariant)"

                        $Protocol = switch ($Pool.Protocol) { 
                            "ethproxy"    { "stratum1"; break }
                            "ethstratum1" { "stratum2"; break }
                            "ethstratum2" { "stratum2"; break }
                            default       { "stratum" }
                        }
                        $Protocol = if ($Pool.PoolPorts[1]) { "$Protocol+ssl" } else { "$Protocol+tcp" }

                        # Allow more time to build larger DAGs, must use type cast to keep values in $_
                        $WarmupTimes = [UInt16[]]$_.WarmupTimes
                        $WarmupTimes[0] += [UInt16]($Pool.DAGsizeGiB * 2)

                        @{ 
                            API         = "EthMiner"
                            Arguments   = " --pool $($Protocol)://$([System.Web.HttpUtility]::UrlEncode($Pool.User)):$([System.Web.HttpUtility]::UrlEncode($Pool.Pass))@$($Pool.Host):$($Pool.PoolPorts | Select-Object -Last 1) --farm-recheck 10000 --farm-retries 40 --work-timeout 100000 --response-timeout 720 --api-bind 127.0.0.1:-$($MinerAPIPort)$($_.Arguments) $(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ } -join ',')"
                            DeviceNames = $AvailableMinerDevices.Name
                            DownloadURL = $URL
                            EnvVars     = @("SSL_NOVERIFY=TRUE")
                            Fee         = @(0) # Dev fee
                            Name        = $MinerName
                            Path        = $Path
                            Port        = $MinerAPIPort
                            Type        = $Type
                            WarmupTimes = $WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                            Workers     = @(@{ Pool = $Pool })
                        }
                    }
                }
            }
        }
    }
}