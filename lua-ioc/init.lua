---@enum BindingType
local bindingType = {
    Singleton = "singleton",
    Transient = "transient",
}

---@enum Mode
local iocMode = {
    ServiceLocator = "serviceLocator",
    DependencyInjection = "dependencyInjection",
}

---@class Binding
---@field constructor function The function to create an implementation bound to the interface.
---@field type BindingType The type of the binding.
---@field instance any The singleton instance, if applicable.

---An IoC Container implementation in Lua.
---@class Container
---@operator call: Container
---@field private __mode Mode The mode of the container.
---@field private __bindings table<table, Binding> A table to hold interface to implementation bindings.
---@field private __argumentNameTransform fun(argumentName: string): string A function to transform argument names to class names.
---@field private __nameToBindingMap table<string, table> A map from interface names to their bindings.
local Container = {}
Container.__index = Container

setmetatable(Container, {
    __call = function(cls, ...)
        return cls.new(...)
    end,
    __tostring = function()
        return "Container"
    end,
})

---Creates a new IoC Container instance.
---@param mode? Mode The mode of the container.
---@param argumentNameTransform? fun(argumentName: string): string A function to transform argument names to class names.
---@return Container
function Container.new(mode, argumentNameTransform)
    local self = setmetatable({}, Container)

    self.__mode = mode or iocMode.ServiceLocator
    self.__bindings = {}
    self.__nameToBindingMap = {}
    self.__argumentNameTransform = argumentNameTransform or function(argumentName)
        -- By default capitalise the first letter: loggerService -> LoggerService
        return argumentName:gsub("^%l", string.upper)
    end

    self:registerSingletonInstance(Container, self)
    return self
end

---Registers a binding between an interface and its implementation.
---@param interface table The name of the interface.
---@param implementation table The implementation to bind to the interface.
---@param type BindingType The binding type.
function Container:register(interface, implementation, type)
    local metatable = getmetatable(interface)
    assert(metatable and metatable.__tostring, "Interface must have a __tostring metamethod!")

    self.__bindings[interface] = {
        constructor = implementation,
        type = type,
        instance = nil,
    }

    self.__nameToBindingMap[tostring(interface)] = interface
end

---Registers an existing instance for an interface.
---@param interface table The name of the interface.
---@param instance any The instance to register.
function Container:registerSingletonInstance(interface, instance)
    local metatable = getmetatable(interface)
    assert(metatable and metatable.__tostring, "Interface must have a __tostring metamethod!")

    self.__bindings[interface] = {
        constructor = function() return instance end,
        type = "singleton",
        instance = instance,
    }

    self.__nameToBindingMap[tostring(interface)] = interface
end

---Resolves an implementation for a given interface.
---@generic T
---@param interface T The name of the interface.
---@return T # The resolved implementation.
function Container:resolve(interface)
    local binding = self.__bindings[interface]

    if not binding then
        error("No binding found for interface: " .. interface)
    end

    if binding.type == "singleton" then
        if not binding.instance then
            binding.instance = binding.constructor()
        end

        return binding.instance
    elseif binding.type == "transient" then
        if self.__mode == iocMode.DependencyInjection then
            return binding.constructor(self:resolveDependencies(binding.constructor))
        else
            return binding.constructor(self:resolve(Container))
        end
    else
        error("Unknown binding type: " .. tostring(binding.type))
    end
end

local function transformArgumentNameToClassName(argumentName)
    return argumentName:gsub("^%l", string.upper)
end

---Resolves dependencies for a given implementation.
---@param constructor function The constructor for the implementation to resolve dependencies for.
---@return table ... The resolved dependencies.
function Container:resolveDependencies(constructor)
    local params = {}
    local info = debug.getinfo(constructor, "u")

    for i = 1, info.nparams do
        local parameterName = debug.getlocal(constructor, i)
        assert(parameterName, ("Failed to get parameter name for parameter %d of %s"):format(i, tostring(constructor)))

        local className = transformArgumentNameToClassName(parameterName)
        local type = self:getTypeByName(className)

        table.insert(params, self:resolve(type))
    end

    return unpack(params)
end

---Gets the interface type by its name.
---@param name string The name of the interface.
---@return table The interface type.
function Container:getTypeByName(name)
    local interface = self.__nameToBindingMap[name]

    if not interface then
        error("No binding found for interface name: " .. name)
    end

    return interface
end

return {
    Container = Container,
    BindingType = bindingType,
    Mode = iocMode,
}