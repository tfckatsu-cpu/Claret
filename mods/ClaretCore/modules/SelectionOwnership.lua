-- Staged handshake only: this module installs no hooks and enables no policy.
-- Roster classification and expected identity must be supplied by the host.
function Create(roster, expected)
    if roster ~= 'none' and roster ~= 'supported-hotbuild' then roster = 'unknown' end
    if roster == 'supported-hotbuild' and type(expected) ~= 'table' then roster = 'unknown' end

    local branch, token, sink, lockReport = 'unsealed', nil, nil, nil
    local claimToken = {}
    local finished, failed, destroyed, passthroughReason = false, nil, false, nil
    local service = {}

    local function validToken(value)
        return token ~= nil and rawequal(value, token)
    end

    -- A valid claim commits broker ownership before either hook set is chosen.
    function service:Claim(version, identity)
        if destroyed then return false, 'destroyed' end
        if branch ~= 'unsealed' then
            if branch == 'claimed' and version == 1 and rawequal(identity, expected) then
                return false, 'duplicate'
            end
            return false, 'late'
        end
        if roster ~= 'supported-hotbuild' then return false, 'unsupported-roster' end
        if version ~= 1 then return false, 'version' end
        if not rawequal(identity, expected) then return false, 'identity' end
        token = claimToken
        branch = 'claimed'
        return true, token
    end

    -- No claim means passthrough for any known or suspected Hotbuild.
    function service:Seal()
        if destroyed then return false, 'destroyed' end
        if branch ~= 'unsealed' then return false, 'late' end
        branch = roster == 'none' and 'no-hotbuild' or 'passthrough'
        if branch == 'passthrough' then
            passthroughReason = roster == 'supported-hotbuild' and 'missing-claim' or 'unsupported-roster'
        end
        return true, branch
    end

    function service:RegisterSink(value, callback)
        if destroyed then return false, 'destroyed' end
        if branch ~= 'claimed' or not validToken(value) then return false, 'token' end
        if failed then return false, 'failed' end
        if finished then return false, 'late' end
        if sink ~= nil then return false, 'duplicate' end
        if type(callback) ~= 'function' then return false, 'sink' end
        sink = callback
        return true
    end

    function service:ReportLock(value, report)
        if destroyed then return false, 'destroyed' end
        if branch ~= 'claimed' or not validToken(value) then return false, 'token' end
        if failed then return false, 'failed' end
        if finished then return false, 'late' end
        if lockReport ~= nil then return false, 'duplicate' end
        if report ~= 'active' and report ~= 'delis' and report ~= 'unavailable' then
            return false, 'lock-report'
        end
        lockReport = report
        return true
    end

    function service:FinishInit(value)
        if destroyed then return false, 'destroyed' end
        if branch ~= 'claimed' or not validToken(value) then return false, 'token' end
        if failed then return false, 'failed' end
        if finished then return false, 'late' end
        finished = true
        if sink == nil or lockReport == nil then
            failed = 'initialization-incomplete'
            return false, failed
        end
        return true
    end

    function service:Fail(value)
        if destroyed then return false, 'destroyed' end
        if branch ~= 'claimed' or not validToken(value) then return false, 'token' end
        if failed then return false, 'failed' end
        failed = 'runtime-failure'
        return true
    end

    -- Handshake eligibility does not establish source provenance or safe writes.
    function service:Status()
        if destroyed then return branch, false, 'destroyed' end
        if branch == 'unsealed' then return branch, false, 'unsealed' end
        if branch == 'passthrough' then return branch, false, passthroughReason end
        if branch == 'no-hotbuild' then return branch, true, 'ready' end
        if failed then return branch, false, failed end
        if sink == nil then return branch, false, 'missing-sink' end
        if lockReport == nil then return branch, false, 'missing-lock' end
        if lockReport ~= 'active' then return branch, false, lockReport end
        if not finished then return branch, false, 'initializing' end
        return branch, true, 'ready'
    end

    function service:Destroy()
        destroyed, token, sink, lockReport = true, nil, nil, nil
    end

    return service
end
