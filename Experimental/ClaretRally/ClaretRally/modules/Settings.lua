Strings = {
    en={title='Rally routes',enabled='Always show rally routes',explanation='Known own factories; queue links, not pathfinding.',flow='Flow highlight',
        opacity='Route opacity',width='Line weight',style='Route style',minimal='Minimalism',ribbon='Ribbon',thin='Thin',bold='Bold',unknown='Rally: %d unavailable',limited='Rally: %d beyond display budget',capacity='Rally: discovery limit reached'},
    ru={title='Точки сбора',enabled='Всегда показывать маршруты',explanation='Известные свои заводы; связи точек, не путь юнита.',flow='Перелив линии',
        opacity='Прозрачность маршрута',width='Толщина линий',style='Стиль маршрута',minimal='Минимализм',ribbon='Лента',thin='Тонкие',bold='Толстые',unknown='Точки сбора: %d недоступно',limited='Точки сбора: %d вне лимита',capacity='Точки сбора: лимит поиска достигнут'},
}
function Read(opts)
    local opacity=opts.opacity:Get()
    if opacity~=45 and opacity~=70 and opacity~=100 then opacity=70 end
    local width=opts.width:Get()
    if width~=1 and width~=2 and width~=3 then width=2 end
    local style=opts.style and opts.style:Get()
    if style~=2 then style=1 end
    return {opacity=opacity/100,width=width,flow=opts.flow:Get()==true,style=style}
end
