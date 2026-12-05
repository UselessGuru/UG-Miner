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
File:           \Includes\MinerAPIs\GMiner.ps1
Version:        6.9.10
Version date:   2026/12/05
#>

[NoRunspaceAffinity()]
class GMiner : Miner { 
    [Object]GetMinerData () { 
        $Timeout = 5 # seconds
        $Data = [PSCustomObject]@{ }
        $Request = "http://127.0.0.1:$($this.Port)/stat"

        try { 
            $Data = Invoke-RestMethod -Uri $Request -Method GET -ConnectionTimeoutSeconds $Timeout -OperationTimeoutSeconds $Timeout -DisableKeepAlive 2>$null 3>$null 4>$null 5>$null 6>$null
            if ($Error) { $Error.Remove($Error[0]) }
            if (-not $Data.devices) { return $null }

            $Hashrate = [PSCustomObject]@{ }
            $HashrateName = [String]$this.Algorithms[0]
            $HashrateValue = [Double](($Data.devices.speed | Measure-Object -Sum).Sum)
            if (-not $HashrateValue -and $Data.devices.speed -contains $null) { return $null }
            $Hashrate | Add-Member @{ $HashrateName = $HashrateValue }

            $Shares = [PSCustomObject]@{ }
            $SharesAccepted = [Int64]$Data.total_accepted_shares
            $SharesRejected = [Int64]$Data.total_rejected_shares
            $SharesInvalid = [Int64]$Data.total_invalid_shares
            $Shares | Add-Member @{ $HashrateName = @($SharesAccepted, $SharesRejected, $SharesInvalid, ($SharesAccepted + $SharesRejected + $SharesInvalid)) }

            if ($HashrateName = [String]($this.Algorithms -ne $HashrateName)) { 
                $HashrateValue = [Double](($Data.devices.speed2 | Measure-Object -Sum).Sum)
                if (-not $HashrateValue -and $Data.devices.speed2 -contains $null) { return $null }
                $Hashrate | Add-Member @{ $HashrateName = $HashrateValue }

                $SharesAccepted = [Int64]$Data.total_accepted_shares2
                $SharesRejected = [Int64]$Data.total_rejected_shares2
                $SharesInvalid = [Int64]$Data.total_invalid_shares2
                $Shares | Add-Member @{ $HashrateName = @($SharesAccepted, $SharesRejected, $SharesInvalid, ($SharesAccepted + $SharesRejected + $SharesInvalid)) }
            }

            $PowerConsumption = [Double]0

            if ($this.ReadPowerConsumption) { 
                $PowerConsumption = [Double]($Data.devices | Measure-Object power_usage -Sum).Sum
                if (-not $PowerConsumption -or $PowerConsumption -gt 1000 -or $PowerConsumption -lt 0) { 
                    $PowerConsumption = $this.GetPowerConsumption()
                }
            }

            return @{ 
                Date             = [DateTime]::Now.ToUniversalTime()
                Hashrate         = $Hashrate
                PowerConsumption = $PowerConsumption
                Shares           = $Shares
            }
        }
        catch { 
            return $null
        }
    }
}