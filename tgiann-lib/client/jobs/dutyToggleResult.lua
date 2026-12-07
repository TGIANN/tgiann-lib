---What tgiLib.ToggleDuty did. The values are the strings it always returned, so a script may compare either.
---@enum DutyToggleResult
DutyToggleResult = {
    OnDuty = "onDuty",     -- the player went on duty
    OffDuty = "offDuty",   -- the player went off duty
    DutyFull = "dutyFull", -- the job's on-duty limit is reached (returned by a duty script that has one)
}

tgiLib.DutyToggleResult = DutyToggleResult
