-- Only synthetic, in-memory profiles. Exercise the real encoder, model
-- validators, restore boundary and editor controls without a system clipboard.
local F=dofile('Tests/hotbuild-p1-world-helper.lua')
local function World()
    local w=F.New()
    w.env.GetPreference=function() return 1 end
    w.profile.UserKeyMap={A='attack'}
    w.profile.options={volume=23}
    w.profile.otherMod={enabled=true}
    w:Open()
    return w
end

local function Example()
    local w=World()
    local p=w.profile
    p.options={name='Private'}
    p.UserKeyMap={['Ctrl-Shift-X']='foreign',XButton1='ClaretHotkeyPair_'..F.Enc('XButton1')}
    p.UserDebugKeyMap={F9='debug_toggle_log_window'}
    p.ClaretHotbuildKeyboard.assignments.XButton1={action='soft_stop',doubleFirst='soft_stop',doubleSecond='stop'}
    p.build_templates={{name='Мекс ~ (T3) + тест',key='M',icon='ueb1302',templateData={6,6,{'ueb1302',0,-2.5,0},{'ueb1106',1,1.5,0}}}}
    p.build_templates_factory={{name='Air',icon='uea0101',templateData={{id='uea0101',count=4}}}}
    p.hotbuildoverhaul={mex={Construction={{uef=F.Copy(p.build_templates[1])}}}}
    w:Define('foreign','UI_Lua error("untrusted")')
    local before=w:Baseline()
    local code,stats=w.kb:BackupCode()
    assert(code,stats)
    assert(stats.keys==3 and stats.queues==1 and stats.buildings==1 and stats.sets==3)
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()))
    assert(code==w.kb:BackupCode() and not code:find('[^!-~]'))
    w:Close()
    return code,p
end

local example,original=Example()
F.Case('backup restores only gameplay data to a clean profile and rebuilds action wrappers on restart',function()
    local w=World()
    w:Define('foreign','registered locally')
    local before=w:Baseline()
    local plan=assert(w.kb:PreviewRestore(example))
    assert(w.writes==0 and w.flushes==0 and F.Equal(before,w:Snapshot()))
    assert(plan:Apply() and not plan:Apply() and w.flushes==1)
    assert(not w.service.active and not w.service:RefreshKeys())
    assert(w.profile.options.volume==23 and not w.profile.options.name and w.profile.otherMod.enabled)
    assert(F.Equal(w.profile.UserKeyActions,before.profile.UserKeyActions))
    for _,field in ipairs({'UserKeyMap','UserDebugKeyMap','build_templates','build_templates_factory',
        'hotbuildoverhaul','ClaretHotbuild','ClaretHotbuildKeyboard','ClaretHotbuildContexts'}) do
        assert(F.Equal(w.profile[field],original[field]),field)
    end
    w:Restart()
    assert(w.engine.XButton1.action:find('ExecuteKeyboardPair') and w.kb:GetDouble('XButton1').second=='stop')
    assert(w.kb:BackupCode()==example)
    w:Close()
end)

F.Case('truncated, edited, executable, malformed and extra fields never write',function()
    local w=World()
    local codec=w.import('/mods/ClaretHotbuild/modules/BackupCode.lua')
    local before=w:Baseline()
    for _,code in ipairs({'',example:sub(1,-2),example..'x','return {}',example:gsub('CHB1','CHB2')}) do
        assert(not w.kb:PreviewRestore(code))
    end
    for _,field in ipairs({'UserKeyActions','options','ClaretCore','ClaretHotbuildKeyboard','build_templates','UserKeyMap'}) do
        local bad=codec.Decode(example)
        bad[field]={x={action='UI_Lua error("never")'}}
        assert(not w.kb:PreviewRestore(codec.Encode(bad)),field)
    end
    local broken=codec.Decode(example)
    broken.UserKeyMap.XButton1='ClaretHotkeyPair_'..F.Enc('F')
    assert(not w.kb:PreviewRestore(codec.Encode(broken)))
    broken=codec.Decode(example)
    broken.ClaretHotbuild.bindings[1].entries='bad'
    assert(not w.kb:PreviewRestore(codec.Encode(broken)))
    assert(F.Equal(before,w:Snapshot()) and w.writes==0 and w.flushes==0)
    w:Close()
end)

F.Case('restore refuses profile changes, detects new templates and compensates failed writes',function()
    local w=World()
    local plan=assert(w.kb:PreviewRestore(example))
    w.env.GetPreference=function() return 2 end
    w:Baseline()
    assert(not plan:Apply() and w.writes==0)
    plan=assert(w.kb:PreviewRestore(example))
    w.profile.build_templates={}
    assert(not plan:Apply() and w.writes==0)
    local before=w:Baseline()
    w.failFlushAt=1
    local ok,message=assert(w.kb:PreviewRestore(example)):Apply()
    assert(not ok and message=='hotbuild.backup.reverted' and F.Equal(before,w:Snapshot()))
    assert(w.service.active and not w.kb:RestoreStatus())
    w:Close()
end)

F.Case('backup UI checks the entire current code before a deliberate confirmation',function()
    local w=World()
    local input,copied
    w.env.CopyToClipboard=function(text) copied=text; return true end
    w.modules['/lua/maui/edit.lua'].Edit=function(parent) input=w.control(parent,''); return input end
    w:OpenEditor()
    w:Baseline()
    w:Click('Резервная копия')
    local cancel=w:Button('Отмена')
    assert(input.parent.parent.Height()==570,'backup fits the collapsed keyboard')
    w:Click('Скопировать код')
    assert(copied and w.kb:PreviewRestore(copied))
    assert(not w:Find('Заменить и восстановить'))
    input:SetText('incomplete')
    w:Click('Проверить код')
    assert(w:VisibleContains('Неполный или неверный код') and not w:Find('Заменить и восстановить'))
    w:Click('Очистить')
    assert(not w:VisibleContains('Неполный или неверный код') and input:GetText()=='')
    input:SetText(example)
    w:Click('Проверить код')
    local restore=w:Button('Заменить и восстановить')
    assert(w:Button('Отмена')==cancel and restore.x+restore.Width()<cancel.x)
    input:SetText('changed')
    w:Click('Заменить и восстановить')
    assert(w.writes==0 and w.flushes==0)
    assert(w.escape[#w.escape]())
    w:Click('Резервная копия')
    input:SetText(example)
    w:Click('Проверить код')
    w:Click('Заменить и восстановить')
    assert(w.flushes==1 and w:VisibleContains('Перезапустите игру'))
    w.frame:Destroy()
    assert(#w.escape==0)
    w:Close()
end)
F.Finish()
