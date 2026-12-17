-- uhelp：使用帮助。vhelp / Vhelp 仍由符号表提供。
-- 日期时间等触发词读取当前方案配置，兼容全拼、双拼和用户补丁。
-- 候选仅供查阅；选择候选会上屏文字，不执行其中描述的操作。
local M = {}

function M.init(env)
    local config = env.engine.schema.config
    local inline = config:get_bool("usage_help/inline_description")
    env.entries = {}

    local function add(text, description)
        if text and text ~= "" then
            local comment = "〔" .. description .. "〕"
            if inline then
                text, comment = text .. comment, ""
            end
            env.entries[#env.entries + 1] = { text, comment }
        end
    end

    local function setting(path, fallback)
        return config:get_string(path) or fallback
    end

    -- 与现有 Unicode、数字等翻译器一样，读取识别正则中的单字符前缀。
    local function prefix(name, fallback)
        return setting("recognizer/patterns/" .. name, "^" .. fallback):sub(2, 2)
    end

    add(setting("date_translator/date", "rq"), "当前日期")
    add(setting("date_translator/time", "sj"), "当前时间")
    add(setting("date_translator/datetime", "dt"), "日期和时间（含时区格式）")
    add(setting("date_translator/week", "xq"), "当前星期")
    add(setting("lunar", "lunar"), "今日农历、节气")
    add(prefix("gregorian_to_lunar", "N") .. "20260101", "指定公历转农历，日期格式 YYYYMMDD")
    add(setting("date_translator/datezh", "rqzh"), "中文日期")
    add(setting("date_translator/dateen", "rqen"), "英文日期")
    add(setting("date_translator/timestamp", "ts"), "Unix 时间戳（秒）")
    add(setting("uuid", "uuid"), "生成 UUID v4")
    add(setting("input_statistics/trigger", "uvv"), "输入统计：今日、近三天和近30天，字数、上屏、时长、均速、峰速")
    add(setting("radical_lookup/prefix", "uU"), "拆字反查，后接部件拼音")
    add(setting("key_binder/search", "`"), "拼音后加此符号和部件，筛选候选字")
    add(setting("calculator/prefix", "cC") .. "1+2", "计算器，输出结果或算式")
    add(prefix("number", "R") .. "1234.56", "中文数字、金额大小写")
    add(prefix("unicode", "U") .. "62fc", "Unicode 十六进制码点转字符")
    add(prefix("punct", "v") .. "help", "v/V 模式：字符变体、符号索引")

    local key_names = { bracketleft = "[", bracketright = "]" }
    local first_key = setting("key_binder/select_first_character", "bracketleft")
    local last_key = setting("key_binder/select_last_character", "bracketright")
    add(key_names[first_key] or first_key, "取当前候选首字")
    add(key_names[last_key] or last_key, "取当前候选尾字")
    add("F4", "方案选单：中英、简繁、Emoji、全半角")
    add("Ctrl+Shift+3", "切换中英标点")
    add("Ctrl+Shift+4", "切换简繁")
    add("PageUp / PageDown", "候选翻页，也可用 - / =")
    add("Tab / Shift+Tab", "向后 / 向前移动一个拼音音节")
    add("Ctrl+Backspace", "删除一个拼音音节")
    add("Ctrl+Delete", "删除或降权所选候选的用户记录")
    add("左 Shift", "单独点按切换中英")
    add("Enter", "上屏原始输入编码")
    add("Ctrl+Enter", "上屏转换后的输入编码")
    add("Ctrl+Shift+Enter", "上屏候选注释")
    add("Esc", "退出帮助 / 取消输入")
end

function M.func(input, seg, env)
    if input ~= "uhelp" or not seg:has_tag("usage_help") then
        return
    end

    for _, entry in ipairs(env.entries) do
        local cand = Candidate("usage_help", seg.start, seg._end, entry[1], entry[2])
        cand.quality = 100
        yield(cand)
    end
end

return M
