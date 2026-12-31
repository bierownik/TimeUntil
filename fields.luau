--!nonstrict

local UNITS = {
    { name = "Days", key = "days", seconds = 86400 },
    { name = "Hours", key = "hours", seconds = 3600 },
    { name = "Minutes", key = "minutes", seconds = 60 },
}

-- Derive option labels from UNITS so the list is defined in one place.
local UNIT_NAMES = {}
for i, unit in ipairs(UNITS) do
    UNIT_NAMES[i] = unit.name
end

local HINT = noctalia.tr("hint")
local INVALID = noctalia.tr("settings.target_date.description")
local PLACEHOLDER = noctalia.tr("placeholder")

local DAYS_IN_MONTH = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local resultText = HINT
local selectedUnit = 1
local targetDate = ""
local targetTimestamp = nil

-- Static parts of the layout never change, so build them once.
local ROOT_PROPS = { flexGrow = 1, gap = 12 }

local TITLE = ui.label({
    text = "Time Until",
    fontSize = 18,
    fontWeight = "bold",
    color = "on_surface",
})

local SUBTITLE = ui.label({
    text = "Target date and time",
    color = "on_surface_variant",
})

local function render()
    panel.render(ui.column(ROOT_PROPS, {
        TITLE,
        SUBTITLE,
        ui.input({
            key = "target-date",
            value = targetDate,
            placeholder = PLACEHOLDER,
            onSubmit = "onDateSubmit",
        }),
        ui.select({
            key = "time-unit",
            options = UNIT_NAMES,
            selectedIndex = selectedUnit,
            onChange = "onTimeUnitChange",
        }),
        ui.label({
            text = resultText,
            color = "primary",
        }),
    }))
end

local function isLeap(year)
    return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
end

local function isValidDate(year, month, day)
    if month < 1 or month > 12 or day < 1 then
        return false
    end

    local maxDay = DAYS_IN_MONTH[month]
    if month == 2 and isLeap(year) then
        maxDay = 29
    end

    return day <= maxDay
end

-- Built once at load time instead of scanning UNITS on every onOpen.
local UNIT_INDEX = {}
for i, unit in ipairs(UNITS) do
    UNIT_INDEX[unit.key] = i
end

local function parseTimestamp(text)
    if not text then
        return nil
    end

    -- One match extracts the date and captures whatever follows it.
    local y, mo, d, rest = string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d)(.*)$")
    if not y then
        return nil
    end

    local hour, minute
    if rest == "" then
        -- A date without a time means midnight.
        hour, minute = 0, 0
    else
        local hs, ms = string.match(rest, "^ (%d%d):(%d%d)$")
        if not hs then
            return nil
        end
        hour, minute = tonumber(hs), tonumber(ms)
    end

    local year, month, day = tonumber(y), tonumber(mo), tonumber(d)

    if not isValidDate(year, month, day)
        or hour < 0 or hour > 23
        or minute < 0 or minute > 59 then
        return nil
    end

    return os.time({
        year = year,
        month = month,
        day = day,
        hour = hour,
        min = minute,
        sec = 0,
    })
end

local function updateResult()
    if not targetTimestamp then
        resultText = HINT
        return
    end

    local remaining = targetTimestamp - os.time()
    if remaining <= 0 then
        resultText = "That date and time has passed."
        return
    end

    local unit = UNITS[selectedUnit]
    resultText = string.format("%.1f %s remaining.", remaining / unit.seconds, unit.key)
end

function onDateSubmit(value)
    local timestamp = parseTimestamp(value)

    if not timestamp then
        resultText = INVALID
        render()
        return
    end

    targetDate = value
    targetTimestamp = timestamp

    noctalia.state.set("timeuntil_target_timestamp", timestamp)
    noctalia.state.set("timeuntil_unit", UNITS[selectedUnit].key)

    updateResult()
    render()
end

function onTimeUnitChange(index, _text)
    selectedUnit = index
    noctalia.state.set("timeuntil_unit", UNITS[index].key)

    updateResult()
    render()
end

function onOpen(_context)
    local stateTimestamp = noctalia.state.get("timeuntil_target_timestamp")

    -- These keys match the setting names in plugin.toml.
    if type(stateTimestamp) == "number" then
        targetTimestamp = stateTimestamp
        targetDate = os.date("%Y-%m-%d %H:%M", stateTimestamp)
    else
        local configDate = noctalia.getConfig("timeuntil_target_date") or ""
        targetDate = configDate
        targetTimestamp = parseTimestamp(configDate)
    end

    local savedUnit = noctalia.state.get("timeuntil_unit")
        or noctalia.getConfig("timeuntil_time_units")

    -- Reading a nil key from a table is valid Lua and returns nil,
    -- so the fallback to 1 covers unknown or missing units.
    selectedUnit = UNIT_INDEX[savedUnit] or 1

    updateResult()
    render()
end