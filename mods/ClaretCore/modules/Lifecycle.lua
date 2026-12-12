-- Original Claret implementation. State management is independent of ReUI.
-- Own/Every operate on game controls; Guard/Bind accept two callback arguments.

---@param start fun(scope:table)
---@param report fun(message:string)
---@return table
function Create(start, report)
    local active = false
    local disposed = false
    local busy = false
    local destroyRequested = false
    local cleanups = {}
    local scope
    local failure
    local startingFailure
    local hasStartingFailure = false
    local state = 'disabled'
    local controller = {}

    local function SafeString(value)
        local ok, result = pcall(tostring, value)
        if ok and type(result) == 'string' then return result end
        return '<unprintable error>'
    end

    local function SafeReport(message)
        pcall(report, message)
    end

    -- A fresh scope per start prevents callbacks from older runs being reused.
    local function NewScope()
        local current = { closed = false }
        function current:Defer(callback)
            assert(not self.closed, 'scope is closed')
            assert(type(callback) == 'function', 'cleanup must be a function')
            table.insert(cleanups, callback)
        end
        function current:Own(control)
            self:Defer(function()
                if not IsDestroyed(control) then control:Destroy() end
            end)
            return control
        end
        function current:Guard(callback)
            return function(sender, value)
                if self.closed then return end
                local ok, err = pcall(callback, sender, value)
                if not ok and not self.closed then controller:Fail(err) end
            end
        end
        function current:Bind(event, callback)
            local guarded = self:Guard(callback)
            self:Defer(function() event:Remove(guarded) end)
            event:Add(guarded)
        end
        -- For an exclusively owned control. No catch-up work after a slow frame.
        function current:Every(control, interval, callback)
            assert(interval > 0, 'interval must be positive')
            local elapsed = 0
            local guarded = self:Guard(callback)
            self:Defer(function()
                if not IsDestroyed(control) then
                    control:SetNeedsFrameUpdate(false)
                    control.OnFrame = function() end
                end
            end)
            control.OnFrame = function(self, delta)
                if current.closed then return end
                elapsed = elapsed + delta
                if elapsed >= interval then
                    elapsed = 0
                    guarded()
                end
            end
            control:SetNeedsFrameUpdate(true)
        end
        return current
    end

    local function Clean()
        if not scope then return end
        scope.closed = true
        -- LuaPlus retains the size recorded by table.insert across direct nil writes.
        local pending = cleanups
        cleanups = {}
        for i = table.getn(pending), 1, -1 do
            local ok, err = pcall(pending[i])
            if not ok then
                SafeReport('cleanup failed: ' .. SafeString(err))
            end
        end
        scope = nil
    end

    local function FinishDestroy()
        if not destroyRequested then return end
        active = false
        state = 'disabled'
        failure = nil
        Clean()
        disposed = true
        state = 'disposed'
        destroyRequested = false
        startingFailure = nil
        hasStartingFailure = false
    end

    function controller:Fail(message)
        if disposed then return end
        if busy then
            startingFailure = message
            hasStartingFailure = true
            return
        end
        if not active then return end
        busy = true
        active = false
        failure = SafeString(message)
        local reportMessage = 'feature failed: ' .. failure
        state = 'error'
        Clean()
        FinishDestroy()
        startingFailure = nil
        hasStartingFailure = false
        busy = false
        SafeReport(reportMessage)
    end

    ---@param enabled boolean
    ---@return boolean
    function controller:SetEnabled(enabled)
        if disposed or busy then return false end
        enabled = enabled and true or false
        if active == enabled then
            if not enabled then state = 'disabled'; failure = nil end
            return true
        end
        busy = true
        if enabled then
            scope = NewScope()
            startingFailure = nil
            hasStartingFailure = false
            failure = nil
            local ok, err = pcall(start, scope)
            local failed = not ok or hasStartingFailure
            local startupError = err
            if hasStartingFailure then startupError = startingFailure end
            startingFailure = nil
            hasStartingFailure = false
            if failed then
                failure = SafeString(startupError)
                state = 'error'
                Clean()
                SafeReport('start failed: ' .. failure)
            elseif not destroyRequested then
                active = true
                state = 'running'
            end
        else
            active = false
            state = 'disabled'
            failure = nil
            Clean()
        end
        FinishDestroy()
        startingFailure = nil
        hasStartingFailure = false
        local result = active == enabled
        if disposed and enabled then result = false end
        busy = false
        return result
    end

    ---@return boolean
    function controller:IsActive()
        return active
    end

    function controller:GetState()
        return state, failure
    end

    function controller:Destroy()
        if disposed or destroyRequested then return end
        destroyRequested = true
        if busy then return end
        busy = true
        FinishDestroy()
        busy = false
    end

    return controller
end
