local IS_DEBUG = os.getenv("LOCAL_LUA_DEBUGGER_VSCODE") == "1" and arg[2] == "debug"
if IS_DEBUG then
	require("lldebugger").start()

	function love.errorhandler(msg)
		error(msg, 2)
	end
end

local ioc = require("lua-ioc")
local Container = ioc.Container
local BindingType = ioc.BindingType

---@class LogService
---@field private level string
local LogService = {}
LogService.__index = LogService
setmetatable(LogService, {
    __call = function(cls, ...)
        return cls.new(...)
    end,
    __tostring = function()
        return "LogService"
    end,
})

---Creates a new LogService instance.
---@param level string The logging level.
---@return LogService
function LogService.new(level)
    local self = setmetatable({}, LogService)
    self.level = level or "INFO"
    return self
end

---Logs a message.
---@param message string The message to log.
function LogService:log(message)
    print("[" .. self.level .. "] " .. message)
end

---@class ExtraParamService
---@field private __logger LogService
---@field private info string
local ExtraParamService = {}
ExtraParamService.__index = ExtraParamService
setmetatable(ExtraParamService, {
    __call = function(cls, ...)
        return cls.new(...)
    end,
    __tostring = function()
        return "ExtraParamService"
    end,
})

---Creates a new ExtraParamService instance.
---@param container Container The IoC container to resolve dependencies from.
---@return ExtraParamService
function ExtraParamService.new(container)
    local self = setmetatable({}, ExtraParamService)
    self.__logger = container:resolve(LogService)

    return self
end

function ExtraParamService:doExtra()
    self.__logger:log("Doing extra work!")
end

---@class DoSomethingService
---@field logService LogService
---@field extraParamService ExtraParamService
local DoSomethingService = {}
DoSomethingService.__index = DoSomethingService
setmetatable(DoSomethingService, {
    __call = function(cls, ...)
        return cls.new(...)
    end,
    __tostring = function()
        return "DoSomethingService"
    end,
})

---Creates a new DoSomethingService instance.
---@param container Container The IoC container to resolve dependencies from.
function DoSomethingService.new(container)
    local self = setmetatable({}, DoSomethingService)
    self.logService = container:resolve(LogService)
    self.extraParamService = container:resolve(ExtraParamService)

    return self
end

---Performs an action.
function DoSomethingService:doSomething()
    self.logService:log("Doing something!")
    self.extraParamService:doExtra()
end

local ioc = Container()
ioc:register(LogService, LogService, BindingType.Singleton)
ioc:register(DoSomethingService, DoSomethingService, BindingType.Transient)
ioc:register(ExtraParamService, ExtraParamService, BindingType.Transient)

local doSomethingService1 = ioc:resolve(DoSomethingService)
doSomethingService1:doSomething()
doSomethingService1.logService:log("Hello from doSomethingService!")

local doSomethingService2 = ioc:resolve(DoSomethingService)
doSomethingService2.logService:log("Hello again from doSomethingService!")
assert(doSomethingService1 ~= doSomethingService2, "doSomethingService instances are the same!")
assert(doSomethingService1.logService == doSomethingService2.logService, "logService instances in doSomethingService are not the same!")

local logService1 = ioc:resolve(LogService)
local logService2 = ioc:resolve(LogService)
assert(logService1 == logService2, "logService instances are not the same!")
assert(logService1 == doSomethingService1.logService, "logService instances do not match!")