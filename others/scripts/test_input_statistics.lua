-- 在仓库根目录运行：lua others/scripts/test_input_statistics.lua
-- 用确定的时钟验证统计口径；Rime 通知和持久化接口由内存实现替代。
local clock, wall = 0, os.time({ year = 2026, month = 12, day = 17, hour = 12 })
local real_date = os.date
os.date = function(format, timestamp) return real_date(format, timestamp or wall) end
rime_api = { get_time_ms = function() return clock end }

local stores, fail_open, fail_write, missing_db = {}, false, false, false
function LevelDb(name)
    if missing_db then return nil end
    stores[name] = stores[name] or { rows = {}, opened = false, closes = 0 }
    local store = stores[name]
    return {
        loaded = function() return store.opened end,
        open = function() store.opened = not fail_open; return store.opened end,
        fetch = function(_, key) return store.rows[key] end,
        query = function(_, prefix)
            local keys = {}
            for key in pairs(store.rows) do
                if key >= prefix then keys[#keys + 1] = key end
            end
            table.sort(keys)
            return { iter = function()
                local index = 0
                return function()
                    index = index + 1
                    local key = keys[index]
                    if key then return key, store.rows[key] end
                end
            end }
        end,
        update = function(_, key, value)
            if fail_write then return false end
            store.rows[key] = value
            return true
        end,
        close = function() store.opened = false; store.closes = store.closes + 1 end,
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
local function panel(env)
    emitted, candidates = nil, {}
    local context, saved = env.engine.context, env.engine.context.input
    context.input = env.trigger
    statistics.func(env.trigger, { start = 0, _end = #env.trigger }, env)
    context.input = saved
    assert(emitted, "missing report")
    -- 数值用例按可见文本核对；候选原文中的零宽保护在兼容性用例中单独检查。
    return (candidates[1].text:gsub("\226\128\139", ""))
end
local function seed(env, day, values)
    stores.lince_stats.rows[env.prefix .. day] = table.concat(values, "\t")
end
local function finish(env) statistics.fini(env) end
local passed = 0
local function test(name, body)
    stores, clock = {}, 0
    fail_open, fail_write, missing_db = false, false, false
    wall = os.time({ year = 2026, month = 12, day = 17, hour = 12 })
    body()
    passed = passed + 1
    print("ok " .. passed .. " - " .. name)
end

test("empty panel, exact trigger and custom trigger", function()
    local env = environment()
    contains(panel(env), "today\n  字数 0 · 上屏 0\n  均速 -- · 峰速 --")
    contains(panel(env), "3days\n  字数 0 · 上屏 0")
    contains(panel(env), "total\n  字数 0 · 上屏 0")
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

test("multiline default and single-line alternative preserve the whole report", function()
    local env = environment("double_pinyin", "ustats")
    seed(env, "20261217", { 28, 1, 0, 0, 0 })
    seed(env, "20261216", { 60, 20, 60, 30000, 140 })
    seed(env, "20261214", { 30, 15, 30, 30000, 160 })
    local multiline = panel(env)
    equal(#candidates, 2)
    local protected = candidates[1].text
    local visible, guards = protected:gsub("\226\128\139\n", "\n")
    equal(guards, 9)
    equal(visible, multiline)
    equal(protected:gsub("\226\128\139\n", ""):find("\n", 1, true), nil)
    local inline = candidates[2]
    equal(inline.type, "lince_stats")
    equal(inline.start, 0)
    equal(inline._end, #env.trigger)
    equal(inline.text:find("[\r\n]"), nil)
    equal(inline.text:find("\226\128\139", 1, true), nil)
    equal(inline.text, "🐾 lince › stats | today · 字数 28 · 上屏 1 · 均速 -- · 峰速 --"
        .. " | 3days · 字数 88 · 上屏 21 · 均速 120 · 峰速 140"
        .. " | total · 字数 118 · 上屏 36 · 均速 90 · 峰速 160")
    assert(candidates[1].quality > inline.quality)
    input(env, env.trigger, "lince_stats"); commit(env, protected)
    equal(panel(env), multiline)
    input(env, env.trigger, "lince_stats"); commit(env, inline.text)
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
    contains(panel(env), "today\n  字数 23 · 上屏 9")
    finish(env)
end)

test("continuous speed, 15 second minimum, peak and report exclusion", function()
    local env = environment()
    for i = 1, 31 do
        input(env, "ni", "phrase")
        clock = i * 500
        commit(env, "你")
        if i == 29 then contains(panel(env), "均速 -- · 峰速 120") end
    end
    local text = panel(env)
    contains(text, "today\n  字数 31 · 上屏 31")
    contains(text, "均速 120 · 峰速 120")
    input(env, "uvv", "lince_stats"); commit(env, text)
    equal(panel(env), text)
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
    contains(panel(env), "today\n  字数 20 · 上屏 6")
    contains(panel(env), "均速 -- · 峰速 --")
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
    env = environment("idle")
    for _ = 1, 12 do
        input(env, "ni", "phrase"); clock = clock + 1100; commit(env, "你")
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
    contains(panel(b), "today\n  字数 2 · 上屏 2")
    contains(panel(c), "today\n  字数 0 · 上屏 0")
    finish(b); finish(c)
    equal(stores.lince_stats.closes, 1)
    a = environment()
    contains(panel(a), "today\n  字数 2 · 上屏 2")
    finish(a)
end)

test("three calendar days, weighted average, peak maximum and year boundary", function()
    wall = os.time({ year = 2027, month = 1, day = 1, hour = 0, min = 5 })
    local env = environment()
    seed(env, "20270101", { 20, 10, 20, 20000, 90 })
    seed(env, "20261231", { 60, 20, 60, 30000, 140 })
    seed(env, "20261230", { 10, 5, 10, 10000, 80 })
    seed(env, "20261229", { 999, 999, 999, 999, 999 })
    contains(panel(env), "today\n  字数 20 · 上屏 10\n  均速 60 · 峰速 90")
    contains(panel(env), "3days\n  字数 90 · 上屏 35\n  均速 90 · 峰速 140")
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    wall = os.time({ year = 2027, month = 1, day = 2, hour = 0 })
    input(env, "hao", "phrase"); clock = 1000; commit(env, "好")
    contains(panel(env), "today\n  字数 1 · 上屏 1\n  均速 -- · 峰速 --")
    contains(panel(env), "3days\n  字数 82 · 上屏 32")
    finish(env)
end)

test("all-time totals include older records and remain isolated by schema", function()
    local env, other = environment(), environment("lince_other")
    seed(env, "20261217", { 20, 10, 20, 20000, 90 })
    seed(env, "20261216", { 60, 20, 60, 30000, 140 })
    seed(env, "20261214", { 30, 15, 30, 30000, 160 })
    seed(other, "20261217", { 999, 999, 999, 999, 999 })
    stores.lince_stats.rows[env.prefix .. "metadata"] = "not daily statistics"
    local expected = "total\n  字数 110 · 上屏 45\n  均速 83 · 峰速 160"
    contains(panel(env), "3days\n  字数 80 · 上屏 30\n  均速 96 · 峰速 140")
    contains(panel(env), expected)
    finish(env)
    env = environment()
    contains(panel(env), expected)
    input(env, "ni", "phrase"); clock = 500; commit(env, "你")
    contains(panel(env), "total\n  字数 111 · 上屏 46\n  均速 83 · 峰速 160")
    seed(env, "20261214", { "corrupt" })
    equal(panel(env), "统计存储不可用")
    finish(env); finish(other)
end)

test("calendar subtraction over daylight saving changes", function()
    local env = environment()
    for _, dates in ipairs({ { "20260309", "20260308", "20260307" },
        { "20261102", "20261101", "20261031" } }) do
        local today = dates[1]
        wall = os.time({ year = tonumber(today:sub(1, 4)), month = tonumber(today:sub(5, 6)),
            day = tonumber(today:sub(7, 8)), hour = 0, min = 5 })
        for i, day in ipairs(dates) do seed(env, day, { i, 1, 0, 0, 0 }) end
        contains(panel(env), "3days\n  字数 6 · 上屏 3")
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
    contains(panel(env), "字数 0 · 上屏 0")
    finish(env)
    missing_db = true
    env = environment()
    equal(panel(env), "统计存储不可用")
    finish(env)
end)

os.date = real_date
print(string.format("%d input statistics tests passed", passed))
