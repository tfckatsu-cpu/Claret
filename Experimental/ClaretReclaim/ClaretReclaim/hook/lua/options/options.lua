local settings = import('/mods/ClaretReclaim/modules/Settings.lua')
if settings.OwnsDisplay() then
    local t, items = settings.T, options.ui.items
    local function add(title,key,kind,default,custom)
        table.insert(items,{title=title,key=key,type=kind,default=default,custom=custom,set=settings.Set})
    end
    add(t('Claret: exact reclaim','Claret: точный реклейм'),'','header','')
    local function slider(title,key,default,lo,hi,step)
        add(title,key,'slider',default,{min=lo,max=hi,inc=step})
    end
    local function toggle(title,key)
        add(title,key,'toggle',1,{states={{text='<LOC _Off>Off',key=0},{text='<LOC _On>On',key=1}}})
    end
    slider(t('Maximum dots per view','Максимум точек на вид'),'claret_exact_markers',256,32,1024,32)
    slider(t('Minimum mass for dots','Минимум массы для точек'),'claret_exact_min',0,0,500,10)
    slider(t('Mass label font size','Размер цифр массы'),'claret_exact_font',11,8,20,1)
    toggle(t('Inspect reclaim under the pointer','Инспектор реклейма под курсором'),'claret_exact_probe')
    toggle(t('Show while giving a reclaim order','Показывать при команде реклейма'),'claret_exact_command')
end
