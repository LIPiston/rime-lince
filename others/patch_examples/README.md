# patch_examples

自然码和小鹤配置中有个别功能仍然默认使用全拼拼写；首道已通过独立依赖自动适配英文派生和部件拆字，不需要本页补丁：

拼字时，全拼需要输入 `uUshuishuishui` 来打出「淼」，小鹤双拼用户更希望使用 `uUuvuvuv` 来打出。

英文派生规则中，全拼输入 `windowsshi` 即得到「Windows 10」，小鹤双拼用户更希望使用 `windowsui`。

<br>

不能自动适配，需要手动修改一下：

- 英文中部分符号的派生规则：在英文方案文件 `melt_eng.schema.yaml > speller > algebra` 修改为对应的双拼拼写运算

- 部件拆字的拼写规则：在部件拆字方案 `radical_pinyin.schema.yaml > speller > algebra` 修改为对应的双拼拼写运算

<br>

[Plum 完整安装配方](../docs/Installation.md#东风破-plum)不包含这些补丁。可将本目录中的补丁复制到配置目录，默认启用小鹤双拼。仓库维护小鹤、自然码和首道双拼；首道只需在方案选单中选择，无需更改这两份全局补丁。

