-- uvv：今日和近三天、近30天总计和热力图两条候选；仅保留最近30个自然日的汇总数值。
-- 统计口径参考 amzxyz/rime-wanxiang 的 input_statistics.lua（CC BY 4.0）：
-- https://github.com/amzxyz/rime-wanxiang/blob/fd18632ccd29d2356731aa7070169f08666f1c20/lua/wanxiang/input_statistics.lua
-- 2026-12-17 LIPiston 为猞猁拼音独立实现，采用按方案分日存储和短行树状输出。
local M = {}
local databases = {}
local fields = { "characters", "commits", "speed_characters", "milliseconds", "peak", "input_milliseconds" }
local text_types = {
    phrase = true, sentence = true, user_phrase = true,
    table = true, user_table = true, completion = true, reverse_lookup = true,
}
local COMMIT_PROPERTY = "lince_stats_commit"
local AVERAGE_GAP = 5000
local PEAK_GAP = 3000
local PEAK_WINDOW = 10000
local MINIMUM_AVERAGE = 15000
local COUNT_UNITS = { "", "k", "m", "b", "t" }
local RETENTION_DAYS = 30
local SNAPSHOT_NAME = "lince_stats.txt"
local DEVICE_KEY = "_lince/device"
local prepare_store

local function valid_device(device)
    return device and device:match("^[%w_-]+$") ~= nil
end

local function record_key(key, device)
    local schema, day = key:match("^v1/([^/%s]+)/(%d%d%d%d%d%d%d%d)$")
    if schema then return device, schema, day end
    local origin
    origin, schema, day = key:match("^v2/([%w_-]+)/([^/%s]+)/(%d%d%d%d%d%d%d%d)$")
    return origin, schema, day
end

local function now_ms()
    return rime_api.get_time_ms and rime_api.get_time_ms() or os.time() * 1000
end

local function day_id()
    return os.date("%Y%m%d")
end

local function calendar_day(date, offset)
    -- 用本地正午和日历减日取日期，避免夏令时的 23/25 小时日影响范围。
    return os.date("%Y%m%d", os.time({ year = date.year, month = date.month,
        day = date.day - offset, hour = 12 }))
end

local function prune_records(store)
    local today = day_id()
    if store.retained_day == today then return true end
    local cutoff = calendar_day(os.date("*t"), RETENTION_DAYS - 1)
    local records = store.db:query("v")
    if not records then return false end
    local expired = {}
    for key in records:iter() do
        if key:sub(1, 1) ~= "v" then break end
        local _, _, day = record_key(key, store.device)
        if day and day < cutoff then expired[#expired + 1] = key end
    end
    -- 遍历完再删除，清理所有方案的旧记录；每个数据库每天只清理一次。
    for _, key in ipairs(expired) do
        if not store.db:erase(key) then return false end
    end
    store.retained_day = today
    return true
end

local function empty_stats()
    return { characters = 0, commits = 0, speed_characters = 0, milliseconds = 0,
        peak = 0, input_milliseconds = 0 }
end

local function parse_stats(value)
    local data = empty_stats()
    if value then
        local values = { value:match("^(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)$") }
        if #values == 0 then
            values = { value:match("^(%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)$") }
            if #values ~= 5 then return nil end
            -- 历史测速样本无法还原完整输入时长；旧记录从零开始补记新时长。
            values[6] = "0"
        end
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
    if not prepare_store(env.store) then return nil end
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

local function pack_stats(data)
    local values = {}
    for i, field in ipairs(fields) do
        values[i] = string.format("%.0f", data[field])
    end
    return table.concat(values, "\t")
end

local function write_stats(env, day, data)
    return env.store.db:update(env.prefix .. day, pack_stats(data))
end

local function merge_record(store, device, schema, day, data)
    local key = "v2/" .. device .. "/" .. schema .. "/" .. day
    local previous = store.db:fetch(key)
    local current = parse_stats(previous)
    if not current then return false end
    -- 每台设备的计数只增不减：取逐字段最大值，重复同步及中断重试均不重复累计。
    for _, field in ipairs(fields) do current[field] = math.max(current[field], data[field]) end
    local value = pack_stats(current)
    return value == previous or store.db:update(key, value)
end

local function import_snapshot(store, path, source)
    local file = io.open(path, "r")
    if not file then return true end -- 对端快照可能尚未传输完成，下一次同步重试。
    local text = file:read("*a")
    file:close()
    if not text or text:sub(-1) ~= "\n" then return false end
    local version = text:match("^# lince input statistics v([12])\r?\n")
    if not version then return false end
    local rows = {}
    local cutoff, today = calendar_day(os.date("*t"), RETENTION_DAYS - 1), day_id()
    for line in text:gmatch("[^\r\n]+") do
        if line:sub(1, 1) ~= "#" then
            local key, value = line:match("^([^\t]+)\t(.+)$")
            if not key or key:sub(1, 2) ~= "v" .. version then return false end
            local device, schema, day = record_key(key, source)
            if not valid_device(device) or not day then return false end
            if day >= cutoff and day <= today then
                local data = parse_stats(value)
                if not data then return false end
                rows[#rows + 1] = { device, schema, day, data }
            end
        end
    end
    -- 整份文件通过校验后再写入；不从半份快照恢复部分数值。
    for _, row in ipairs(rows) do
        if not merge_record(store, table.unpack(row)) then return false end
    end
    return true
end

prepare_store = function(store)
    local db = store.db
    if not db or (not db:loaded() and not db:open()) then return false end
    if store.restored then return prune_records(store) end
    local device = rime_api.get_user_id()
    if not valid_device(device) then return false end
    store.device = device
    local previous_device = db:fetch(DEVICE_KEY)
    local legacy_device = previous_device or device
    if not valid_device(legacy_device) then return false end
    if not prune_records(store) then return false end
    -- 旧版 v1 记录仅在首次升级时绑定来源设备；v2 把来源直接写入键，复制目录也不会重复计数。
    if not previous_device and not db:update(DEVICE_KEY, device) then return false end
    local legacy = db:query("v1/")
    if not legacy then return false end
    local migrated = {}
    for key, value in legacy:iter() do
        if key:sub(1, 3) ~= "v1/" then break end
        local _, schema, day = record_key(key, legacy_device)
        if day then
            local data = parse_stats(value)
            if data then
                if not merge_record(store, legacy_device, schema, day, data) then return false end
                migrated[#migrated + 1] = key
            elseif day <= day_id() then return false end
        end
    end
    for _, key in ipairs(migrated) do if not db:erase(key) then return false end end
    -- 唯一参与 Rime 原生词典同步的记录：交换设备 ID，避免 Lua 依赖目录扫描或 shell。
    if not db:update("device/" .. device .. " \tlince_stats", "c=1 d=0 t=0") then return false end
    if not import_snapshot(store, rime_api.get_user_data_dir() .. "/" .. SNAPSHOT_NAME,
        legacy_device) then return false end
    local records = db:query("device/")
    if not records then return false end
    for key in records:iter() do
        if key:sub(1, 7) ~= "device/" then break end
        local source = key:match("^device/([%w_-]+) \tlince_stats$")
        if source and not import_snapshot(store,
            rime_api.get_sync_dir() .. "/" .. source .. "/" .. SNAPSHOT_NAME, source) then
            return false
        end
    end
    store.restored = true
    return true
end

local function daily_totals(env)
    if not prepare_store(env.store) then return nil end
    local records, days = env.store.db:query("v"), {}
    if not records then return nil end
    local cutoff, today = calendar_day(os.date("*t"), RETENTION_DAYS - 1), day_id()
    for key, value in records:iter() do
        if key:sub(1, 1) ~= "v" then break end
        local device, schema, day = record_key(key, env.store.device)
        if device and schema == env.engine.schema.schema_id and day >= cutoff and day <= today then
            local data = parse_stats(value)
            if not data then return nil end
            days[day] = days[day] or empty_stats()
            merge_stats(days[day], data)
        end
    end
    return days
end

local function export_snapshot(store)
    local db = store.db
    if not prepare_store(store) then return false end
    local records = db:query("v")
    if not records then return false end
    local lines = { "# lince input statistics v2",
        "# key\tcharacters\tcommits\tspeed_characters\tmilliseconds\tpeak\tinput_milliseconds" }
    local today = day_id()
    for key, value in records:iter() do
        if key:sub(1, 1) ~= "v" then break end
        local device, schema, day = record_key(key, store.device)
        if device and day <= today then
            local data = parse_stats(value)
            -- 不用残缺或损坏的导出覆盖上一次完整备份。
            if not data then return false end
            lines[#lines + 1] = "v2/" .. device .. "/" .. schema .. "/" .. day
                .. "\t" .. pack_stats(data)
        end
    end
    local path = rime_api.get_user_data_dir() .. "/" .. SNAPSHOT_NAME
    local temporary = path .. ".tmp"
    local file = io.open(temporary, "w")
    if not file then return false end
    local written = file:write(table.concat(lines, "\n") .. "\n")
    local closed = file:close()
    if not written or not closed then os.remove(temporary); return false end
    if os.rename(temporary, path) then return true end
    -- Windows 的 rename 不覆盖已有文件；保留旧文件，替换失败时回滚。
    local backup = path .. ".bak"
    if not os.rename(path, backup) then os.remove(temporary); return false end
    if not os.rename(temporary, path) then
        os.rename(backup, path)
        os.remove(temporary)
        return false
    end
    os.remove(backup)
    return true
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
    env.average, env.peak, env.duration = nil, nil, nil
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
    local duration = env.duration
    if not duration or duration.day ~= day or timestamp < duration.last_activity then
        duration = { day = day, milliseconds = 0, last_activity = timestamp }
        env.duration = duration
    end
    local gap = timestamp - duration.last_activity
    if gap <= AVERAGE_GAP then
        duration.milliseconds = duration.milliseconds + gap
    end
    duration.last_activity = timestamp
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

    -- 时长独立于测速门槛；每次上屏随原有汇总一起保存，不逐键写库。
    if context.input ~= "" then
        activity(env, day, timestamp)
        data.input_milliseconds = data.input_milliseconds + env.duration.milliseconds
        env.duration.milliseconds = 0
    end

    -- 自定义长短语仍计字数、上屏次数和输入时长，不用它们推高打字速度。
    if kind ~= "user_table" and characters <= 10 and context.input ~= "" then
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
        env.average, env.peak = nil, nil
        if context.input == "" then env.duration = nil end
    end
    if not write_stats(env, day, data) then reset_samples(env) end
end

local function format_duration(milliseconds)
    local seconds = math.floor(milliseconds / 1000)
    local hours = math.floor(seconds / 3600)
    if hours >= 24 then
        return string.format("%.0f天%02d:%02d:%02d", math.floor(hours / 24),
            hours % 24, math.floor(seconds / 60) % 60, seconds % 60)
    end
    return string.format("%02d:%02d:%02d", hours, math.floor(seconds / 60) % 60, seconds % 60)
end

local function format_count(value)
    local unit = 1
    while value >= 1000 and unit < #COUNT_UNITS do
        value, unit = value / 1000, unit + 1
    end
    if unit == 1 then return string.format("%.0f", value) end
    value = math.floor(value * 10 + 0.5) / 10
    -- 舍入后满千时进位，避免出现 1000.0k 这样的结果。
    if value >= 1000 and unit < #COUNT_UNITS then
        value, unit = value / 1000, unit + 1
    end
    return string.format("%.1f%s", value, COUNT_UNITS[unit])
end

local function row(label, data)
    local average = data.milliseconds >= MINIMUM_AVERAGE
        and format_count(math.floor(data.speed_characters * 60000 / data.milliseconds + 0.5)) or "--"
    local peak = data.peak > 0 and format_count(data.peak) or "--"
    return label .. "\n"
        .. "├字数 " .. format_count(data.characters) .. "\n"
        .. "├上屏 " .. format_count(data.commits) .. "\n"
        .. "├时长 " .. format_duration(data.input_milliseconds) .. "\n"
        .. "├均速 " .. average .. "\n└峰速 " .. peak
end

local function heatmap(date, days)
    local first = calendar_day(date, RETENTION_DAYS - 1)
    local first_date = os.date("*t", os.time({ year = tonumber(first:sub(1, 4)),
        month = tonumber(first:sub(5, 6)), day = tonumber(first:sub(7, 8)), hour = 12 }))
    local padding = (first_date.wday + 5) % 7 -- 周一至周日。
    local maximum = 0
    for _, data in ipairs(days) do maximum = math.max(maximum, data.characters) end
    local shades = { "░", "▒", "▓", "█" }
    local lines = { "输入热力图", first:sub(5, 6) .. "/" .. first:sub(7, 8)
        .. "—" .. os.date("%m/%d"), "   一二三四五六日" }
    local cells, label = {}, nil
    for slot = 0, math.ceil((padding + RETENTION_DAYS) / 7) * 7 - 1 do
        local index = slot - padding + 1
        if index >= 1 and index <= RETENTION_DAYS then
            local day = calendar_day(date, RETENTION_DAYS - index)
            label = label or day:sub(7, 8)
            local count = days[index].characters
            cells[#cells + 1] = count == 0 and "·"
                or shades[math.min(4, math.ceil(count * 4 / maximum))]
        else
            cells[#cells + 1] = " "
        end
        if slot % 7 == 6 then
            -- 每行至多七格，只标日号，给 QQ 等窄聊天气泡留出余量。
            lines[#lines + 1] = label .. " " .. (table.concat(cells, " "):gsub(" +$", ""))
            cells, label = {}, nil
        end
    end
    lines[#lines + 1] = "· 无输入"
    lines[#lines + 1] = "少 ░▒▓█ 多"
    return table.concat(lines, "\n")
end

local function report(env)
    local date = os.date("*t")
    local totals = daily_totals(env)
    if not totals then return nil end
    local today = totals[calendar_day(date, 0)] or empty_stats()
    local recent, month, days = empty_stats(), empty_stats(), {}
    for offset = 0, RETENTION_DAYS - 1 do
        local data = totals[calendar_day(date, offset)] or empty_stats()
        if offset < 3 then merge_stats(recent, data) end
        merge_stats(month, data)
        days[RETENTION_DAYS - offset] = data
    end
    return "🐾 lince › stats\n" .. row("今日", today) .. "\n\n"
        .. row("近三天", recent),
        "🐾 lince › stats\n" .. row("近30天", month) .. "\n\n" .. heatmap(date, days)
end

function M.init(env)
    local config = env.engine.schema.config
    env.trigger = config:get_string("input_statistics/trigger") or "uvv"
    env.prefix = "v2/" .. rime_api.get_user_id() .. "/" .. env.engine.schema.schema_id .. "/"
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
    local recent, total = report(env)
    for index, text in ipairs({ recent or "统计存储不可用", total }) do
        -- 参考万象：在换行前加 U+200B 零宽空格，缓解 Electron 将行尾字符移到末尾的问题。
        local candidate = Candidate("lince_stats", seg.start, seg._end,
            (text:gsub("\n", "\226\128\139\n")), not recent and "输入统计"
                or index == 1 and "今日 / 近三天 · 时:分:秒 · 字/分钟"
                or "近30天总计 / 热力图")
        candidate.quality = 101 - index
        yield(candidate)
    end
end

function M.fini(env)
    env.update_connection:disconnect()
    env.commit_connection:disconnect()
    env.direct_connection:disconnect()
    env.store.users = env.store.users - 1
    if env.store.users == 0 then
        if env.store.db then
            -- Rime 同步先清理所有会话，再备份用户目录的 .txt 文件。
            -- 独立文本避免 userdb 的词条格式和词频合并规则破坏统计数值。
            if not export_snapshot(env.store) and log then
                log.warning("input_statistics: failed to export " .. SNAPSHOT_NAME)
            end
            -- query 访问器由 Lua GC 释放；先回收已结束的查询，再关闭 LevelDB。
            -- 只在最后一个使用者退出时执行，不进入逐键或上屏统计路径。
            collectgarbage("collect")
            env.store.db:close()
        end
        databases.lince_stats = nil
    end
end

return M
