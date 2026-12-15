-- CyIME 按 speller/alphabet 转发运算符。功能码已由 recognizer 接收，
-- 普通拼音后先提交当前候选，再由 punctuator 按原有全半角设置处理标点。
local operators = "+-*/^%!.(),"

return function(key, env)
    local code = key.keycode
    if code >= 33 and code <= 126 and operators:find(string.char(code), 1, true)
        and not (key:release() or key:ctrl() or key:alt() or key:super()) then
        local context = env.engine.context
        if context:is_composing() then
            context:commit()
        end
    end
    return 2 -- kNoop
end
