--!nonstrict

local SECONDS = {
    minutes = 60,
    hours = 3600,
    days = 86400,
}

local REFRESH_MS = {
    minutes = 15000,
    hours = 60000,
    days = 60000,
}

local DEFAULT_UNIT = "days"

local UNIT_LABELS = {
    minutes = noctalia.tr("settings.time_units.minutes"),
    hours = noctalia.tr("settings.time_units.hours"),
    days = noctalia.tr("settings.time_units.days"),
}

local function getConfig(key)
    local value = noctalia.getConfig(key)
    if value == nil or value == "" then
        return nil
    end
    return value
end

local function isLeapYear(year)
    return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
end

local function daysInMonth(year, month)
    local lengths = {
        31, isLeapYear(year) and 29 or 28, 31, 30, 31, 30,
        31, 31, 30, 31, 30, 31,
    }
    return lengths[month]
end

-- Converts "YYYY-MM-DD" or "YYYY-MM-DD HH:MM[:SS]" to wall-clock seconds.
local function parseDate(text)
    if not text then
        return nil
    end

    local y, mo, d, h, mi, sec =
        string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$")

    if not y then
        y, mo, d, h, mi =
            string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$")
        sec = "0"
    end

    if not y then
        y, mo, d =
            string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
        h, mi, sec = "0", "0", "0"
    end

    if not y then
        return nil
    end

    y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
    h, mi, sec = tonumber(h), tonumber(mi), tonumber(sec)

    if mo < 1 or mo > 12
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
    local text = noctalia.state.get("timeuntil_target_date_text")
        or getConfig("timeuntil_target_date")

    if text ~= cachedDateText then
        cachedDateText = text
        cachedTarget = parseDate(text)
    end

    return cachedTarget
end

function update()
    local unit = noctalia.state.get("timeuntil_unit")
        or getConfig("timeuntil_time_units")

    if not SECONDS[unit] then
        unit = DEFAULT_UNIT
    end

    noctalia.setUpdateInterval(REFRESH_MS[unit])

    local target = getTarget()
    if not target then
        return barWidget.setText(noctalia.tr("set.a.date"))
    end

    local currentText = noctalia.formatTime("%Y-%m-%d %H:%M:%S")
    local current = parseDate(currentText)
    if not current then
        return barWidget.setText(noctalia.tr("set.a.date"))
    end

    local remaining = target - current
    if remaining <= 0 then
        return barWidget.setText(noctalia.tr("time.reached"))
    end

    local TimeLeft = string.format("%.1f", remaining / SECONDS[unit])
    local TimeUnit = UNIT_LABELS[unit]
    local text = `{TimeLeft} {TimeUnit}`

    local afterText = getConfig("timeuntil_after")
    if not afterText or not afterText:find("%S") then
        afterText = noctalia.tr("settings.after.default")
    end

    return barWidget.setText(text .. " " .. afterText)
end