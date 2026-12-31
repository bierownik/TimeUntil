--!nonstrict

local STRINGS = {
    units = {
        minutes = noctalia.tr("settings.time_units.minutes"),
        hours   = noctalia.tr("settings.time_units.hours"),
        days    = noctalia.tr("settings.time_units.days"),
    },
    setDate     = noctalia.tr("setadate"),
    timereached = noctalia.tr("timereached"),
    afterDefault = noctalia.tr("settings.after.default"),
}

local UNITS = {
    minutes = { seconds = 60, refreshMs = 15000 },
    hours   = { seconds = 3600, refreshMs = 60000 },
    days    = { seconds = 86400, refreshMs = 60000 },
}

local UNIT_ORDER = { "minutes", "hours", "days" }

local DEFAULT_UNIT = "days"

local MONTH_LENGTHS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function getConfig(key)
    local value = noctalia.getConfig(key)
    if value == nil or value == "" then
        return nil
    end
    return value
end

local function getStateOrConfig(stateKey, configKey)
    local value = noctalia.state.get(stateKey)
    if value == nil or value == "" then
        value = getConfig(configKey)
    end
    return value
end

local function isLeapYear(year)
    return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
end

local function daysInMonth(year, month)
    if month == 2 and isLeapYear(year) then
        return 29
    end
    return MONTH_LENGTHS[month]
end

-- Converts "YYYY-MM-DD[T| ]HH:MM[:SS]" to wall-clock seconds.
local function parseDate(text)
    if not text then
        return nil
    end

    local normalized = text:match("^%s*(.-)%s*$")
    if not normalized or normalized == "" then
        return nil
    end
    normalized = (normalized:gsub("T", " "))

    local y, mo, d, h, mi, sec =
        normalized:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$")

    if not y then
        y, mo, d, h, mi =
            normalized:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$")
        sec = "0"
    end

    if not y then
        y, mo, d =
            normalized:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
        h, mi, sec = "0", "0", "0"
    end

    if not y then
        return nil
    end

    y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
    h, mi, sec = tonumber(h), tonumber(mi), tonumber(sec)

    if y < 1 or y > 9999
        or mo < 1 or mo > 12
        or d < 1 or d > daysInMonth(y, mo)
        or h < 0 or h > 23
        or mi < 0 or mi > 59
        or sec < 0 or sec > 59 then
        return nil
    end

    -- Gregorian calendar date -> serial day number.
    local adjustedYear = y - (mo <= 2 and 1 or 0)
    local era = math.floor(adjustedYear / 400)
    local yearOfEra = adjustedYear - era * 400
    local adjustedMonth = mo + (mo > 2 and -3 or 9)
    local dayOfYear = math.floor((153 * adjustedMonth + 2) / 5) + d - 1
    local dayOfEra = yearOfEra * 365
        + math.floor(yearOfEra / 4)
        - math.floor(yearOfEra / 100)
        + dayOfYear
    local days = era * 146097 + dayOfEra

    return days * 86400 + h * 3600 + mi * 60 + sec
end

local cachedDateText = nil
local cachedTarget = nil

local function getTarget()
    local text = getStateOrConfig(
        "timeuntil_target_date_text",
        "timeuntil_target_date"
    )

    if text ~= cachedDateText then
        cachedDateText = text
        cachedTarget = parseDate(text)
    end

    return cachedTarget
end

local lastRefreshMs = nil

local function setRefresh(unitName)
    local refreshMs = UNITS[unitName].refreshMs
    if refreshMs ~= lastRefreshMs then
        lastRefreshMs = refreshMs
        noctalia.setUpdateInterval(refreshMs)
    end
end

local function chooseDisplayUnit(unitName, remaining)
    local index = #UNIT_ORDER
    for i, name in ipairs(UNIT_ORDER) do
        if name == unitName then
            index = i
            break
        end
    end

    while index > 1 and remaining / UNITS[UNIT_ORDER[index]].seconds < 0.05 do
        index = index - 1
    end

    return UNIT_ORDER[index]
end

function update()
    local requested = getStateOrConfig("timeuntil_unit", "timeuntil_time_units")
    if not UNITS[requested] then
        requested = DEFAULT_UNIT
    end

    local target = getTarget()
    if not target then
        setRefresh(requested)
        return barWidget.setText(STRINGS.setDate)
    end

    local current = parseDate(noctalia.formatTime("%Y-%m-%d %H:%M:%S"))
    if not current then
        setRefresh(requested)
        return barWidget.setText(STRINGS.setDate)
    end

    local remaining = target - current
    if remaining <= 0 then
        setRefresh(requested)
        return barWidget.setText(STRINGS.timereached)
    end

    local displayUnit = chooseDisplayUnit(requested, remaining)
    setRefresh(displayUnit)

    local timeLeft = string.format("%.1f", remaining / UNITS[displayUnit].seconds)
    local text = `{timeLeft} {STRINGS.units[displayUnit]}`

    local afterText = getConfig("timeuntil_after")
    if not afterText or not afterText:match("%S") then
        afterText = STRINGS.afterDefault
    end

    return barWidget.setText(text .. " " .. afterText)
end