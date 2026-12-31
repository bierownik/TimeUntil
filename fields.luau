--!nonstrict

local UNITS = {
    { name = "Days", key = "days", seconds = 86400 },
    { name = "Hours", key = "hours", seconds = 3600 },
    { name = "Minutes", key = "minutes", seconds = 60 },
}

local DEFAULT_UNIT = 1

local STRINGS = {
    title       = noctalia.tr("title"),
    subtitle    = noctalia.tr("subtitle"),
    hint        = noctalia.tr("hint"),
    invalid     = noctalia.tr("settings.target_date.description"),
    placeholder = noctalia.tr("placeholder"),
    passed      = noctalia.tr("passed"),
    underMinute = noctalia.tr("underMinute"),
    remaining   = noctalia.tr("remaining"),
}

local UNIT_NAMES = {}
local UNIT_INDEX = {}
for i, unit in ipairs(UNITS) do
    UNIT_NAMES[i] = unit.name
    UNIT_INDEX[unit.key] = i
end

local DAYS_IN_MONTH = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local resultText = STRINGS.hint
local selectedUnit = DEFAULT_UNIT
local inputText = ""
local targetTimestamp = nil

local ROOT_PROPS = { flexGrow = 1, gap = 12 }

local TITLE = ui.label({
    text = STRINGS.title,
    fontSize = 18,
    fontWeight = "bold",
    color = "on_surface",
})

local SUBTITLE = ui.label({
    text = STRINGS.subtitle,
    color = "on_surface_variant",
})

local function render()
    panel.render(ui.column(ROOT_PROPS, {
        TITLE,
        SUBTITLE,
        ui.input({
            key = "target-date",
            value = inputText,
            placeholder = STRINGS.placeholder,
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

local function parseTimestamp(text)
    if type(text) ~= "string" then
        return nil
    end

    local trimmed = text:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" then
        return nil
    end

    local y, mo, d, rest = trimmed:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)(.*)$")
    if not y then
        return nil
    end

    local hour, minute, second = 0, 0, 0
    if rest ~= "" then
        local hs, ms, ss = rest:match("^[ T](%d%d):(%d%d):(%d%d)$")
        if not hs then
            hs, ms = rest:match("^[ T](%d%d):(%d%d)$")
        end
        if not hs then
            return nil
        end
        hour, minute = tonumber(hs), tonumber(ms)
        second = ss and tonumber(ss) or 0
    end

    local year, month, day = tonumber(y), tonumber(mo), tonumber(d)

    if year < 1 or year > 9999
        or not isValidDate(year, month, day)
        or hour > 23 or minute > 59 or second > 59 then
        return nil
    end

    return os.time({
        year = year,
        month = month,
        day = day,
        hour = hour,
        min = minute,
        sec = second,
    })
end

-- Interne weergave-eenheid: nooit grover dan de gekozen eenheid, maar wel
-- fijner als de waarde anders naar 0.0 zou afronden.
local function chooseDisplayUnit(unitIndex, remaining)
    local index = unitIndex
    while index < #UNITS and remaining < UNITS[index].seconds do
        index = index + 1
    end
    return index
end

local function updateResult()
    if not targetTimestamp then
        resultText = STRINGS.hint
        return
    end

    local remaining = targetTimestamp - os.time()
    if remaining <= 0 then
        resultText = STRINGS.passed
        return
    end

    local unit = UNITS[chooseDisplayUnit(selectedUnit, remaining)]
    if unit.seconds == 60 and remaining < 60 then
        resultText = STRINGS.underMinute
        return
    end

    resultText = string.format(STRINGS.remaining, remaining / unit.seconds, unit.key)
end

function onDateSubmit(value)
    inputText = value or ""

    local timestamp = parseTimestamp(inputText)
    if not timestamp then
        resultText = STRINGS.invalid
        render()
        return
    end

    inputText = inputText:match("^%s*(.-)%s*$")
    targetTimestamp = timestamp
    noctalia.state.set("timeuntil_target_timestamp", timestamp)

    updateResult()
    render()
end

function onTimeUnitChange(index, _text)
    if type(index) ~= "number" or not UNITS[index] then
        return
    end

    selectedUnit = index
    noctalia.state.set("timeuntil_unit", UNITS[index].key)

    updateResult()
    render()
end

function onOpen(_context)
    local stateTimestamp = noctalia.state.get("timeuntil_target_timestamp")

    -- Deze sleutels komen overeen met de settings in plugin.toml.
    if type(stateTimestamp) == "number" then
        targetTimestamp = stateTimestamp
        inputText = os.date("%Y-%m-%d %H:%M", stateTimestamp)
    else
        inputText = noctalia.getConfig("timeuntil_target_date") or ""
        targetTimestamp = parseTimestamp(inputText)
    end

    local savedUnit = noctalia.state.get("timeuntil_unit")
    if savedUnit == nil or savedUnit == "" then
        savedUnit = noctalia.getConfig("timeuntil_time_units")
    end
    selectedUnit = UNIT_INDEX[savedUnit] or DEFAULT_UNIT

    updateResult()
    render()
end