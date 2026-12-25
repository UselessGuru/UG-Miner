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

#  Added algorithm 'randommachina' (PowMachina coin) for CPUs*
#  Added algorithm 'randomopca' (Opacra coin) for CPUs*
#  Improved algorithm 'pearlhash' on AMD GPUs
#  Efficiency improvements on algorithm 'pearlhash' for NVIDIA 5000 series GPUs
#  Improved algorithm 'quantus' and 'z0' on NVIDIA and AMD GPUs
#  Improved 'yespower' and 'yescrypt' based algorithms on CPU - leave on auto, don't set threads, affinity, etc.

if (-not ($Devices = $Session.EnabledDevices.Where{ $_.Type -eq "CPU" -or $_.Type -eq "INTEL" -or ($_.Type -eq "AMD" -and $_.Architecture -notmatch "GCN[1-3]" -and $_.OpenCL.ClVersion -match "OpenCL C [2\.\d+]") -or ($_.OpenCL.ComputeCapability -gt "5.0" -and $_.OpenCL.DriverVersion -ge "510.00") })) { return }

$URL = "https://github.com/doktor83/SRBMiner-Multi/releases/download/4.0.0/SRBMiner-Multi-4-0-0-win64.zip"
$Name = [String](Get-Item $MyInvocation.MyCommand.Path).BaseName
$Path = "Bin\$Name\SRBMiner-MULTI.exe"
$DeviceEnumerator = "Type_Vendor_Slot"

# Algorithm names in arguments values are case sensitive!
$Algorithms = @( 
    @{ Algorithms = @("0x10", "");                      Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 2;    WarmupTimes = @(45, 45);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm 0x10") }
    @{ Algorithms = @("Argon2d16000", "");              Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm argon2d_16000") }
    @{ Algorithms = @("Argon2d500", "");                Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(45, 45);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm argon2d_dynamic") }
    @{ Algorithms = @("Argon2idEfer", "");              Type = "AMD"; Fee = @(0.03);           MinMemGiBfree = 1;    WarmupTimes = @(45, 45);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm argon2id_exfer") }
    @{ Algorithms = @("Autolykos2", "");                Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1.24; WarmupTimes = @(45, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload") }
    @{ Algorithms = @("Autolykos2", "Decred");          Type = "AMD"; Fee = @(0.01, 0.01);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload", " --algorithm blake3_decred") }
    @{ Algorithms = @("Autolykos2", "HeavyHash");       Type = "AMD"; Fee = @(0.01, 0.0085);   MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload", " --algorithm heavyhash") }
    @{ Algorithms = @("Autolykos2", "SHA3x");           Type = "AMD"; Fee = @(0.01, 0.0065);   MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = "^Other$|^GCN\d$";         ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload", " --algorithm sha3xh") }
    @{ Algorithms = @("Blake3AN", "");                  Type = "AMD"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm blake3_an") }
    @{ Algorithms = @("CryptonightGpu", "");            Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm cryptonight_gpu") }
    @{ Algorithms = @("CryptonightTurtle", "");         Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(30, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm cryptonight_turtle") } # TeamRedMiner-v0.10.21 is fastest
    @{ Algorithms = @("CurveHash", "");                 Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 2;    WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm curvehash") }
    @{ Algorithms = @("Decred", "");                    Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(30, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm blake3_decred") }
    @{ Algorithms = @("EmberPoW", "");                  Type = "AMD"; Fee = @(0.085);          MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm emberpow") }
    @{ Algorithms = @("EtcHash", "");                   Type = "AMD"; Fee = @(0.0065);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm etchash") } # PhoenixMiner-v6.2c may be faster, but I see lower speed at the pool
    @{ Algorithms = @("EtcHash", "Decred");             Type = "AMD"; Fee = @(0.0065, 0.01);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm etchash", " --algorithm blake3_decred") }
    @{ Algorithms = @("EtcHash", "HeavyHash");          Type = "AMD"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(60, 60);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm etchash", " --algorithm heavyhash") }
    @{ Algorithms = @("Ethash", "");                    Type = "AMD"; Fee = @(0.0065);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm ethash") } # PhoenixMiner-v6.2c may be faster, but I see lower speed at the pool
    @{ Algorithms = @("Ethash", "Decred");              Type = "AMD"; Fee = @(0.0065, 0.01);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm ethash", " --algorithm blake3_decred") }
    @{ Algorithms = @("Ethash", "HeavyHash");           Type = "AMD"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(60, 60);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm ethash", " --algorithm heavyhash") }
    @{ Algorithms = @("EvoHash", "");                   Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm evohash") }
    @{ Algorithms = @("EvrProgPow", "");                Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm evrprogpow") }
    @{ Algorithms = @("FiroPow", "");                   Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm firopow") }
    @{ Algorithms = @("FishHash", "");                  Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm fishhash") }
    @{ Algorithms = @("FishHash", "Decred");            Type = "AMD"; Fee = @(0.0085, 0.01);   MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = "^Other$|^GCN\d$";         ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm fishhash", " --algorithm blake3_decred") }
    @{ Algorithms = @("HeavyHash", "");                 Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm heavyhash") } # FPGA
    @{ Algorithms = @("KawPow", "");                    Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm kawpow") }
    @{ Algorithms = @("Lyra2v2Webchain", "");           Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(30, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm lyra2v2_webchain") }
    @{ Algorithms = @("MeowPow", "");                   Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(75, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm meowpow") }
    @{ Algorithms = @("NebHash", "");                   Type = "AMD"; Fee = @(0.015);          MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm neb") }
    @{ Algorithms = @("Parano1d", "");                  Type = "AMD"; Fee = @(0.02);           MinMemGiBfree = 2;    WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm noid") }
    @{ Algorithms = @("PearlHash", "");                 Type = "AMD"; Fee = @(0.02);           MinMemGiBfree = 1.24; WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = "^Other$|^GCN\d$|^RDNA2$"; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm pearlhash") }
    @{ Algorithms = @("PhiHash", "");                   Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm phihash") }
    @{ Algorithms = @("Poseidon2", "");                 Type = "AMD"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm quantus") }
    @{ Algorithms = @("ProgPowEpic", "");               Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm progpow_epic") }
    @{ Algorithms = @("ProgPowZ", "");                  Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm progpow_zano") }
    @{ Algorithms = @("QHash", "");                     Type = "AMD"; Fee = @(0.015);          MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm qhash") }
    @{ Algorithms = @("SCCpow", "");                    Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm firopow") }
    @{ Algorithms = @("SHA256csd", "");                 Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm sha256mem") }
    @{ Algorithms = @("SHA256mem", "");                 Type = "AMD"; Fee = @(0.025);          MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm sha256d_csd") }
    @{ Algorithms = @("SHA3t", "");                     Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm sha3t") }
    @{ Algorithms = @("VertHash", "");                  Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(120, 30); ExcludeGPUarchitectures = "^Other$";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm verthash --verthash-dat-path ..\.$($Session.VertHashDatPath)") }
    @{ Algorithms = @("XeChain", "");                   Type = "AMD"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm xechain") }
    @{ Algorithms = @("XelisHashV3", "");               Type = "AMD"; Fee = @(0.015);          MinMemGiBfree = 1;    WarmupTimes = @(90, 20);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm xelishashv3") }
    @{ Algorithms = @("XHash", "");                     Type = "AMD"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm xhash", " --algorithm qhash") }
    @{ Algorithms = @("XHash", "QHash");                Type = "AMD"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm xhash") }
    @{ Algorithms = @("Yescrypt", "");                  Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(90, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm yescrypt") }
    @{ Algorithms = @("YescryptR8", "");                Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(90, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm yescryptr8") }
    @{ Algorithms = @("YescryptR16", "");               Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm yescryptr16") }
    @{ Algorithms = @("YescryptR32", "");               Type = "AMD"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm yescryptr32") }
    @{ Algorithms = @("Z0", "");                        Type = "AMD"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                       ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-intel --disable-gpu-nvidia --algorithm z0") }

    @{ Algorithms = @("RandomMachina", "");        Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randommachina") }
    @{ Algorithms = @("RandomOpca", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomopca") }
    @{ Algorithms = @("Argon2d16000", "");         Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm argon2d_16000") }
    @{ Algorithms = @("Argon2d500", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm argon2d_dynamic") }
    @{ Algorithms = @("Argon2Chukwa", "");         Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm argon2id_chukwa") }
    @{ Algorithms = @("Argon2Chukwa2", "");        Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm argon2id_chukwa2") }
    @{ Algorithms = @("Argon2idExfer", "");        Type = "CPU"; Fee = @(0.03);   WarmupTimes = @(30, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm argon2id_exfer") }
#   @{ Algorithms = @("CryptonightGpu", "");       Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(120, 30); ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm cryptonight_gpu --cpu-threads-intensity 2") } # Not profitable with CPU
#   @{ Algorithms = @("CryptonightTurtle", "");    Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm cryptonight_turtle --cpu-threads-intensity 2") } # Not profitable with CPU
#   @{ Algorithms = @("CryptonightUpx", "");       Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm cryptonight_upx --cpu-threads-intensity 2") } # Not profitable with CPU
    @{ Algorithms = @("CpuPower", "");             Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm cpupower") }
#   @{ Algorithms = @("CurveHash", "");            Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm curvehash") } # Not profitable with CPU
    @{ Algorithms = @("Ghostrider", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(180, 60); ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm ghostrider") }
    @{ Algorithms = @("Lyra2v2Webchain", "");      Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm lyra2v2_webchain") }
    @{ Algorithms = @("MachinahashC", "");         Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 60);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randommachina") }
#   @{ Algorithms = @("Mike", "");                 Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 60);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm mike") } # No results in time
    @{ Algorithms = @("MinotaurX", "");            Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(40, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm minotaurx") }
#   @{ Algorithms = @("Panthera"), "";             Type = "CPU"; Fee = @(0);      WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm panthera") } # Broken with 2.7.1
    @{ Algorithms = @("RandomAlpha", "");          Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomalpha --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomC64", "");            Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomc64 --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomL", "");              Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randoml --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomJuno", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(90, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomjuno --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomOpca", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomopca --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomPCN", "");            Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randompcn --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomScash", "");          Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(90, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomscash --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomScruple", "");        Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(90, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomscruple --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomSnap", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(90, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomsnap --Randomx-use-1gb-pages") }
#   @{ Algorithms = @("RandomxArq", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomarq --Randomx-use-1gb-pages") } # FPGA
    @{ Algorithms = @("Randomx2", "");             Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomx2 --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomxEpic", "");          Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(30, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomepic --Randomx-use-1gb-pages") }
    @{ Algorithms = @("Randomy", "");              Type = "CPU"; Fee = @(0.01);   WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomy") }
    @{ Algorithms = @("RandomVirel", "");          Type = "CPU"; Fee = @(0.01);   WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomvirel") }
    @{ Algorithms = @("RandomYada", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomyada --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomZQVX", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomzqvx --Randomx-use-1gb-pages") }
    @{ Algorithms = @("RandomZecnero", "");        Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm randomzecnero --Randomx-use-1gb-pages") }
    @{ Algorithms = @("Rinhash", "");              Type = "CPU"; Fee = @(0.01);   WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm rinhash") }
    @{ Algorithms = @("SHA256mem", "");            Type = "CPU"; Fee = @(0.025);  WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm sha256mem") }
    @{ Algorithms = @("YescryptR16", "");          Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yescryptr16") }
    @{ Algorithms = @("YescryptR32", "");          Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 45);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yescryptr32") }
    @{ Algorithms = @("YescryptR8", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yescryptr8") }
    @{ Algorithms = @("Yespower", "");             Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 40);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespower") }
    @{ Algorithms = @("Yespower2b", "");           Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespower2b") }
    @{ Algorithms = @("YespowerAdvc", "");         Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 40);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespoweradvc") }
    @{ Algorithms = @("YespowerEQPAY", "");        Type = "CPU"; Fee = @(0.002);  WarmupTimes = @(60, 40);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowereqpay") }
    @{ Algorithms = @("YespowerInterchained", ""); Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowerinterchained") }
    @{ Algorithms = @("YespowerLtncg", "");        Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowerltncg") }
    @{ Algorithms = @("YespowerMgpc", "");         Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowermgpc") }
    @{ Algorithms = @("YespowerMwc", "");          Type = "CPU"; Fee = @(0.085);  WarmupTimes = @(60, 0);   ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowermwc") }
    @{ Algorithms = @("YespowerR16", "");          Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowerr16") }
    @{ Algorithms = @("YespowerSugar", "");        Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowersugar") }
    @{ Algorithms = @("YespowerTide", "");         Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(60, 25);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yespowertide") }
    @{ Algorithms = @("YespowerUrx", "");          Type = "CPU"; Fee = @(0);      WarmupTimes = @(60, 15);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm YespowerUrx") }
    @{ Algorithms = @("Yescrypt", "");             Type = "CPU"; Fee = @(0.0085); WarmupTimes = @(90, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm yescrypt") }
    @{ Algorithms = @("XelisHashV3", "");          Type = "CPU"; Fee = @(0.015);  WarmupTimes = @(90, 20);  ExcludePools = @(@(), @()); Arguments = @(" --disable-gpu --algorithm xelishashv3") }

    @{ Algorithms = @("Autolykos2", "");                Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload") }
    @{ Algorithms = @("Autolykos2", "Decred");          Type = "INTEL"; Fee = @(0.01, 0.01);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 60);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload", " --algorithm blake3_decred") }
    @{ Algorithms = @("Autolykos2", "HeavyHash");       Type = "INTEL"; Fee = @(0.01, 0.0085);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 20);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload", " --algorithm heavyhash") }
    @{ Algorithms = @("Autolykos2", "SHA3x");           Type = "INTEL"; Fee = @(0.01, 0.0065);   MinMemGiBfree = 1.24; WarmupTimes = @(45, 60);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm autolykos2 --autolykos2-preload", " --algorithm sha3x") }
    @{ Algorithms = @("Blake3AN", "");                  Type = "INTEL"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm blake3_an") }
    @{ Algorithms = @("CryptonightGpu", "");            Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm cryptonight_gpu") }
    @{ Algorithms = @("Decred", "");                    Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 2;    WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm blake3_decred") }
    @{ Algorithms = @("EmberPoW", "");                  Type = "INTEL"; Fee = @(0.085);          MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm emberpow") }
    @{ Algorithms = @("EtcHash", "");                   Type = "INTEL"; Fee = @(0.0065);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm etchash") }
    @{ Algorithms = @("EtcHash", "Decred");             Type = "INTEL"; Fee = @(0.0065, 0.01);   MinMemGiBfree = 1.24; WarmupTimes = @(45, 60);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm etchash", " --algorithm blake3_decred") }
    @{ Algorithms = @("EtcHash", "HeavyHash");          Type = "INTEL"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(45, 60);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm etchash", " --algorithm heavyhash") }
    @{ Algorithms = @("Ethash", "");                    Type = "INTEL"; Fee = @(0.0065);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm ethash") }
    @{ Algorithms = @("Ethash", "Decred");              Type = "INTEL"; Fee = @(0.0065, 0.01);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 60);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm ethash", " --algorithm blake3_decred") }
    @{ Algorithms = @("Ethash", "HeavyHash");           Type = "INTEL"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(60, 60);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm ethash", " --algorithm heavyhash") }
    @{ Algorithms = @("EvoHash", "");                   Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm evohash") }
    @{ Algorithms = @("FiroPow", "");                   Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm firopow") }
    @{ Algorithms = @("FishHash", "");                  Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm fishhash") }
    @{ Algorithms = @("FishHash", "Decred");            Type = "INTEL"; Fee = @(0.01, 0.01);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm fishhash", " --algorithm blake3_decred") }
    @{ Algorithms = @("HeavyHash", "");                 Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 2;    WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm heavyhash") } # FPGA
    @{ Algorithms = @("KawPow", "");                    Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm kawpow") }
    @{ Algorithms = @("MeowPow", "");                   Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm meowpow") }
    @{ Algorithms = @("NebHash", "");                   Type = "INTEL"; Fee = @(0.015);          MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm neb") }
    @{ Algorithms = @("NeuroMorph", "");                Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm neuromorph") }
    @{ Algorithms = @("PhiHash", "");                   Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm phihash") }
    @{ Algorithms = @("Poseidon2", "");                 Type = "INTEL"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm quantus") }
    @{ Algorithms = @("ProgPowEpic", "");               Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm progpow_epic") }
    @{ Algorithms = @("ProgPowZ", "");                  Type = "INTEL"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm progpow_zano") }
    @{ Algorithms = @("QHash", "");                     Type = "INTEL"; Fee = @(0.015);          MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm qhash") }
    @{ Algorithms = @("SHA256csd", "");                 Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm sha256_csd") }
    @{ Algorithms = @("SHA3t", "");                     Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm sha3t") }
    @{ Algorithms = @("VertHash", "");                  Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(120, 30); ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm verthash --verthash-dat-path ..\.$($Session.VertHashDatPath)") }
    @{ Algorithms = @("XeChain", "");                   Type = "INTEL"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm xechain") }
    @{ Algorithms = @("XelisHashV3", "");               Type = "INTEL"; Fee = @(0.015);          MinMemGiBfree = 1;    WarmupTimes = @(90, 20);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm xelishashv3") }
    @{ Algorithms = @("XHash", "");                     Type = "INTEL"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm xhash") }
#   @{ Algorithms = @("XHash", "QHash");                Type = "INTEL"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm xhash", " --algorithm qhash") }
    @{ Algorithms = @("Z0", "");                        Type = "INTEL"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " "; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-nvidia --algorithm z0") }

    @{ Algorithms = @("Argon2idExfer", "");             Type = "NVIDIA"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(30, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm argon2id_exfer") }
    @{ Algorithms = @("Autolykos2", "");                Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1.24; WarmupTimes = @(30, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm autolykos2 --autolykos2-preload") }
    @{ Algorithms = @("Autolykos2", "Decred");          Type = "NVIDIA"; Fee = @(0.01, 0.01);     MinMemGiBfree = 1.24; WarmupTimes = @(60, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm autolykos2 --autolykos2-preload", " --algorithm blake3_decred") }
    @{ Algorithms = @("Autolykos2", "HeavyHash");       Type = "NVIDIA"; Fee = @(0.01, 0.0085);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 20);  ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm autolykos2 --autolykos2-preload", " --algorithm heavyhash") }
    @{ Algorithms = @("Autolykos2", "SHA3x");           Type = "NVIDIA"; Fee = @(0.01, 0.0065);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 10);  ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm autolykos2 --autolykos2-preload", " --algorithm sha3x") }
    @{ Algorithms = @("Blake3AN", "");                  Type = "NVIDIA"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm blake3_an") }
    @{ Algorithms = @("CryptonightGpu", "");            Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm cryptonight_gpu") }
    @{ Algorithms = @("CryptonightTurtle", "");         Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(30, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm cryptonight_turtle") } # TeamRedMiner-v0.10.21 is fastest
    @{ Algorithms = @("Decred", "");                    Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(30, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm blake3_decred") }
    @{ Algorithms = @("EmberPoW", "");                  Type = "NVIDIA"; Fee = @(0.085);          MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm emberpow") }
    @{ Algorithms = @("EtcHash", "");                   Type = "NVIDIA"; Fee = @(0.0065);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 10);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm etchash") } # PhoenixMiner-v6.2c may be faster, but I see lower speed at the pool
    @{ Algorithms = @("EtcHash", "Decred");             Type = "NVIDIA"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(45, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm etchash", " --algorithm blake3_decred") }
    @{ Algorithms = @("EtcHash", "HeavyHash");          Type = "NVIDIA"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(45, 20);  ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm etchash", " --algorithm heavyhash") }
    @{ Algorithms = @("Ethash", "");                    Type = "NVIDIA"; Fee = @(0.0065);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm ethash") } # PhoenixMiner-v6.2c may be faster, but I see lower speed at the pool
    @{ Algorithms = @("Ethash", "Decred");              Type = "NVIDIA"; Fee = @(0.0065, 0.01);   MinMemGiBfree = 1.24; WarmupTimes = @(60, 60);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm ethash", " --algorithm blake3_decred") }
    @{ Algorithms = @("Ethash", "HeavyHash");           Type = "NVIDIA"; Fee = @(0.0065, 0.0085); MinMemGiBfree = 1.24; WarmupTimes = @(60, 20);  ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm ethash", " --algorithm heavyhash") }
    @{ Algorithms = @("EvoHash", "");                   Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = "";                  ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm evohash") }
    @{ Algorithms = @("EvrProgPow", "");                Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm evrprogpow") }
    @{ Algorithms = @("FiroPow", "");                   Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm firopow") }
    @{ Algorithms = @("FishHash", "");                  Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm fishhash") }
    @{ Algorithms = @("FishHash", "Decred");            Type = "NVIDIA"; Fee = @(0.01, 0.01);     MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm fishhash", " --algorithm blake3_decred") }
    @{ Algorithms = @("HeavyHash", "");                 Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(45, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm heavyhash") } # FPGA
    @{ Algorithms = @("KawPow", "");                    Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@("NiceHash"), @()); Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm kawpow") }
    @{ Algorithms = @("Lyra2v2Webchain", "");           Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(30, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm lyra2v2_webchain") }
    @{ Algorithms = @("MeowPow", "");                   Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm meowpow") }
    @{ Algorithms = @("NebHash", "");                   Type = "NVIDIA"; Fee = @(0.015);          MinMemGiBfree = 1.38; WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm neb") }
    @{ Algorithms = @("OggPoW", "");                    Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm oggpow") }
    @{ Algorithms = @("Parano1d", "");                  Type = "NVIDIA"; Fee = @(0.02);           MinMemGiBfree = 2;    WarmupTimes = @(60, 15);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-ams --disable-gpu-intel --algorithm noid") }
    @{ Algorithms = @("PearlHash", "");                 Type = "NVIDIA"; Fee = @(0.02);           MinMemGiBfree = 1.24; WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = "^Pascal$|^Turing$"; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm pearlhash") }
    @{ Algorithms = @("PhiHash", "");                   Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm phihash") }
    @{ Algorithms = @("Poseidon2", "");                 Type = "NVIDIA"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm quantus") }
    @{ Algorithms = @("ProgPowEpic", "");               Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm progpow_epic") }
    @{ Algorithms = @("ProgPowZ", "");                  Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm progpow_zano") }
    @{ Algorithms = @("QHash", "");                     Type = "NVIDIA"; Fee = @(0.015);          MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm qhash") }
    @{ Algorithms = @("SCCpow", "");                    Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm firopow") }
    @{ Algorithms = @("SHA256csd", "");                 Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm sha256_csd") }
    @{ Algorithms = @("SHA256mem", "");                 Type = "NVIDIA"; Fee = @(0.025);          MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm sha256mem") }
    @{ Algorithms = @("SHA3t", "");                     Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm sha3t") }
    @{ Algorithms = @("VertHash", "");                  Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(120, 30); ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm verthash --verthash-dat-path ..\.$($Session.VertHashDatPath)") }
    @{ Algorithms = @("XeChain", "");                   Type = "NVIDIA"; Fee = @(0.01);           MinMemGiBfree = 1;    WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm xechain") }
    @{ Algorithms = @("XelisHashV3", "");               Type = "NVIDIA"; Fee = @(0.015);          MinMemGiBfree = 1;    WarmupTimes = @(90, 20);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm xelishashv3") }
    @{ Algorithms = @("XHash", "");                     Type = "NVIDIA"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm xhash") }
    @{ Algorithms = @("XHash", "QHash");                Type = "NVIDIA"; Fee = @(0.03);           MinMemGiBfree = 1.24; WarmupTimes = @(60, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm xhash", " --algorithm qhash") }
    @{ Algorithms = @("Yescrypt", "");                  Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(90, 40);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm yescrypt") }
    @{ Algorithms = @("YescryptR8", "");                Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(90, 30);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm yescryptr8") }
    @{ Algorithms = @("YescryptR16", "");               Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(60, 30);  ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm yescryptr16") }
    @{ Algorithms = @("YescryptR32", "");               Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1;    WarmupTimes = @(90, 0);   ExcludeGPUarchitectures = "^Pascal$";          ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm yescryptr32") }
    @{ Algorithms = @("Yespower", "");                  Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 1.24; WarmupTimes = @(60, 40);  ExcludeGPUarchitectures = "^Pascal$|^Turing$"; ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm yespower") }
    @{ Algorithms = @("YespowerTide", "");              Type = "NVIDIA"; Fee = @(0.0085);         MinMemGiBfree = 4;    WarmupTimes = @(60, 40);  ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm yespowertide") }
    @{ Algorithms = @("Z0", "");                        Type = "NVIDIA"; Fee = @(0.02);           MinMemGiBfree = 1;    WarmupTimes = @(45, 0);   ExcludeGPUarchitectures = " ";                 ExcludePools = @(@(), @());           Arguments = @(" --disable-cpu --disable-gpu-amd --disable-gpu-intel --algorithm z0") }
)

$Algorithms = $Algorithms.Where{ $MinerPools[0][$_.Algorithms[0]] }
$Algorithms = $Algorithms.Where{ -not $_.Algorithms[1] -or $MinerPools[1][$_.Algorithms[1]] }

if ($Algorithms) { 

    if (-not $Session.Config.DryRun) { 
        # Allowed max loss for 1. algorithm
        $GpuDualMaxLosses = @(2, 4, 7, 10, 15, 21, 30)

        # Build command sets for max loss
        $Algorithms = $Algorithms.ForEach{ 
            $_.PsObject.Copy()
            if ($_.Algorithms[1]) { 
                foreach ($GpuDualMaxLoss in $GpuDualMaxLosses) { 
                    $_.GpuDualMaxLoss = $GpuDualMaxLoss
                    $_.PsObject.Copy()
                }
            }
        }
        Remove-Variable GpuDualMaxLosses, GpuDualMaxLoss -ErrorAction Ignore
    }

    ($Devices | Group-Object -Property Type, Model).ForEach{ 
        $MinerDevices = $_.Group
        $Model = $MinerDevices[0].Model
        $Type = $MinerDevices[0].Type

        $MinerAPIPort = $Session.MinerBaseAPIport + ($MinerDevices.Id | Sort-Object -Bottom 1)

        $Algorithms.Where{ $_.Type -eq $Type }.ForEach{ 
            $ExcludeGPUarchitectures = $_.ExcludeGPUarchitectures
            if ($SupportedMinerDevices = $MinerDevices.Where{ $_.Type -eq "CPU" -or $_.Architecture -notmatch $ExcludeGPUarchitectures }) { 

                if ($_.Algorithms[0] -eq "VertHash" -and ([System.IO.FileInfo]$Session.VertHashDatPath).Length -ne 1283457024) { 
                    $PrerequisitePath = $Session.VertHashDatPath
                    $PrerequisiteURL  = "https://github.com/UselessGuru/UG-Miner-Extras/releases/download/VertHashDataFile/VertHash.dat"
                }
                else { 
                    $PrerequisitePath = ""
                    $PrerequisiteURL  = ""
                }

                $ExcludePools = $_.ExcludePools
                foreach ($Pool0 in $MinerPools[0][$_.Algorithms[0]].Where{ $ExcludePools[0] -notcontains $_.Name }) { 
                    foreach ($Pool1 in $MinerPools[1][$_.Algorithms[1]].Where{ $ExcludePools[1] -notcontains $_.Name }) { 
                        $Pools = @(($Pool0, $Pool1).Where{ $_ })

                        $MinMemGiBfree = $_.MinMemGiBfree + $Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB
                        if ($MinMemGiBfree -ne $_.MinMemGiBfree -and $MinMemGiBfree -lt 3.8) { $MinMemGiBfree = 3.8 } # Miner uses 3.8GiB DAG for donation.
                        if ($AvailableMinerDevices = $SupportedMinerDevices.Where{ $_.MemoryGiBfree -gt $MinMemGiBfree }) { 

                            $MinerName = "$Name-$($AvailableMinerDevices.Count)x$Model-$($Pool0.AlgorithmVariant)$(if ($Pool1) { "&$($Pool1.AlgorithmVariant)$(if ($_.GpuDualMaxLoss) { "-DualMaxLoss $($_.GpuDualMaxLoss)" })"})"

                            $Arguments = ""
                            foreach ($Pool in $Pools) { 
                                if ($Pool.Algorithm -match $Session.RegexAlgoIsEthash) { 
                                    switch ($Pool.Protocol) { 
                                        "minerproxy"   { $Arguments = "$Arguments --esm 0"; break }
                                        "ethproxy"     { $Arguments = "$Arguments --esm 0"; break }
                                        "ethstratum1"  { $Arguments = "$Arguments --esm 1"; break }
                                        "ethstratum2"  { $Arguments = "$Arguments --esm 2"; break }
                                        "ethstratumnh" { $Arguments = "$Arguments --esm 2" }
                                    }
                                }
                                $Arguments = "$Arguments$($_.Arguments[$Pools.IndexOf($Pool)]) --pool $(if ($Pool.PoolPorts[1]) { "ssl://$($Pool.Host):$($Pool.PoolPorts[1])" } else { "tcp://$($Pool.Host):$($Pool.PoolPorts[0])" })"
                                $Arguments = "$Arguments --wallet $($Pool.User) --pass $($Pool.Pass)"
                                if ($Pool.Name -eq "NiceHash") { $Arguments = "$Arguments --nicehash true" }
                                if ($_.GpuDualMaxLoss) { $Arguments = "$Arguments --gpu-dual-max-loss $($_.GpuDualMaxLoss)" }
                            }

                            if ($_.Type -eq "CPU") { 
                                $Arguments = "$Arguments --cpu-threads $($AvailableMinerDevices.CIM.NumberOfLogicalProcessors - $Session.Config.CPUMiningReserveCPUcore))"
                            }
                            else { 
                                $Arguments = "$Arguments --gpu-id $(($AvailableMinerDevices.$DeviceEnumerator | Sort-Object -Unique).ForEach{ '{0:x}' -f $_ } -join ',')"
                            }

                            # Allow more time to build larger DAGs, must use type cast to keep values in $_
                            $WarmupTimes = [UInt16[]]$_.WarmupTimes
                            $WarmupTimes[0] += [UInt16](($Pool0.DAGsizeGiB + $Pool1.DAGsizeGiB) * 2)

                            if ($_.Algorithms[0] -eq "KawPow" -and "HashCryptos", "MiningDutch" -contains $Pool0) { $Arguments = "$Arguments --retry-time 1" }

                            # Apply tuning parameters
                            if ($_.Type -eq "CPU" -and -not $Session.ApplyMinerTweaks) { $Arguments = "$Arguments --disable-msr-tweaks" }

                            @{ 
                                API              = "SRBMiner"
                                Arguments        = "$Arguments --api-rig-name $($Pool.WorkerName) --api-enable --api-port $MinerAPIPort"
                                DeviceNames      = $AvailableMinerDevices.Name
                                DownloadURL      = $URL
                                Fee              = $_.Fee # Dev fee
                                MinerURL         = "http://127.0.0.1:$($MinerAPIPort)/stats"
                                Name             = $MinerName
                                Path             = $Path
                                Port             = $MinerAPIPort
                                PrerequisitePath = $PrerequisitePath
                                PrerequisiteURL  = $PrerequisiteURL
                                Type             = $Type
                                WarmupTimes      = $WarmupTimes # First value: seconds until miner must send first sample, if no sample is received miner will be marked as failed; second value: seconds from first sample until miner sends stable hashrates that will count for benchmarking
                                Workers          = @($Pools.ForEach{ @{ Pool = $_ } })
                            }
                        }
                    }
                }
            }
        }
    }
}
