--!strict
-- Prints the table returned by a sibling settings.luau as JSON, so the merge
-- can be done with jq. Luau's CLI has no io or JSON library, which is why the
-- merge script copies this file next to the settings snapshot and requires it.

local settings = require("./settings")

local function encodeString(value: string): string
	local escaped = value:gsub('[%c"\\]', function(char: string): string
		if char == '"' then
			return '\\"'
		elseif char == "\\" then
			return "\\\\"
		end
		return string.format("\\u%04x", string.byte(char))
	end)
	return '"' .. escaped .. '"'
end

-- Pick the shortest decimal that reads back as the same double, so values
-- such as 1/3 keep the form OmniWM writes instead of gaining a ...31 tail.
local function encodeNumber(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		error("settings contain a non-finite number")
	end
	if value == math.floor(value) and math.abs(value) < 2 ^ 53 then
		return string.format("%d", value)
	end
	for precision = 15, 17 do
		local text = string.format("%." .. precision .. "g", value)
		if tonumber(text) == value then
			return text
		end
	end
	return string.format("%.17g", value)
end

local function isArray(value: { [any]: any }): boolean
	local count = 0
	for _ in value do
		count += 1
	end
	for index = 1, count do
		if value[index] == nil then
			return false
		end
	end
	return true
end

local function encode(value: any, path: string): string
	local kind = typeof(value)
	if kind == "string" then
		return encodeString(value)
	elseif kind == "number" then
		return encodeNumber(value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "table" then
		local parts = {}
		-- An empty table is written as an array; the renderer prints both as {}.
		if isArray(value) then
			for index, item in ipairs(value) do
				table.insert(parts, encode(item, `{path}[{index}]`))
			end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		for key, item in value do
			if typeof(key) ~= "string" then
				error(`{path} mixes array items and named keys`)
			end
			table.insert(parts, encodeString(key) .. ":" .. encode(item, `{path}.{key}`))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	-- Functions or other runtime values mean the file holds hand-written code.
	-- Rewriting it would silently drop that code, so stop instead.
	error(`{path} is a {kind}, which the Nix merge cannot preserve`)
end

if typeof(settings) ~= "table" or isArray(settings) then
	error("settings.luau must return a settings table")
end

print(encode(settings, "settings"))
