-- uvv：今日、近三天及历史累计输入统计；首选多行，次选单行。
-- 统计口径参考 amzxyz/rime-wanxiang 的 input_statistics.lua（CC BY 4.0）：
-- https://github.com/amzxyz/rime-wanxiang/blob/fd18632ccd29d2356731aa7070169f08666f1c20/lua/wanxiang/input_statistics.lua
-- 2026-12-17 LIPiston 为猞猁拼音独立实现，采用按方案分日存储和 Shell 风格输出。
local M = {}
local databases = {}
local fields = { "characters", "commits", "speed_characters", "milliseconds", "peak" }
local text_types = {
    phrase = true, sentence = true, user_phrase = true,
    table = true, user_table = true, completion = true, reverse_lookup = true,
}
local COMMIT_PROPERTY = "lince_stats_commit"
local AVERAGE_GAP = 5000
local PEAK_GAP = 1000
local PEAK_WINDOW = 10000
local MINIMUM_AVERAGE = 15000

local function now_ms()
    return rime_api.get_time_ms and rime_api.get_time_ms() or os.time() * 1000
end

local function day_id()
    return os.date("%Y%m%d")
end

local function empty_stats()
    return { characters = 0, commits = 0, speed_characters = 0, milliseconds = 0, peak = 0 }
end

local function parse_stats(value)
    local data = empty_stats()
    if value then
        local values = { value:match("^(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)$") }
        if #values ~= #fields then return nil end
        for i, field in ipairs(fields) do
            local number = tonumber(values[i])
            if not number or number < 0 or number > 9007199254740991 then return nil end
            data[field] = number
        end
    end
    return data
end

local function read_stats(env, day)
    local db = env.store.db
    if not db then return nil end
    if not db:loaded() and not db:open() then return nil end
    return parse_stats(db:fetch(env.prefix .. day))
end

local function merge_stats(total, data)
    for _, field in ipairs(fields) do
        if field == "peak" then
            total.peak = math.max(total.peak, data.peak)
        else
            total[field] = total[field] + data[field]
        end
    end
end

local function write_stats(env, day, data)
    local values = {}
    for i, field in ipairs(fields) do
        values[i] = string.format("%.0f", data[field])
    end
    return env.store.db:update(env.prefix .. day, table.concat(values, "\t"))
end

local function chinese_length(text)
    local count = 0
    for _, code in utf8.codes(text) do
        if (code >= 0x4E00 and code <= 0x9FFF)
            or (code >= 0x3400 and code <= 0x4DBF)
            or (code >= 0xF900 and code <= 0xFAFF)
            or (code >= 0x20000 and code <= 0x2EE5F)
            or (code >= 0x2F800 and code <= 0x2FA1F)
            or (code >= 0x30000 and code <= 0x3347F) then
            count = count + 1
        end
    end
    return count
end

local function candidate_type(context)
    local candidate = context:get_selected_candidate()
    if not candidate then return nil end
    local genuine = candidate:get_genuine()
    return genuine and genuine.type or candidate.type
end

local function reset_samples(env)
    env.average, env.peak = nil, nil
end

local function sample(previous, day, timestamp, gap)
    if not previous or previous.day ~= day or timestamp < previous.last_activity
        or timestamp - previous.last_activity > gap then
        return { day = day, started = timestamp, last_activity = timestamp,
            characters = 0, saved_characters = 0, saved_ms = 0 }
    end
    previous.last_activity = timestamp
    return previous
end

local function activity(env, day, timestamp)
    env.average = sample(env.average, day, timestamp, AVERAGE_GAP)
    env.peak = sample(env.peak, day, timestamp, PEAK_GAP)
end

local function observe(context, env)
    local input = context.input
    if input == env.last_input then return end
    env.last_input = input
    if input == "" then
        if not env.committing then reset_samples(env) end
        env.committing = false
        return
    end
    env.committing = false
    if input == env.trigger or not text_types[candidate_type(context)] then
        reset_samples(env)
        return
    end
    activity(env, day_id(), now_ms())
end

local function record(context, env, text)
    env.committing = true
    local kind = candidate_type(context)
    if not text_types[kind] then
        reset_samples(env)
        return
    end
    local characters = chinese_length(text)
    if characters == 0 then
        reset_samples(env)
        return
    end
    local day, timestamp = day_id(), now_ms()
    local data = read_stats(env, day)
    if not data then
        reset_samples(env)
        return
    end
    data.characters = data.characters + characters
    data.commits = data.commits + 1

    -- 自定义长短语仍计字数和上屏次数，不用它们推高打字速度。
    if kind ~= "user_table" and characters <= 10 and context.input ~= "" then
        activity(env, day, timestamp)
        local average = env.average
        average.characters = average.characters + characters
        local elapsed = timestamp - average.started
        if elapsed >= 1000 and average.characters >= 2 then
            data.speed_characters = data.speed_characters
                + average.characters - average.saved_characters
            data.milliseconds = data.milliseconds + elapsed - average.saved_ms
            average.saved_characters, average.saved_ms = average.characters, elapsed
        end
        local peak = env.peak
        peak.characters = peak.characters + characters
        local peak_elapsed = timestamp - peak.started
        if peak_elapsed >= PEAK_WINDOW then
            local speed = math.floor(peak.characters * 60000 / peak_elapsed + 0.5)
            if speed <= 350 then data.peak = math.max(data.peak, speed) end
            env.peak = nil
        end
    else
        reset_samples(env)
    end
    if not write_stats(env, day, data) then reset_samples(env) end
end

local function row(label, data)
    local average = data.milliseconds >= MINIMUM_AVERAGE
        and tostring(math.floor(data.speed_characters * 60000 / data.milliseconds + 0.5)) or "--"
    local peak = data.peak > 0 and tostring(data.peak) or "--"
    return string.format("%s\n  字数 %.0f · 上屏 %.0f\n  均速 %s · 峰速 %s",
        label, data.characters, data.commits, average, peak)
end

local function report(env)
    local today = read_stats(env, day_id())
    if not today then return nil end
    local recent, total = empty_stats(), empty_stats()
    -- 用本地正午和日历减日取日期，避免夏令时的 23/25 小时日影响范围。
    local date = os.date("*t")
    for offset = 0, 2 do
        local timestamp = os.time({ year = date.year, month = date.month,
            day = date.day - offset, hour = 12 })
        local data = offset == 0 and today or read_stats(env, os.date("%Y%m%d", timestamp))
        if not data then return nil end
        merge_stats(recent, data)
    end
    local records = env.store.db:query(env.prefix)
    if not records then return nil end
    for key, value in records:iter() do
        -- query 定位到起始键；显式检查前缀，避免累计其他方案的数据。
        if key:sub(1, #env.prefix) ~= env.prefix then break end
        if key:sub(#env.prefix + 1):match("^%d%d%d%d%d%d%d%d$") then
            local data = parse_stats(value)
            if not data then return nil end
            merge_stats(total, data)
        end
    end
    return "🐾 lince › stats\n" .. row("today", today) .. "\n"
        .. row("3days", recent) .. "\n" .. row("total", total)
end

function M.init(env)
    local config = env.engine.schema.config
    env.trigger = config:get_string("input_statistics/trigger") or "uvv"
    env.prefix = "v1/" .. env.engine.schema.schema_id .. "/"
    local name = "lince_stats"
    if not databases[name] then
        databases[name] = { db = LevelDb(name), users = 0 }
    end
    env.store = databases[name]
    env.store.users = env.store.users + 1
    env.last_input = ""
    local context = env.engine.context
    env.update_connection = context.update_notifier:connect(function(ctx) observe(ctx, env) end)
    env.commit_connection = context.commit_notifier:connect(function(ctx)
        record(ctx, env, ctx:get_commit_text())
    end)
    -- Engine:commit_text 不触发 Context 的 commit_notifier；以词定字显式通知。
    env.direct_connection = context.property_update_notifier:connect(function(ctx, property)
        if property == COMMIT_PROPERTY then
            local text = ctx:get_property(property)
            if text ~= "" then
                record(ctx, env, text)
                ctx:set_property(property, "")
            end
        end
    end)
end

function M.func(input, seg, env)
    if input ~= env.trigger or seg.start ~= 0 or env.engine.context.input ~= input then return end
    local text = report(env)
    -- 参考万象：在换行前加 U+200B 零宽空格，缓解 Electron 将行尾字符移到末尾的问题。
    -- 仅处理多行候选，单行候选继续使用不含零宽字符的原始报表。
    local multiline = text and text:gsub("\n", "\226\128\139\n")
    local candidate = Candidate("lince_stats", seg.start, seg._end,
        multiline or "统计存储不可用", text and "多行面板 · 字/分钟" or "输入统计")
    candidate.quality = 100
    yield(candidate)
    if text then
        -- 同一次按键内的多次 commit_text 会被 Rime 合并，不能用来逐行上屏。
        -- 提供不含硬换行的完整统计，避开部分 Electron 输入框的多行提交错位。
        local inline = text:gsub("\n  ", " · "):gsub("\n", " | ")
        candidate = Candidate("lince_stats", seg.start, seg._end,
            inline, "单行完整统计 · 字/分钟")
        candidate.quality = 99
        yield(candidate)
    end
end

function M.fini(env)
    env.update_connection:disconnect()
    env.commit_connection:disconnect()
    env.direct_connection:disconnect()
    env.store.users = env.store.users - 1
    if env.store.users == 0 then
        if env.store.db then env.store.db:close() end
        databases.lince_stats = nil
    end
end

return M
