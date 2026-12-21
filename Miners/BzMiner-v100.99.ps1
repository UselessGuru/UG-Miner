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
Version:        6.9.14
Version date:   2026/12/21
#>

# Pearl faster on Nvidia 20,30,40, and 50 gpus.
# Two types of kernels internally, will add an option in next update to choose between them
# OC sweep: several cards can sweep at the same time from the web dashboard. Choose the algorithm and its prices first, then tick the cards. Each running sweep has its own progress and Stop
# OC sweep: an overclock the driver refuses, one that gets too hot or a missing sensor reading now costs one trial and no longer stops the sweep
# OC sweep: an overclock that crashed or hung the card is marked as unstable. It is not tried again, and neither is anything past it, in later sweeps too. --oc-sweep-retry-unstable tries them again
# OC sweep: after a crash the sweep carries on by itself as soon as bzminer mines again. --oc-sweep-reboot also starts bzminer after a PC restart, and restarts the PC when a trial costs it the card
# OC sweep: a sweep with several crashes close together no longer ends early while trials still finish between them
# OC sweep: for several cards of the same model, sweep one and then apply its winner to all, or check just the winners on the others. --oc-sweep-use identical does it from the command line
# OC sweep: the web dashboard can search the XBAR ratio and voltage with one tick on cards that have them (RTX 3080, 3090, 5070 Ti, 5080, 5090), and greys them out on the others
# OC sweep: --oc-sweep-list prints the overclocks the sweeps found and the saved ones as --oc-* options and as a config.txt entry. Copy command line in the web dashboard does the same for one
# OC sweep: Use from now on in the web dashboard saves a winner for its card and algorithm, and bzminer sets it at every start. --oc-saved 0 ignores the saved ones
# OC sweep: the web dashboard fills in your electricity cost and the coin's price, difficulty and block reward by itself, and asks for what is missing
# OC sweep: prices entered in the web dashboard after a sweep now also change the selected overclock and the winners, not only the profits. A winner that was measured once can be measured again with one click
# OC sweep: limits, locks and trial length can be changed on an unfinished sweep, and its finished trials are kept
# OC sweep: every trial takes the time you set, 90 seconds by default, and the sweep says when that is too short for the card
# Fixed: mining could stop for good when an overclock reset met a web dashboard refresh on NVIDIA cards
# Fixed: when bzminer gave up after too many crashes, the overclock that crashed stayed on the card. It now puts the cards back to stock first
# Fixed: RTX 50 series cards ran one step (7.5 MHz) below the core clock they were locked to
# Fixed: Radeon Pro VII and MI50 cards on Linux kept changed clocks after a reset or an OC sweep
# Fixed: the core voltage of AMD cards on Linux was shown 1000 times too high
# Fixed: an OC sweep started on a hot card failed its first trial for a temperature the trial did not cause. It now cools the card down first
# Fixed: when the best overclock of an OC sweep failed its second trial, the next best one could be left out
# Fixed: an OC sweep took the core clock the card ran at as the highest to try, below the limit you set
# Fixed: an OC sweep left core clocks out when another tool had set a clock offset on the card
# Fixed: the web dashboard's chart read-out stayed on screen after hovering a sparkline

if (-not ($Devices = $Session.EnabledDevices.Where{ "AMD", "CPU", "INTEL" -contains $_.Type -or ($_.OpenCL.ComputeCapability -ge "5.0" -and $_.OpenCL.DriverVersion -ge [System.Version]"460.27.03") })) { return }

$URL = "https://github.com/bzminer/bzminer/releases/download/v100.99/bzminer_v100.99_windows.zip"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\bzminer.exe"
$DeviceEnumerator = "Bus"

$Algorithms = @(
    @{ Algorithms = @("Autolykos2", "");  Type = "AMD"; Fee = @(0.01);  MinMemGiBfree = 1.44; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 ergo") }
    @{ Algorithms = @("Cuckoo29", "");    Type = "AMD"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 c29") }
    @{ Algorithms = @("EtcHash", "");     Type = "AMD"; Fee = @(0.005); MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 etc") }
    @{ Algorithms = @("Ethash", "");      Type = "AMD"; Fee = @(0.005); MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 ethw") }
    @{ Algorithms = @("KawPow", "");      Type = "AMD"; Fee = @(0.01);  MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 kawpow") }
    @{ Algorithms = @("JanusHash", "");   Type = "AMD"; Fee = @(0.02);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 warthog") }
#   @{ Algorithms = @("NexaPow", "");     Type = "AMD"; Fee = @(0.02);  MinMemGiBfree = 3;    WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 nexa") }
    @{ Algorithms = @("Octopus", "");     Type = "AMD"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 cfx") }
    @{ Algorithms = @("PearlHash", "");   Type = "AMD"; Fee = @(0.02);  MinMemGiBfree = 4;    WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 pearl") }
#   @{ Algorithms = @("SHA256d", "");     Type = "AMD"; Fee = @(0);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 5);  ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 sha256d") } # ASIC
    @{ Algorithms = @("XelisHashV3", ""); Type = "AMD"; Fee = @(0.01);  MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --intel 0 --nvidia 0 --algo1 xelis") }

    @{ Algorithms = @("VerusHash", ""); Type = "CPU"; Fee = @(0.01);  MinMemGiBfree = 0; WarmupTimes = @(45, 0); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --algo1 verus") }
    @{ Algorithms = @("Zecnero", "");   Type = "CPU"; Fee = @(0.01);  MinMemGiBfree = 0; WarmupTimes = @(45, 0); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --algo1 zmr") }

    @{ Algorithms = @("Autolykos2", "");  Type = "INTEL"; Fee = @(0.01);  MinMemGiBfree = 1.24; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 ergo") }
    @{ Algorithms = @("Cuckoo29", "");    Type = "INTEL"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 c29") }
    @{ Algorithms = @("EtcHash", "");     Type = "INTEL"; Fee = @(0.005); MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 etc") }
    @{ Algorithms = @("Ethash", "");      Type = "INTEL"; Fee = @(0.005); MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 ethw") }
    @{ Algorithms = @("KawPow", "");      Type = "INTEL"; Fee = @(0.01);  MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 kawpow") }
    @{ Algorithms = @("JanusHash", "");   Type = "INTEL"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 warthog") }
#   @{ Algorithms = @("NexaPow", "");     Type = "INTEL"; Fee = @(0.02);  MinMemGiBfree = 3;    WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 nexa") }
    @{ Algorithms = @("Octopus", "");     Type = "INTEL"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --cpu 0 --nvidia 0 --algo1 cfx") }
    @{ Algorithms = @("PearlHash", "");   Type = "INTEL"; Fee = @(0.02);  MinMemGiBfree = 4;    WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 pearl") }
#   @{ Algorithms = @("SHA256d", "");     Type = "INTEL"; Fee = @(0);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 5);  ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 sha256d") } # ASIC
    @{ Algorithms = @("XelisHashV3", ""); Type = "INTEL"; Fee = @(0.01);  MinMemGiBfree = 1.08; WarmupTimes = @(45, 0);  ExcludeGPUarchitectures = " "; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --nvidia 0 --algo1 xelis") }

    @{ Algorithms = @("Autolykos2", "");  Type = "NVIDIA"; Fee = @(0.01);  MinMemGiBfree = 1.24; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 ergo") }
    @{ Algorithms = @("Cuckoo29", "");    Type = "NVIDIA"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 c29") }
    @{ Algorithms = @("EtcHash", "");     Type = "NVIDIA"; Fee = @(0.005); MinMemGiBfree = 1.24; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 etc") }
    @{ Algorithms = @("Ethash", "");      Type = "NVIDIA"; Fee = @(0.005); MinMemGiBfree = 1.24; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 ethw") }
    @{ Algorithms = @("KawPow", "");      Type = "NVIDIA"; Fee = @(0.01);  MinMemGiBfree = 1.08; WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 kawpow") }
    @{ Algorithms = @("JanusHash", "");   Type = "NVIDIA"; Fee = @(0.02);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 warthog") }
#   @{ Algorithms = @("NexaPow", "");     Type = "NVIDIA"; Fee = @(0.02);  MinMemGiBfree = 3;    WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 nexa") }
    @{ Algorithms = @("Octopus", "");     Type = "NVIDIA"; Fee = @(0.01);  MinMemGiBfree = 2;    WarmupTimes = @(60, 60); ExcludeGPUarchitectures = "^Pascal$|^Turing$"; ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --cpu 0 --cpu 0 --intel 0 --algo1 cfx") }
    @{ Algorithms = @("PearlHash", "");   Type = "NVIDIA"; Fee = @(0.02);  MinMemGiBfree = 4;    WarmupTimes = @(45, 15); ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 pearl") }
#   @{ Algorithms = @("SHA256d", "");     Type = "NVIDIA"; Fee = @(0);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 5);  ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 sha256d") } # ASIC
    @{ Algorithms = @("XelisHashV3", ""); Type = "NVIDIA"; Fee = @(0.01);  MinMemGiBfree = 1.24; WarmupTimes = @(45, 5);  ExcludeGPUarchitectures = " ";                 ExcludeGPUmodel = " "; ExcludePools = @(@(), @()); Arguments = @(" --amd 0 --cpu 0 --intel 0 --algo1 xelis") }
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
            $ExcludeGPUmodel = $_.ExcludeGPUmodel
            if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Model -notmatch $ExcludeGPUmodel -and $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                $ExcludePools = $_.ExcludePools
                foreach ($Pool0 in $MinerPools[0][$_.Algorithms[0]].Where{ $ExcludePools[0] -notcontains $_.Name }) { 
                    foreach ($Pool1 in $MinerPools[1][$_.Algorithms[1]].Where{ $ExcludePools[1] -notcontains $_.Name }) { 

                        $MinMemGiBfree = $_.MinMemGiBfree + $Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB
                        if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -ge $MinMemGiBfree }) { 

                            $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool0.AlgorithmVariant)$(if ($Pool1) { "&$($Pool1.AlgorithmVariant)" })"

                            $Arguments = $_.Arguments[0]
                            $Arguments = switch ($Pool0.Protocol) { 
                                "ethproxy"     { "$Arguments --pool1 ethproxy"; break }
                                "ethstratum1"  { "$Arguments --pool1 ethstratum"; break }
                                "ethstratum2"  { "$Arguments --pool1 ethstratum2"; break }
                                "ethstratumnh" { "$Arguments --pool1 ethstratum"; break }
                                default        { "$Arguments --pool1 stratum" }
                            }
                            $Arguments = if ($Pool0.PoolPorts[1]) { "$Arguments+ssl://" } else { "$Arguments+tcp://" }
                            $Arguments = "$Arguments$($Pool0.Host):$($Pool0.PoolPorts | Select-Object -Last 1)"
                            $Arguments = "$Arguments --user1 $($Pool0.User) --pass1 $($Pool0.Pass)"

                            if ($_.Algorithms[1]) { 
                                $Arguments = "$Arguments$($_.Arguments[1])"
                                $Arguments = switch ($Pool1.Protocol) { 
                                    "ethproxy"     { "$Arguments --pool2 ethproxy"; break }
                                    "ethstratum1"  { "$Arguments --pool2 ethstratum"; break }
                                    "ethstratum2"  { "$Arguments --pool2 ethstratum2"; break }
                                    "ethstratumnh" { "$Arguments --pool2 ethstratum"; break }
                                    default        { "$Arguments --pool2 stratum" }
                                }
                                $Arguments = if ($Pool1.PoolPorts[1]) { "$Arguments+ssl://" } else { "$Arguments+tcp://" }
                                $Arguments = "$Arguments$($Pool1.Host):$($Pool1.PoolPorts | Select-Object -Last 1)"
                                $Arguments = "$Arguments --user2 $($Pool1.User) --pass2"
                            }

                            # Allow more time to build larger DAGs, must use type cast to keep values in $_
                            $WarmupTimes = [UInt16[]]$_.WarmupTimes
                            $WarmupTimes[0] += [UInt16](($Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB) * 2)

                            @{ 
                                API         = "BzMiner"
                                Arguments   = "$Arguments --hashrate-window 5 --http_enabled --http_address 127.0.0.1 --http_port $MinerAPIPort --stall-guard off --disable_udp --no-color --no-watchdog$(if ($Type -ne "CPU") { " --devices $(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}:00' -f $_ } -join " ")" })"
                                DeviceNames = $AvailableMinerDevices.Name
                                DownloadURL = $URL
                                Fee         = $_.Fee # Dev fee
                                MinerURL    = "http://127.0.0.1:$($MinerAPIPort)"
                                Name        = $MinerName
                                Path        = $Path
                                Port        = $MinerAPIPort
                                Type        = $Type
                                WarmupTimes = $WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                                Workers     = @(($Pool0, $Pool1).ForEach{ if ($_) { @{ Pool = $_ } } })
                            }
                        }
                    }
                }
            }
        }
    }
}