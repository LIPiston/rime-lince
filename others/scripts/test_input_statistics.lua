-- 在仓库根目录运行：lua others/scripts/test_input_statistics.lua
-- 用确定的时钟验证统计口径；Rime 通知和持久化接口由内存实现替代。
local clock, wall = 0, os.time({ year = 2026, month = 12, day = 17, hour = 12 })
local real_date = os.date
os.date = function(format, timestamp) return real_date(format, timestamp or wall) end
local device_id = "device-a"
rime_api = { get_time_ms = function() return clock end,
    get_user_data_dir = function() return "/test/user" end,
    get_user_id = function() return device_id end,
    get_sync_dir = function() return "/test/user/sync" end }

local files, fail_export, windows_rename = {}, nil, false
local real_open, real_rename, real_remove = io.open, os.rename, os.remove
io.open = function(path, mode)
    if path:sub(1, 11) ~= "/test/user/" then return real_open(path, mode) end
    if mode == "r" then
        if not files[path] then return nil end
        return { read = function() return files[path] end, close = function() return true end }
    end
    assert(mode == "w")
    if fail_export == "open" then return nil end
    local content = ""
    return {
        write = function(self, text)
            if fail_export == "write" then return nil end
            content = content .. text
            return self
        end,
        close = function()
            files[path] = content
            return fail_export ~= "close" and true or nil
        end,
    }
end
os.rename = function(from, to)
    if from:sub(1, 11) ~= "/test/user/" then return real_rename(from, to) end
    if not files[from] or (windows_rename and files[to])
        or (fail_export == "rename" and from:sub(-4) == ".tmp") then return nil end
    files[to], files[from] = files[from], nil
    return true
end
os.remove = function(path)
    if path:sub(1, 11) ~= "/test/user/" then return real_remove(path) end
    files[path] = nil
    return true
end

local stores, fail_open, fail_write, missing_db = {}, false, false, false
local fail_query, fail_erase = false, false
function LevelDb(name)
    if missing_db then return nil end
    stores[name] = stores[name] or { rows = {}, opened = false, closes = 0,
        writes = 0, reads = 0, readers = 0, queries = 0, erases = 0 }
    local store = stores[name]
    return {
        loaded = function() return store.opened end,
        open = function() store.opened = not fail_open; return store.opened end,
        fetch = function(_, key) store.reads = store.reads + 1; return store.rows[key] end,
        query = function(_, prefix)
            store.queries = store.queries + 1
            if fail_query then return nil end
            local keys = {}
            for key in pairs(store.rows) do
                if key >= prefix then keys[#keys + 1] = key end
            end
            table.sort(keys)
            store.readers = store.readers + 1
            return setmetatable({ iter = function()
                local index = 0
                return function()
                    index = index + 1
                    local key = keys[index]
                    if key then return key, store.rows[key] end
                end
            end }, { __gc = function() store.readers = store.readers - 1 end })
        end,
        update = function(_, key, value)
            -- 保持逐次上屏写入断言只计本机每日统计；设备索引单独计数。
            if key:sub(1, #("v2/" .. device_id .. "/")) == "v2/" .. device_id .. "/" then
                store.writes = store.writes + 1
            end
            if fail_write then return false end
            store.rows[key] = value
            return true
        end,
        erase = function(_, key)
            store.erases = store.erases + 1
            if fail_erase then return false end
            store.rows[key] = nil
            return true
        end,
        close = function()
            assert(store.readers == 0, "database closed before query accessors were released")
            store.opened = false; store.closes = store.closes + 1
        end,
    }
end

function Candidate(kind, start, finish, text, comment)
    return { type = kind, start = start, _end = finish, text = text, comment = comment }
end
local emitted, candidates = nil, {}
function yield(candidate)
    emitted = candidate
    candidates[#candidates + 1] = candidate
end

local statistics = dofile("lua/input_statistics.lua")
local function equal(actual, expected)
    assert(actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end
local function contains(text, part)
    assert(text:find(part, 1, true), "missing " .. part .. " in\n" .. text)
end
local function notifier()
    local listeners = {}
    return {
        connect = function(_, callback)
            listeners[callback] = true
            return { disconnect = function() listeners[callback] = nil end }
        end,
        emit = function(_, ...)
            for callback in pairs(listeners) do callback(...) end
        end,
    }
end
local function environment(schema, trigger)
    local context = {
        input = "", properties = {}, update_notifier = notifier(),
        commit_notifier = notifier(), property_update_notifier = notifier(),
    }
    function context:get_selected_candidate() return self.candidate end
    function context:get_commit_text() return self.text end
    function context:get_property(key) return self.properties[key] or "" end
    function context:set_property(key, value)
        if self.properties[key] == value then return end
        self.properties[key] = value
        self.property_update_notifier:emit(self, key)
    end
    local env = { engine = { context = context, schema = {
        schema_id = schema or "lince", config = { get_string = function() return trigger end },
    } } }
    statistics.init(env)
    return env
end
local function input(env, text, kind)
    local context = env.engine.context
    context.input = text
    context.candidate = kind and { get_genuine = function() return { type = kind } end } or nil
    context.update_notifier:emit(context)
end
local function commit(env, text, direct)
    local context = env.engine.context
    context.text = text
    if direct then
        context:set_property("lince_stats_commit", text)
    else
        context.commit_notifier:emit(context)
    end
    input(env, "")
end
local function panel(env, index)
    emitted, candidates = nil, {}
    local context, saved = env.engine.context, env.engine.context.input
    context.input = env.trigger
    statistics.func(env.trigger, { start = 0, _end = #env.trigger }, env)
    context.input = saved
    assert(emitted, "missing report")
    -- 数值用例按可见文本核对；候选原文中的零宽保护在兼容性用例中单独检查。
    return (candidates[index or 1].text:gsub("\226\128\139", ""))
end
local function seed(env, day, values)
    stores.lince_stats.rows[env.prefix .. day] = table.concat(values, "\t")
end
local function expect_stats(env, label, characters, commits, average, peak, duration)
    local active, values = false, {}
    for line in panel(env, label == "近30天" and 2 or 1):gmatch("[^\n]+") do
        if line == label then
            active = true
        elseif line == "今日" or line == "近三天" or line == "近30天" then
            active = false
        elseif active then
            local branch = line:sub(1, #"├")
            if branch == "├" or branch == "└" then
                local name, value = line:sub(#branch + 1):match("^(%S+) (%S+)$")
                if name then values[name] = value end
            end
        end
    end
    assert(next(values), "missing section " .. label)
    for name, expected in pairs({ ["字数"] = characters, ["上屏"] = commits,
        ["均速"] = average, ["峰速"] = peak, ["时长"] = duration }) do
        equal(values[name], tostring(expected))
    end
end
local function saved_values(env, day)
    local values = {}
    for value in stores.lince_stats.rows[env.prefix .. (day or "20261217")]:gmatch("[^\t]+") do
        values[#values + 1] = tonumber(value)
    end
    return values
end
local function finish(env) statistics.fini(env) end
local passed = 0
local function test(name, body)
    stores, clock = {}, 0
    device_id = "device-a"
    files, fail_export, windows_rename = {}, nil, false
    fail_open, fail_write, missing_db = false, false, false
    fail_query, fail_erase = false, false
    wall = os.time({ year = 2026, month = 12, day = 17, hour = 12 })
    body()
    passed = passed + 1
    print("ok " .. passed .. " - " .. name)
end

test("empty panel, exact trigger and custom trigger", function()
    local env = environment()
    expect_stats(env, "今日", 0, 0, "--", "--", "00:00:00")
    expect_stats(env, "近三天", 0, 0)
    expect_stats(env, "近30天", 0, 0)
    equal(panel(env):find("累计", 1, true), nil)
    input(env, "uv", "phrase")
    emitted = nil
    statistics.func("uv", { start = 0, _end = 2 }, env)
    equal(emitted, nil)
    input(env, "uvv", "lince_stats")
    statistics.func("uvv", { start = 1, _end = 3 }, env)
    equal(emitted, nil)
    finish(env)
    env = environment("custom", "ustats")
    contains(panel(env), "lince › stats")
    finish(env)
end)

test("two multiline candidates split recent and total reports and guard line endings", function()
    local env = environment("double_pinyin", "ustats")
    seed(env, "20261217", { 28, 1, 0, 0, 0 })
    seed(env, "20261216", { 60, 20, 60, 30000, 140 })
    seed(env, "20261214", { 30, 15, 30, 30000, 160 })
    local multiline = panel(env)
    equal(#candidates, 2)
    local protected = candidates[1].text
    local visible, guards = protected:gsub("\226\128\139\n", "\n")
    equal(guards, 13)
    equal(visible, multiline)
    equal(protected:gsub("\226\128\139\n", ""):find("\n", 1, true), nil)
    equal(candidates[1].type, "lince_stats")
    equal(candidates[1].start, 0)
    equal(candidates[1]._end, #env.trigger)
    equal(multiline, "🐾 lince › stats\n今日\n├字数 28\n├上屏 1"
        .. "\n├时长 00:00:00\n├均速 --\n└峰速 --"
        .. "\n\n近三天\n├字数 88\n├上屏 21"
        .. "\n├时长 00:00:00\n├均速 120\n└峰速 140")
    equal(multiline:find("近30天", 1, true), nil)
    local total = panel(env, 2)
    contains(total, "近30天\n├字数 118\n├上屏 36"
        .. "\n├时长 00:00:00\n├均速 90\n└峰速 160\n\n输入热力图")
    equal(total:find("今日", 1, true), nil)
    equal(total:find("近三天", 1, true), nil)
    equal(candidates[2].text:gsub("\226\128\139\n", ""):find("\n", 1, true), nil)
    assert(candidates[1].quality > candidates[2].quality)
    input(env, env.trigger, "lince_stats"); commit(env, protected)
    equal(panel(env), multiline)
    seed(env, "20261217", { "corrupt" })
    equal(panel(env), "统计存储不可用")
    equal(#candidates, 1)
    finish(env)
end)

test("Han counting, function exclusion and repeated direct commits", function()
    local env = environment()
    for _, kind in ipairs({ "phrase", "sentence", "user_phrase", "table", "user_table",
        "completion", "reverse_lookup" }) do
        input(env, "abc", kind)
        commit(env, "你好A𠀀，")
    end
    for _, kind in ipairs({ "lince_stats", "help", "date", "", "punct", "number" }) do
        input(env, "abc", kind)
        commit(env, "二零二六")
    end
    input(env, "abc", "phrase"); commit(env, "English, 123!")
    for _ = 1, 2 do
        input(env, "ni", "phrase"); commit(env, "你", true)
        equal(env.engine.context:get_property("lince_stats_commit"), "")
    end
    expect_stats(env, "今日", 23, 9)
    finish(env)
end)

test("continuous speed, 15 second minimum, peak and report exclusion", function()
    local env = environment()
    for i = 1, 31 do
        input(env, "ni", "phrase")
        clock = i * 500
        commit(env, "你")
        if i == 29 then expect_stats(env, "今日", nil, nil, "--", 120) end
    end
    local text = panel(env)
    expect_stats(env, "今日", 31, 31, 120, 120, "00:00:15")
    input(env, "uvv", "lince_stats"); commit(env, text)
    equal(panel(env), text)
    finish(env)
end)

test("compact counts round once, promote units and preserve exact stored values", function()
    local env = environment()
    for _, case in ipairs({ { 999, "999" }, { 1000, "1.0k" }, { 1100, "1.1k" },
        { 999949, "999.9k" }, { 999950, "1.0m" }, { 1000000, "1.0m" },
        { 1250000000, "1.3b" }, { 2000000000000, "2.0t" } }) do
        seed(env, "20261217", { case[1], case[1], 0, 0, 0, 0 })
        expect_stats(env, "今日", case[2], case[2])
        equal(saved_values(env)[1], case[1])
    end
    seed(env, "20261217", { 1100, 1000, 0, 0, 0, 0 })
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    equal(saved_values(env)[1], 1101)
    equal(saved_values(env)[2], 1001)
    expect_stats(env, "今日", "1.1k", "1.0k")
    -- 单项短行在大数值下也不因并排指标变宽，零宽保护不算显示宽度。
    for index = 1, 2 do
        for line in panel(env, index):gmatch("[^\n]+") do
            local width = 0
            for _, code in utf8.codes(line) do width = width + (code > 127 and 2 or 1) end
            assert(width <= 24, "wide statistics row: " .. line)
        end
    end
    finish(env)
end)

test("duration uses input events, excludes idle gaps and writes only on commit", function()
    local env = environment()
    input(env, "n", "phrase")
    for i = 1, 2000 do clock = i; input(env, "n" .. i, "phrase") end
    equal(stores.lince_stats.reads, 0)
    equal(stores.lince_stats.writes, 0)
    clock = 2500; commit(env, "你")
    equal(stores.lince_stats.writes, 1)
    equal(saved_values(env)[6], 2500)
    expect_stats(env, "今日", nil, nil, "--", "--", "00:00:02")
    clock = 4000; input(env, "hao", "phrase")
    clock = 5000; commit(env, "好")
    equal(saved_values(env)[6], 5000)
    clock = 65000; input(env, "ni", "phrase")
    clock = 66000; commit(env, "你")
    equal(saved_values(env)[6], 6000)
    clock = 67000; input(env, "ni", "phrase")
    clock = 68000; input(env, "") -- 取消的这段输入不提交计时。
    clock = 69000; input(env, "long", "user_table")
    clock = 71000; commit(env, "自定义短语")
    equal(saved_values(env)[6], 8000)
    clock = 72000; input(env, "long", "phrase")
    clock = 73000; commit(env, string.rep("长", 11))
    equal(saved_values(env)[6], 10000)
    clock = 74000; input(env, "date", "date")
    clock = 75000; commit(env, "二零二六")
    clock = 76000; input(env, "english", "phrase")
    clock = 77000; commit(env, "English")
    equal(saved_values(env)[6], 10000)
    clock = 78000; input(env, "ni", "phrase")
    clock = 79000; commit(env, "你", true)
    equal(saved_values(env)[6], 11000)
    clock = 80000; input(env, "ni", "phrase")
    clock = 1; commit(env, "你")
    equal(saved_values(env)[6], 11000)
    local text = panel(env)
    input(env, "uvv", "lince_stats"); clock = 90000; commit(env, text)
    equal(saved_values(env)[6], 11000)
    finish(env)
    env = environment()
    expect_stats(env, "今日", nil, nil, nil, nil, "00:00:11")
    finish(env)
end)

test("duration migrates old records and aggregates by day and schema", function()
    local env, other = environment(), environment("other")
    seed(env, "20261217", { 20, 10, 20, 20000, 90 })
    seed(env, "20261216", { 60, 20, 60, 30000, 140, 3600500 })
    seed(env, "20261214", { 30, 15, 30, 30000, 160, 86400000 })
    seed(other, "20261217", { 999, 999, 0, 0, 0, 99999999 })
    expect_stats(env, "今日", 20, 10, 60, 90, "00:00:00")
    expect_stats(env, "近三天", 80, 30, 96, 140, "01:00:00")
    expect_stats(env, "近30天", 110, 45, 83, 160, "1天01:00:00")
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    equal(saved_values(env)[6], 500)
    equal(saved_values(env)[1], 21)
    equal(saved_values(env)[5], 90)
    finish(env); finish(other)
end)

test("duration handles the idle threshold and starts a new sample at midnight", function()
    local env = environment()
    input(env, "ni", "phrase"); clock = 5000; commit(env, "你")
    equal(saved_values(env)[6], 5000)
    clock = 10001; input(env, "hao", "phrase")
    clock = 11001; commit(env, "好")
    equal(saved_values(env)[6], 6000)
    wall = os.time({ year = 2026, month = 12, day = 18, hour = 0 })
    clock = 12001; input(env, "shi", "phrase")
    clock = 12501; commit(env, "是")
    equal(saved_values(env, "20261217")[6], 6000)
    equal(saved_values(env, "20261218")[6], 500)
    expect_stats(env, "今日", 1, 1, "--", "--", "00:00:00")
    expect_stats(env, "近三天", 3, 3, nil, nil, "00:00:06")
    finish(env)
end)

test("idle time, cancellation, long phrases and clock rollback reset speed", function()
    local env = environment()
    input(env, "ni", "phrase"); clock = 1000; commit(env, "你")
    clock = 20000; input(env, "hao", "phrase"); clock = 21000; commit(env, "好")
    input(env, "ni", "phrase"); clock = 25000; input(env, "")
    input(env, "ni", "phrase"); clock = 26000; commit(env, "你")
    input(env, "long", "user_table"); clock = 27000; commit(env, "自定义短语")
    input(env, "long", "phrase"); clock = 28000; commit(env, string.rep("长", 11))
    input(env, "ni", "phrase"); clock = 1; commit(env, "你")
    expect_stats(env, "今日", 20, 6, "--", "--")
    finish(env)
end)

test("peak requires continuous input and rejects excessive speed", function()
    local env = environment()
    for i = 1, 10 do
        input(env, "ni", "phrase"); clock = i * 1000; commit(env, "你")
    end
    contains(panel(env), "峰速 60")
    finish(env)
    env = environment("fast")
    for _ = 1, 20 do
        input(env, "nihao", "phrase"); clock = clock + 500; commit(env, "你好世界")
    end
    contains(panel(env), "峰速 --")
    finish(env)
    env = environment("tolerated")
    for i = 1, 4 do
        input(env, "ni", "phrase"); clock = clock + 3000; commit(env, "你")
        if i == 3 then contains(panel(env), "峰速 --") end
    end
    contains(panel(env), "峰速 20")
    finish(env)
    env = environment("idle")
    for _ = 1, 12 do
        input(env, "ni", "phrase"); clock = clock + 3001; commit(env, "你")
    end
    contains(panel(env), "峰速 --")
    finish(env)
end)

test("shared database, schema separation and reopen persistence", function()
    local a, b, c = environment(), environment(), environment("double_pinyin")
    input(a, "ni", "phrase"); commit(a, "你")
    input(b, "hao", "phrase"); commit(b, "好")
    finish(a)
    equal(stores.lince_stats.closes, 0)
    expect_stats(b, "今日", 2, 2)
    expect_stats(c, "今日", 0, 0)
    finish(b); finish(c)
    equal(stores.lince_stats.closes, 1)
    a = environment()
    expect_stats(a, "今日", 2, 2)
    finish(a)
end)

test("three calendar days, weighted average, peak maximum and year boundary", function()
    wall = os.time({ year = 2027, month = 1, day = 1, hour = 0, min = 5 })
    local env = environment()
    seed(env, "20270101", { 20, 10, 20, 20000, 90 })
    seed(env, "20261231", { 60, 20, 60, 30000, 140 })
    seed(env, "20261230", { 10, 5, 10, 10000, 80 })
    seed(env, "20261229", { 999, 999, 999, 999, 999 })
    expect_stats(env, "今日", 20, 10, 60, 90)
    expect_stats(env, "近三天", 90, 35, 90, 140)
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    wall = os.time({ year = 2027, month = 1, day = 2, hour = 0 })
    input(env, "hao", "phrase"); clock = 1000; commit(env, "好")
    expect_stats(env, "今日", 1, 1, "--", "--")
    expect_stats(env, "近三天", 82, 32)
    finish(env)
end)

test("rolling 30 days reuse saved records and remain isolated by schema", function()
    local env, other = environment(), environment("lince_other")
    seed(env, "20261217", { 20, 10, 20, 20000, 90 })
    seed(env, "20261216", { 60, 20, 60, 30000, 140 })
    seed(env, "20261214", { 30, 15, 30, 30000, 160 })
    seed(env, "20261118", { 10, 5, 10, 20000, 150, 3600000 })
    seed(env, "20261117", { 999, 999, 999, 1000, 350, 99999999 })
    seed(env, "20261218", { 999, 999, 999, 1000, 350, 99999999 })
    seed(other, "20261217", { 999, 999, 999, 999, 999 })
    stores.lince_stats.rows[env.prefix .. "metadata"] = "not daily statistics"
    expect_stats(env, "近三天", 80, 30, 96, 140)
    expect_stats(env, "近30天", 120, 50, 72, 160, "01:00:00")
    equal(stores.lince_stats.rows[env.prefix .. "20261117"], nil)
    finish(env)
    env = environment()
    expect_stats(env, "近30天", 120, 50, 72, 160)
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    expect_stats(env, "近30天", 121, 51, 72, 160)
    seed(env, "20261214", { "corrupt" })
    equal(panel(env), "统计存储不可用")
    finish(env); finish(other)
end)

test("expired and future corruption does not affect the rolling report", function()
    local env = environment()
    seed(env, "20261117", { "corrupt" })
    seed(env, "20261218", { "corrupt" })
    seed(env, "20261118", { 30, 10, 30, 30000, 100 })
    expect_stats(env, "近30天", 30, 10, 60, 100)
    equal(stores.lince_stats.rows[env.prefix .. "20261117"], nil)
    seed(env, "20261118", { "corrupt" })
    equal(panel(env), "统计存储不可用")
    finish(env)
end)

test("retention clears inactive schemas and runs once daily outside key events", function()
    local env, other = environment(), environment("other")
    seed(env, "20261117", { 1, 1, 0, 0, 0 })
    seed(other, "20261117", { 1, 1, 0, 0, 0 })
    seed(other, "20261118", { 20, 10, 20, 20000, 90 })
    stores.lince_stats.rows["v0/old/20200101"] = "unrelated version"
    stores.lince_stats.rows["v1/other/metadata"] = "not daily statistics"
    stores.lince_stats.rows["v2/other/20200101"] = "unrelated version"
    input(env, "ni", "phrase")
    clock = 500; input(env, "nin", "phrase")
    equal(stores.lince_stats.queries, 0)
    equal(stores.lince_stats.erases, 0)
    clock = 1000; commit(env, "您")
    equal(stores.lince_stats.queries, 3)
    equal(stores.lince_stats.erases, 2)
    equal(stores.lince_stats.rows[env.prefix .. "20261117"], nil)
    equal(stores.lince_stats.rows[other.prefix .. "20261117"], nil)
    expect_stats(other, "近30天", 20, 10, 60, 90)
    input(env, "ni", "phrase"); clock = 1500; commit(env, "你")
    expect_stats(env, "近30天", 2, 2)
    local queries = stores.lince_stats.queries
    input(env, "ni", "phrase"); clock = 2000; commit(env, "你")
    equal(stores.lince_stats.queries, queries)
    equal(stores.lince_stats.writes, 3)
    wall = os.time({ year = 2026, month = 12, day = 18, hour = 0 })
    expect_stats(other, "近30天", 0, 0, "--", "--")
    equal(stores.lince_stats.rows[other.prefix .. "20261118"], nil)
    -- 查看面板会查询汇总，保留期清理仍只在跨日时多执行一次。
    equal(stores.lince_stats.queries, queries + 2)
    equal(stores.lince_stats.erases, 3)
    equal(stores.lince_stats.rows["v0/old/20200101"], "unrelated version")
    equal(stores.lince_stats.rows["v1/other/metadata"], "not daily statistics")
    equal(stores.lince_stats.rows["v2/other/20200101"], "unrelated version")
    finish(env); finish(other)
end)

test("30 day range crosses years, month lengths and leap days", function()
    for _, dates in ipairs({ { "20270101", "20261203", "20261202" },
        { "20260301", "20260131", "20260130" },
        { "20240301", "20240201", "20240131" },
        { "20260501", "20260402", "20260401" } }) do
        local today, first, expired = table.unpack(dates)
        wall = os.time({ year = tonumber(today:sub(1, 4)), month = tonumber(today:sub(5, 6)),
            day = tonumber(today:sub(7, 8)), hour = 0, min = 5 })
        local env = environment()
        seed(env, today, { 20, 10, 20, 20000, 90, 1000 })
        seed(env, first, { 60, 20, 60, 30000, 140, 2000 })
        seed(env, expired, { 999, 999, 999, 1000, 350, 99999999 })
        expect_stats(env, "近30天", 80, 30, 96, 140, "00:00:03")
        equal(stores.lince_stats.rows[env.prefix .. expired], nil)
        wall = wall + 86400
        input(env, "ni", "phrase"); clock = clock + 1000; commit(env, "你")
        expect_stats(env, "近30天", 21, 11, 60, 90, "00:00:02")
        equal(stores.lince_stats.rows[env.prefix .. first], nil)
        finish(env)
    end
end)

test("cleanup failures leave expired records available for retry", function()
    local env = environment()
    seed(env, "20261117", { 999, 999, 0, 0, 0 })
    fail_query = true
    equal(panel(env), "统计存储不可用")
    equal(stores.lince_stats.erases, 0)
    fail_query, fail_erase = false, true
    equal(panel(env), "统计存储不可用")
    equal(stores.lince_stats.rows[env.prefix .. "20261117"], "999\t999\t0\t0\t0")
    fail_erase = false
    expect_stats(env, "近30天", 0, 0)
    equal(stores.lince_stats.rows[env.prefix .. "20261117"], nil)
    finish(env)
end)

test("calendar subtraction over daylight saving changes", function()
    local env = environment()
    for _, dates in ipairs({ { "20260309", "20260308", "20260307", "20260208", "20260207" },
        { "20261102", "20261101", "20261031", "20261004", "20261003" } }) do
        local today = dates[1]
        wall = os.time({ year = tonumber(today:sub(1, 4)), month = tonumber(today:sub(5, 6)),
            day = tonumber(today:sub(7, 8)), hour = 0, min = 5 })
        for i, day in ipairs(dates) do seed(env, day, { i, 1, 0, 0, 0 }) end
        expect_stats(env, "近三天", 6, 3)
        expect_stats(env, "近30天", 10, 4)
        equal(stores.lince_stats.rows[env.prefix .. dates[5]], nil)
    end
    finish(env)
end)

test("unavailable storage and corrupted data", function()
    fail_open = true
    local env = environment()
    equal(panel(env), "统计存储不可用")
    fail_open = false
    seed(env, "20261217", { "corrupt" })
    input(env, "ni", "phrase"); commit(env, "你")
    equal(panel(env), "统计存储不可用")
    equal(stores.lince_stats.rows[env.prefix .. "20261217"], "corrupt")
    seed(env, "20261217", { 0, 0, 0, 0, 0 })
    fail_write = true
    input(env, "ni", "phrase"); commit(env, "你")
    expect_stats(env, "今日", 0, 0)
    finish(env)
    missing_db = true
    env = environment()
    equal(panel(env), "统计存储不可用")
    finish(env)
end)

test("heatmap orders 30 days, uses four relative levels and excludes other schemas", function()
    local env, other = environment(), environment("other")
    seed(env, "20261212", { 1, 1, 0, 0, 0 })
    seed(env, "20261213", { 25, 1, 0, 0, 0 })
    seed(env, "20261214", { 26, 1, 0, 0, 0 })
    seed(env, "20261215", { 51, 1, 0, 0, 0 })
    seed(env, "20261216", { 76, 1, 0, 0, 0 })
    seed(env, "20261217", { 100, 1, 0, 0, 0 })
    seed(other, "20261217", { 999999, 1, 0, 0, 0 })
    local text, cells = panel(env, 2), {}
    contains(text, "11/18—12/17")
    contains(text, "一二三四五六日")
    for line in text:gmatch("[^\n]+") do
        if line:match("^%d%d ") then
            for _, code in utf8.codes(line:sub(4)) do
                if code ~= 32 then cells[#cells + 1] = utf8.char(code) end
            end
        end
    end
    equal(#cells, 30)
    equal(table.concat(cells), string.rep("·", 24) .. "░░▒▓██")
    input(env, "uvv", "lince_stats"); commit(env, candidates[2].text)
    equal(panel(env, 2), text)
    finish(env); finish(other)
end)

test("empty heatmap includes exactly 30 empty days for every starting weekday", function()
    for day = 17, 23 do
        wall = os.time({ year = 2026, month = 12, day = day, hour = 12 })
        local env = environment()
        local count = 0
        for line in panel(env, 2):gmatch("[^\n]+") do
            if line:match("^%d%d ") then
                local _, found = line:gsub("·", "")
                count = count + found
            end
        end
        equal(count, 30)
        finish(env)
    end
end)

test("last session exports all schemas, upgrades old rows and retains only the window", function()
    local env, other = environment(), environment("other")
    seed(env, "20261217", { 1001, 200, 300, 40000, 150, 60000 })
    seed(env, "20261118", { 10, 2, 0, 0, 0 })
    seed(other, "20261216", { 20, 3, 0, 0, 0, 5000 })
    seed(other, "20261117", { 999, 1, 0, 0, 0 })
    seed(other, "20261218", { "corrupt" })
    stores.lince_stats.rows[env.prefix .. "metadata"] = "unrelated"
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    equal(next(files), nil) -- 不在逐键或每次上屏时重写文本。
    finish(env)
    equal(next(files), nil)
    finish(other)
    local snapshot = files["/test/user/lince_stats.txt"]
    contains(snapshot, "# lince input statistics v2\n")
    contains(snapshot, "v2/device-a/lince/20261217\t1002\t201\t300\t40000\t150\t60500\n")
    contains(snapshot, "v2/device-a/lince/20261118\t10\t2\t0\t0\t0\t0\n")
    contains(snapshot, "v2/device-a/other/20261216\t20\t3\t0\t0\t0\t5000\n")
    equal(snapshot:find("20261117", 1, true), nil)
    equal(snapshot:find("20261218", 1, true), nil)
    equal(snapshot:find("metadata", 1, true), nil)
    equal(files["/test/user/lince_stats.txt.tmp"], nil)
    equal(stores.lince_stats.closes, 1)
end)

test("export preserves previous snapshot on storage and file failures", function()
    for _, failure in ipairs({ "open", "write", "close", "rename", "query", "corrupt" }) do
        files["/test/user/lince_stats.txt"] = "# lince input statistics v2\n"
        local env = environment()
        seed(env, "20261217", failure == "corrupt" and { "corrupt" } or { 1, 1, 0, 0, 0 })
        fail_export, fail_query = failure, failure == "query"
        finish(env)
        equal(files["/test/user/lince_stats.txt"], "# lince input statistics v2\n")
        equal(files["/test/user/lince_stats.txt.tmp"], nil)
        fail_export, fail_query = nil, false
    end
end)

test("export replaces existing snapshots on Windows and rolls back a failed replacement", function()
    windows_rename = true
    for _, failure in ipairs({ false, "rename" }) do
        files["/test/user/lince_stats.txt"] = "# lince input statistics v2\n"
        local env = environment()
        seed(env, "20261217", { 7, 1, 0, 0, 0 })
        fail_export = failure
        finish(env)
        local snapshot = files["/test/user/lince_stats.txt"]
        if failure then equal(snapshot, "# lince input statistics v2\n")
        else contains(snapshot, "v2/device-a/lince/20261217\t7\t1\t0\t0\t0\t0\n") end
        equal(files["/test/user/lince_stats.txt.tmp"], nil)
        equal(files["/test/user/lince_stats.txt.bak"], nil)
    end
end)

local function snapshot(rows)
    return "# lince input statistics v2\n" .. table.concat(rows, "\n") .. "\n"
end
local function know_device(device)
    stores.lince_stats.rows["device/" .. device .. " \tlince_stats"] = "c=1 d=0 t=0"
end

test("multiple devices merge by origin, keep local increments separate and deduplicate round trips", function()
    local env = environment()
    seed(env, "20261217", { 10, 2, 10, 20000, 80, 3000 })
    know_device("device-b")
    files["/test/user/sync/device-b/lince_stats.txt"] = snapshot({
        "v2/device-b/lince/20261217\t20\t4\t20\t20000\t140\t5000",
        "v2/device-b/other/20261217\t999\t99\t0\t0\t0\t0",
    })
    expect_stats(env, "今日", 30, 6, 45, 140, "00:00:08")
    input(env, "ni", "phrase"); clock = 500; commit(env, "你好啊")
    equal(saved_values(env)[1], 13)
    expect_stats(env, "今日", 33, 7)
    finish(env)
    contains(files["/test/user/lince_stats.txt"], "v2/device-a/lince/20261217\t13\t3")
    contains(files["/test/user/lince_stats.txt"], "v2/device-b/lince/20261217\t20\t4")
    for _ = 1, 3 do
        env = environment()
        expect_stats(env, "今日", 33, 7)
        finish(env)
    end
    -- 第三台设备转发同源快照，并带回 B 的新增量；A 的旧版本不能覆盖本机进度。
    know_device("device-c")
    files["/test/user/sync/device-c/lince_stats.txt"] = snapshot({
        "v2/device-a/lince/20261217\t10\t2\t10\t20000\t80\t3000",
        "v2/device-b/lince/20261217\t25\t5\t20\t20000\t150\t6000",
        "v2/device-c/lince/20261217\t7\t1\t0\t0\t0\t1000",
    })
    env = environment()
    expect_stats(env, "今日", 45, 9, 45, 150, "00:00:10")
    equal(saved_values(env)[1], 13)
    finish(env)
end)

test("a new device restores the sync directory without a local statistics database or text", function()
    local env = environment()
    know_device("device-b") -- 由 Rime 原生 userdb 同步带回的设备索引。
    files["/test/user/sync/device-b/lince_stats.txt"] = snapshot({
        "v2/device-a/lince/20261217\t10\t2\t0\t0\t60\t3000",
        "v2/device-b/lince/20261217\t20\t4\t0\t0\t90\t5000",
        "v2/device-b/lince/20261117\t999\t1\t0\t0\t0\t0",
    })
    expect_stats(env, "今日", 30, 6, "--", 90, "00:00:08")
    equal(saved_values(env)[1], 10)
    equal(stores.lince_stats.rows["v2/device-b/lince/20261117"], nil)
    finish(env)
    -- 丢失 DB 后，用户目录导出也可以单独还原所有来源。
    stores = {}
    env = environment()
    expect_stats(env, "今日", 30, 6)
    finish(env)
end)

test("copying a user directory to a device with a different installation id preserves provenance", function()
    local env = environment()
    seed(env, "20261217", { 10, 2, 0, 0, 90, 3000 })
    expect_stats(env, "今日", 10, 2)
    finish(env)
    device_id = "device-b"
    env = environment()
    expect_stats(env, "今日", 10, 2)
    equal(stores.lince_stats.rows[env.prefix .. "20261217"], nil)
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    equal(saved_values(env)[1], 1)
    expect_stats(env, "今日", 11, 3)
    finish(env)
    contains(files["/test/user/lince_stats.txt"], "v2/device-a/lince/20261217\t10\t2")
    contains(files["/test/user/lince_stats.txt"], "v2/device-b/lince/20261217\t1\t1")
end)

test("invalid or truncated remote snapshots never partially import and recover on retry", function()
    local valid = "v2/device-b/lince/20261217\t20\t4\t0\t0\t90\t5000"
    for _, broken in ipairs({ snapshot({ valid, "invalid" }),
        snapshot({ valid, "v2/device-b/lince/20261216\t1\t2\tbroken" }),
        "# lince input statistics v2\n" .. valid,
        snapshot({ "v2/../lince/20261217\t20\t4\t0\t0\t90\t5000" }) }) do
        local env = environment()
        know_device("device-b")
        files["/test/user/sync/device-b/lince_stats.txt"] = broken
        equal(panel(env), "统计存储不可用")
        equal(stores.lince_stats.rows["v2/device-b/lince/20261217"], nil)
        files["/test/user/sync/device-b/lince_stats.txt"] = snapshot({ valid })
        expect_stats(env, "今日", 20, 4)
        finish(env)
        stores, files = {}, {}
    end
end)

test("restoring another device's backup keeps the current device's counters under their original identity", function()
    local env = environment()
    seed(env, "20261217", { 10, 2, 0, 0, 90, 3000 })
    know_device("device-b")
    files["/test/user/sync/device-b/lince_stats.txt"] = snapshot({
        "v2/device-b/lince/20261217\t20\t4\t0\t0\t100\t5000",
    })
    expect_stats(env, "今日", 30, 6)
    finish(env)
    device_id = "device-b"
    env = environment()
    expect_stats(env, "今日", 30, 6)
    equal(saved_values(env)[1], 20)
    equal(stores.lince_stats.rows[env.prefix .. "20261217"], "20\t4\t0\t0\t100\t5000")
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    expect_stats(env, "今日", 31, 7)
    finish(env)
end)

test("legacy daily records migrate once and keep their origin when a user directory is copied", function()
    local env = environment()
    stores.lince_stats.rows["v1/lince/20261217"] = "10\t2\t0\t0\t90"
    stores.lince_stats.rows["v1/lince/20261117"] = "expired corruption"
    stores.lince_stats.rows["v1/lince/20261218"] = "future corruption"
    expect_stats(env, "今日", 10, 2)
    equal(stores.lince_stats.rows["v1/lince/20261217"], nil)
    equal(stores.lince_stats.rows["v1/lince/20261117"], nil)
    equal(saved_values(env)[1], 10)
    finish(env)
    device_id = "device-b"
    env = environment()
    expect_stats(env, "今日", 10, 2)
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    equal(saved_values(env)[1], 1)
    expect_stats(env, "今日", 11, 3)
    finish(env)
end)

test("interrupted restore retries idempotently and old single-device exports remain readable", function()
    local env = environment()
    know_device("device-b")
    files["/test/user/sync/device-b/lince_stats.txt"] =
        "# lince input statistics v1\nv1/lince/20261217\t20\t4\t0\t0\t90\t5000\n"
    fail_write = true
    equal(panel(env), "统计存储不可用")
    fail_write = false
    expect_stats(env, "今日", 20, 4)
    finish(env)
    env = environment()
    expect_stats(env, "今日", 20, 4)
    finish(env)
end)

os.date = real_date
io.open, os.rename, os.remove = real_open, real_rename, real_remove
print(string.format("%d input statistics tests passed", passed))
