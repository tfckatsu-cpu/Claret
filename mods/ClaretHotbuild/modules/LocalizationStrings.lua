-- ClaretHotbuild labels and descriptions; IDs, not translated text, are persisted.
Strings = {
    en = {
        ["hotbuild.context.cursor"] = "Under cursor",
        ["hotbuild.context.units"] = "Units",
        ["hotbuild.context.land"] = "Land",
        ["hotbuild.context.air"] = "Air",
        ["hotbuild.context.fighter"] = "Fighters",
        ["hotbuild.context.bomber"] = "Bombers",
        ["hotbuild.context.gunship"] = "Gunships",
        ["hotbuild.context.navy"] = "Naval",
        ["hotbuild.context.builder"] = "Builders",
        ["hotbuild.context.empty"] = "No selection",
        ["hotbuild.context.acu"] = "ACU",
        ["hotbuild.context.sacu"] = "SACU",
        ["hotbuild.context.engineer"] = "Engineer",
        ["hotbuild.context.factory"] = "Factory",
        ["hotbuild.context.missiles"] = "Missiles",
        ["hotbuild.context.transport"] = "Transport",
        ["hotbuild.context.silo_tactical"] = "TML",
        ["hotbuild.context.silo_nuclear"] = "Nuclear silo",
        ["hotbuild.context.mex"] = "Extractors",
        ["hotbuild.context.scout"] = "Scouts",
        ["hotbuild.context.other"] = "Other",
        ["hotbuild.action.select_acu.label"] = "Select and focus ACU",
        ["hotbuild.action.select_acu_only.label"] = "Select ACU",
        ["hotbuild.action.select_acu_double.label"] = "Select ACU / focus while selected",
        ["hotbuild.action.select_acu_double.description"] = "Selects the ACU; while it remains selected, each press moves the camera to it.",
        ["hotbuild.action.goto_acu.label"] = "Focus on ACU",
        ["hotbuild.action.select_engineer.label"] = "Nearest idle T1 engineer on screen",
        ["hotbuild.action.select_engineers.label"] = "Idle engineers on screen",
        ["hotbuild.action.select_scout.label"] = "Nearest air scout",
        ["hotbuild.action.select_transport.label"] = "Add nearest free transport",
        ["hotbuild.action.select_transport_nearest.label"] = "Add nearest free transport",
        ["hotbuild.action.select_transports_accumulate.label"] = "Add nearest free transports in sequence",
        ["hotbuild.action.select_transports_accumulate.description"] = "Keeps the current selection. Each press adds the nearest idle transport not already selected.",
        ["hotbuild.action.select_all_idle_transports.label"] = "Add all free transports",
        ["hotbuild.action.select_all_idle_transports.description"] = "Keeps the current selection and adds every transport with no queued orders.",
        ["hotbuild.action.select_transport_double.label"] = "One idle transport / all while selected",
        ["hotbuild.action.select_transport_double.description"] = "Selects one idle transport; while a transport remains selected, each press selects all transports on the map.",
        ["hotbuild.action.select_radars.label"] = "Select all radars",
        ["hotbuild.action.select_sensors.label"] = "Select all sensors",
        ["hotbuild.action.select_all_scouts.label"] = "Air scouts on map",
        ["hotbuild.action.select_scouts_screen.label"] = "Air scouts on screen",
        ["hotbuild.action.select_bombers.label"] = "Bombers on map",
        ["hotbuild.action.select_bombers_screen.label"] = "Bombers on screen",
        ["hotbuild.action.select_fighters.label"] = "Fighters on map",
        ["hotbuild.action.select_fighters_screen.label"] = "Fighters on screen",
        ["hotbuild.action.build_storage_nearest.label"] = "Build storages around mex",
        ["hotbuild.action.build_storage_nearest.description"] = "Immediately uses selected non-ACU engineers to build storages around the nearest idle mex within 3 units of the cursor.",
        ["hotbuild.action.build_fabs_nearest.label"] = "Build mass fabs around mex",
        ["hotbuild.action.build_fabs_nearest.description"] = "Immediately uses selected non-ACU T2/T3 engineers to build fabricators around the nearest idle mex within 3 units of the cursor.",
        ["hotbuild.action.select_gunships.label"] = "Gunships on map",
        ["hotbuild.action.select_gunships_screen.label"] = "Gunships on screen",
        ["hotbuild.action.select_air_army_screen.label"] = "Aircraft on screen",
        ["hotbuild.action.select_air_army_map.label"] = "Aircraft on map",
        ["hotbuild.action.select_land_army_screen.label"] = "Land army on screen",
        ["hotbuild.action.select_land_army_map.label"] = "Land army on map",
        ["hotbuild.action.select_naval_army_screen.label"] = "Naval army on screen",
        ["hotbuild.action.select_naval_army_map.label"] = "Naval army on map",
        ["hotbuild.action.select_experimentals.label"] = "Mobile land experimentals",
        ["hotbuild.action.select_satellites.label"] = "Select satellites",
        ["hotbuild.action.select_land_experimentals.label"] = "All land experimentals",
        ["hotbuild.action.select_air_experimentals.label"] = "All air experimentals",
        ["hotbuild.action.select_transport_screen.label"] = "Transports on screen",
        ["hotbuild.action.select_transport_map.label"] = "Transports on map",
        ["hotbuild.action.select_engineers_t1.label"] = "Add T1 engineers one by one",
        ["hotbuild.action.select_engineers_t2.label"] = "Add T2 engineers one by one",
        ["hotbuild.action.select_engineers_t3.label"] = "Add T3 engineers one by one",
        ["hotbuild.action.select_engineers_all.label"] = "Add engineers of all tiers one by one",
        ["hotbuild.action.select_idle_engineers_all.label"] = "Add idle engineers of all tiers one by one",
        ["hotbuild.action.select_t3_artillery.label"] = "Mobile T3 artillery on screen",
        ["hotbuild.action.select_t3_shields.label"] = "Mobile shields on screen",
        ["hotbuild.action.select_t3_stealth.label"] = "Mobile stealth generators on screen",
        ["hotbuild.action.select_t3_mml.label"] = "Mobile MMLs on screen",
        ["hotbuild.action.select_tactical_silos.label"] = "Select all TMLs",
        ["hotbuild.action.select_nuclear_silos.label"] = "Select all nuclear silos",
        ["hotbuild.action.select_land_factories_screen.label"] = "All T1–T3 land factories on screen",
        ["hotbuild.action.select_land_factories_map.label"] = "All T1–T3 land factories on map",
        ["hotbuild.action.select_naval_factories_screen.label"] = "All T1–T3 naval factories on screen",
        ["hotbuild.action.select_naval_factories_map.label"] = "All T1–T3 naval factories on map",
        ["hotbuild.action.select_air_factories_screen.label"] = "All T1–T3 air factories on screen",
        ["hotbuild.action.select_air_factories_map.label"] = "All T1–T3 air factories on map",
        ["hotbuild.action.cycle_idle_factories.label"] = "Cycle idle factories",
        ["hotbuild.action.patrol.label"] = "Patrol",
        ["hotbuild.action.mode.label"] = "Fire mode",
        ["hotbuild.action.set_target_priority.label"] = "Prioritize the unit type under cursor",
        ["hotbuild.action.set_default_target_priority.label"] = "Reset target priority",
        ["hotbuild.action.spreadattack.label"] = "Distribute orders",
        ["hotbuild.action.copy_orders.label"] = "Copy orders",
        ["hotbuild.action.load_transports.label"] = "Load into transports",
        ["hotbuild.action.split_layer.label"] = "Split selection by layer (land / naval / air)",
        ["hotbuild.action.split_tech.label"] = "Split selection by tech tier",
        ["hotbuild.action.split_into_groups_1.label"] = "Split selection into groups of 1",
        ["hotbuild.action.split_into_groups_2.label"] = "Split selection into groups of 2",
        ["hotbuild.action.split_into_groups_4.label"] = "Split selection into groups of 4",
        ["hotbuild.action.split_into_groups_8.label"] = "Split selection into groups of 8",
        ["hotbuild.action.split_into_groups_16.label"] = "Split selection into groups of 16",
        ["hotbuild.action.split_next.label"] = "Next subgroup",
        ["hotbuild.action.cycle_unit_types_in_sel.label"] = "Cycle land / naval / air units in selection",
        ["hotbuild.action.suicide.label"] = "Self-destruct",
        ["hotbuild.action.kill_selected_units.label"] = "Instant self-destruct",
        ["hotbuild.action.discharge.label"] = "Discharge shields",
        ["hotbuild.action.dock.label"] = "Refuel",
        ["hotbuild.action.ferry.label"] = "Ferry route",
        ["hotbuild.action.dock_damaged.label"] = "Land damaged aircraft",
        ["hotbuild.action.dive.label"] = "Dive / surface",
        ["hotbuild.action.dive_all.label"] = "Dive all submarines",
        ["hotbuild.action.undive_all.label"] = "Surface all submarines",
        ["hotbuild.action.repair.label"] = "Repair",
        ["hotbuild.action.capture.label"] = "Capture",
        ["hotbuild.action.cap.label"] = "Build around structure",
        ["hotbuild.action.abort_navigation.label"] = "Interrupt pathfinding",
        ["hotbuild.action.pause_unit.label"] = "Pause unit",
        ["hotbuild.action.teleport.label"] = "ACU / SACU: Teleport",
        ["hotbuild.action.filter_highest_engineer_and_assist.label"] = "Keep highest-tier engineers; assist with the rest",
        ["hotbuild.action.build_templates.label"] = "FAF: Build template",
        ["hotbuild.action.build_templates.description"] = "Calls the native FAF Templates action for the selected builder.",
        ["hotbuild.action.upgrade_structure.label"] = "FAF: Upgrade structure under cursor",
        ["hotbuild.action.upgrade_structure_pause.label"] = "Upgrade building under cursor and pause",
        ["hotbuild.action.create_template_factory.label"] = "Create queue template from this factory",
        ["hotbuild.action.fire_beetle_detonate.label"] = "Detonate Fire Beetle",
        ["hotbuild.action.pause_unit_all.label"] = "Pause entire selection",
        ["hotbuild.action.unpause_unit_all.label"] = "Unpause entire selection",
        ["hotbuild.action.toggle_production.label"] = "Toggle production",
        ["hotbuild.action.toggle_intel.label"] = "Toggle intel",
        ["hotbuild.action.toggle_jamming.label"] = "Toggle jamming",
        ["hotbuild.action.toggle_cloak.label"] = "Toggle cloak",
        ["hotbuild.action.toggle_all.label"] = "Toggle all unit abilities",
        ["hotbuild.action.cycle_mex_screen.label"] = "Next extractor on screen",
        ["hotbuild.action.cycle_mex_map.label"] = "Next extractor on map",
        ["hotbuild.action.upgrade_structure_under_cursor.label"] = "Upgrade structure under cursor",
        ["hotbuild.action.upgrade_mex_select_next.label"] = "Upgrade extractor and select the next nearest one",
        ["hotbuild.action.upgrade_mex.label"] = "Upgrade selected extractors",
        ["hotbuild.action.overcharge.label"] = "Overcharge",
        ["hotbuild.action.acu_tech.label"] = "ACU: Engineering",
        ["hotbuild.action.acu_ras.label"] = "ACU: Resource production",
        ["hotbuild.action.acu_tele.label"] = "ACU: Teleport",
        ["hotbuild.action.acu_gun.label"] = "ACU: Weapon",
        ["hotbuild.action.acu_nano.label"] = "ACU: Defense",
        ["hotbuild.action.acu_special.label"] = "ACU: Special upgrade",
        ["hotbuild.action.sacu_tech.label"] = "SACU: Engineering",
        ["hotbuild.action.transport_order.label"] = "Transport",
        ["hotbuild.action.append_transport_cargo.label"] = "Mark next unit for drop-off",
        ["hotbuild.action.append_transport_cargo.description"] = "Marks one loaded unit for a later selective drop-off.",
        ["hotbuild.action.reclaim.label"] = "Reclaim",
        ["hotbuild.action.assist.label"] = "Assist / guard",
        ["hotbuild.action.move.label"] = "Move",
        ["hotbuild.action.claret_order_reclaim.label"] = "Reclaim",
        ["hotbuild.action.claret_order_reclaim.description"] = "Enter reclaim mode when the selection supports reclaim.",
        ["hotbuild.action.claret_order_assist.label"] = "Assist / guard",
        ["hotbuild.action.claret_order_assist.description"] = "Enter assist/guard mode when available for this selection.",
        ["hotbuild.action.claret_order_move.label"] = "Move",
        ["hotbuild.action.claret_order_move.description"] = "Enter move mode when available for this selection.",
        ["hotbuild.action.claret_strategic_rings_create.label"] = "Create strategic rings",
        ["hotbuild.action.claret_strategic_rings_create.description"] = "Draw the hovered unit's available strategic ranges.",
        ["hotbuild.action.claret_strategic_rings_vision.label"] = "Create vision ring",
        ["hotbuild.action.claret_strategic_rings_vision.description"] = "Draw the hovered structure's line of sight range.",
        ["hotbuild.action.attack.label"] = "Attack ground",
        ["hotbuild.action.attack_move.label"] = "Attack-move",
        ["hotbuild.action.smart_missile.label"] = "Launch missile",
        ["hotbuild.action.nuke.label"] = "Launch strategic missile",
        ["hotbuild.action.tactical.label"] = "Launch tactical missile",
        ["hotbuild.action.repeat_queue.label"] = "Repeat queue",
        ["hotbuild.action.pause.label"] = "Pause production",
        ["hotbuild.action.shield.label"] = "Toggle shield",
        ["hotbuild.action.stealth.label"] = "Toggle stealth",
        ["hotbuild.action.stop.label"] = "Stop",
        ["hotbuild.action.soft_stop.label"] = "Soft stop",
        ["hotbuild.action.remove_queue.label"] = "Remove last factory order",
        ["hotbuild.action.select_factory_level.label"] = "All %s factories (T%s) %s",
        ["hotbuild.domain.land"] = "land",
        ["hotbuild.domain.naval"] = "naval",
        ["hotbuild.domain.air"] = "air",
        ["hotbuild.area.screen"] = "on screen",
        ["hotbuild.area.map"] = "on map",
    },
    ru = {
        ["hotbuild.context.cursor"] = "Под курсором",
        ["hotbuild.context.units"] = "Войска",
        ["hotbuild.context.land"] = "Наземные",
        ["hotbuild.context.air"] = "Авиация",
        ["hotbuild.context.fighter"] = "Истребители",
        ["hotbuild.context.bomber"] = "Бомбардировщики",
        ["hotbuild.context.gunship"] = "Штурмовики",
        ["hotbuild.context.navy"] = "Флот",
        ["hotbuild.context.builder"] = "Строители",
        ["hotbuild.context.empty"] = "Ничего не выделено",
        ["hotbuild.context.acu"] = "ACU",
        ["hotbuild.context.sacu"] = "SACU",
        ["hotbuild.context.engineer"] = "Инженер",
        ["hotbuild.context.factory"] = "Завод",
        ["hotbuild.context.missiles"] = "Ракеты",
        ["hotbuild.context.transport"] = "Транспорт",
        ["hotbuild.context.silo_tactical"] = "ТМЛ",
        ["hotbuild.context.silo_nuclear"] = "Ядерка",
        ["hotbuild.context.mex"] = "Добытчики",
        ["hotbuild.context.scout"] = "Разведчики",
        ["hotbuild.context.other"] = "Остальные",
        ["hotbuild.action.select_acu.label"] = "Выбрать ACU и перейти к нему",
        ["hotbuild.action.select_acu_only.label"] = "Выбрать ACU",
        ["hotbuild.action.select_acu_double.label"] = "Выбрать ACU / переход, пока выбран",
        ["hotbuild.action.select_acu_double.description"] = "Выбирает ACU; пока он остаётся выделен, каждое нажатие перемещает к нему камеру.",
        ["hotbuild.action.goto_acu.label"] = "Перейти к ACU",
        ["hotbuild.action.select_engineer.label"] = "Ближайший свободный T1 инженер на экране",
        ["hotbuild.action.select_engineers.label"] = "Свободные инженеры на экране",
        ["hotbuild.action.select_scout.label"] = "Ближайший воздушный разведчик",
        ["hotbuild.action.select_transport.label"] = "Добавить ближайший свободный транспорт",
        ["hotbuild.action.select_transport_nearest.label"] = "Добавить ближайший свободный транспорт",
        ["hotbuild.action.select_transports_accumulate.label"] = "Последовательно добавлять ближайший свободный транспорт",
        ["hotbuild.action.select_transports_accumulate.description"] = "Сохраняет текущее выделение. Каждое нажатие добавляет ближайший свободный транспорт, который ещё не выбран.",
        ["hotbuild.action.select_all_idle_transports.label"] = "Добавить все свободные транспорты",
        ["hotbuild.action.select_all_idle_transports.description"] = "Сохраняет текущее выделение и добавляет все транспорты без приказов в очереди.",
        ["hotbuild.action.select_transport_double.label"] = "Один свободный транспорт / все, пока выбран",
        ["hotbuild.action.select_transport_double.description"] = "Выбирает один свободный транспорт; пока транспорт выделен, каждое нажатие выбирает все транспорты на карте.",
        ["hotbuild.action.select_radars.label"] = "Выбрать все радары",
        ["hotbuild.action.select_sensors.label"] = "Выбрать все сенсоры",
        ["hotbuild.action.select_all_scouts.label"] = "Воздушные разведчики на карте",
        ["hotbuild.action.select_scouts_screen.label"] = "Воздушные разведчики на экране",
        ["hotbuild.action.select_bombers.label"] = "Бомбардировщики на карте",
        ["hotbuild.action.select_bombers_screen.label"] = "Бомбардировщики на экране",
        ["hotbuild.action.select_fighters.label"] = "Истребители на карте",
        ["hotbuild.action.select_fighters_screen.label"] = "Истребители на экране",
        ["hotbuild.action.build_storage_nearest.label"] = "Обстроить мекс хранилищами",
        ["hotbuild.action.build_storage_nearest.description"] = "Сразу строит Storage вокруг ближайшей свободной mex в пределах 3 единиц от курсора выбранными инженерами, кроме ACU.",
        ["hotbuild.action.build_fabs_nearest.label"] = "Обстроить мекс массфабами",
        ["hotbuild.action.build_fabs_nearest.description"] = "Сразу строит Fabs вокруг ближайшей свободной mex в пределах 3 единиц от курсора выбранными инженерами T2/T3, кроме ACU.",
        ["hotbuild.action.select_gunships.label"] = "Штурмовики на карте",
        ["hotbuild.action.select_gunships_screen.label"] = "Штурмовики на экране",
        ["hotbuild.action.select_air_army_screen.label"] = "Вся авиация на экране",
        ["hotbuild.action.select_air_army_map.label"] = "Вся авиация на карте",
        ["hotbuild.action.select_land_army_screen.label"] = "Наземная армия на экране",
        ["hotbuild.action.select_land_army_map.label"] = "Наземная армия на карте",
        ["hotbuild.action.select_naval_army_screen.label"] = "Водные войска на экране",
        ["hotbuild.action.select_naval_army_map.label"] = "Водные войска на карте",
        ["hotbuild.action.select_experimentals.label"] = "Мобильные наземные экспериментальные юниты",
        ["hotbuild.action.select_satellites.label"] = "Выбрать спутники",
        ["hotbuild.action.select_land_experimentals.label"] = "Все наземные экспериментальные юниты",
        ["hotbuild.action.select_air_experimentals.label"] = "Все воздушные экспериментальные юниты",
        ["hotbuild.action.select_transport_screen.label"] = "Транспорт на экране",
        ["hotbuild.action.select_transport_map.label"] = "Транспорт на карте",
        ["hotbuild.action.select_engineers_t1.label"] = "Последовательно добавить инженеров T1",
        ["hotbuild.action.select_engineers_t2.label"] = "Последовательно добавить инженеров T2",
        ["hotbuild.action.select_engineers_t3.label"] = "Последовательно добавить инженеров T3",
        ["hotbuild.action.select_engineers_all.label"] = "Последовательно добавить инженеров всех уровней",
        ["hotbuild.action.select_idle_engineers_all.label"] = "Последовательно добавить свободных инженеров всех уровней",
        ["hotbuild.action.select_t3_artillery.label"] = "Мобильная T3 артиллерия на экране",
        ["hotbuild.action.select_t3_shields.label"] = "Мобильные щиты на экране",
        ["hotbuild.action.select_t3_stealth.label"] = "Мобильные стелс-генераторы на экране",
        ["hotbuild.action.select_t3_mml.label"] = "Мобильные MML на экране",
        ["hotbuild.action.select_tactical_silos.label"] = "Выбрать все TML",
        ["hotbuild.action.select_nuclear_silos.label"] = "Выбрать все ядерные шахты",
        ["hotbuild.action.select_land_factories_screen.label"] = "Все наземные заводы T1–T3 на экране",
        ["hotbuild.action.select_land_factories_map.label"] = "Все наземные заводы T1–T3 на карте",
        ["hotbuild.action.select_naval_factories_screen.label"] = "Все морские заводы T1–T3 на экране",
        ["hotbuild.action.select_naval_factories_map.label"] = "Все морские заводы T1–T3 на карте",
        ["hotbuild.action.select_air_factories_screen.label"] = "Все авиационные заводы T1–T3 на экране",
        ["hotbuild.action.select_air_factories_map.label"] = "Все авиационные заводы T1–T3 на карте",
        ["hotbuild.action.cycle_idle_factories.label"] = "Перебор простаивающих заводов",
        ["hotbuild.action.patrol.label"] = "Патруль",
        ["hotbuild.action.mode.label"] = "Режим огня",
        ["hotbuild.action.set_target_priority.label"] = "Приоритет цели по типу юнита под курсором",
        ["hotbuild.action.set_default_target_priority.label"] = "Сбросить приоритет целей",
        ["hotbuild.action.spreadattack.label"] = "Распределить приказы [Distribute orders]",
        ["hotbuild.action.copy_orders.label"] = "Скопировать приказы",
        ["hotbuild.action.load_transports.label"] = "Погрузить в транспорт [Load into transports]",
        ["hotbuild.action.split_layer.label"] = "Разделить выделение по типу (суша / флот / авиация)",
        ["hotbuild.action.split_tech.label"] = "Разделить выделение по уровню",
        ["hotbuild.action.split_into_groups_1.label"] = "Разделить выделение на группы по 1",
        ["hotbuild.action.split_into_groups_2.label"] = "Разделить выделение на группы по 2",
        ["hotbuild.action.split_into_groups_4.label"] = "Разделить выделение на группы по 4",
        ["hotbuild.action.split_into_groups_8.label"] = "Разделить выделение на группы по 8",
        ["hotbuild.action.split_into_groups_16.label"] = "Разделить выделение на группы по 16",
        ["hotbuild.action.split_next.label"] = "Следующая подгруппа",
        ["hotbuild.action.cycle_unit_types_in_sel.label"] = "Переключить сушу / флот / авиацию в выделении",
        ["hotbuild.action.suicide.label"] = "Самоуничтожение",
        ["hotbuild.action.kill_selected_units.label"] = "Самоуничтожение мгновенно",
        ["hotbuild.action.discharge.label"] = "Разрядить щиты",
        ["hotbuild.action.dock.label"] = "Заправка",
        ["hotbuild.action.ferry.label"] = "Паромный маршрут",
        ["hotbuild.action.dock_damaged.label"] = "Посадить повреждённые самолёты",
        ["hotbuild.action.dive.label"] = "Погрузиться / всплыть",
        ["hotbuild.action.dive_all.label"] = "Погрузить все подлодки",
        ["hotbuild.action.undive_all.label"] = "Всплыть всем подлодкам",
        ["hotbuild.action.repair.label"] = "Ремонт",
        ["hotbuild.action.capture.label"] = "Захват",
        ["hotbuild.action.cap.label"] = "Обстроить структуру",
        ["hotbuild.action.abort_navigation.label"] = "Прервать поиск пути [Interrupt pathfinding]",
        ["hotbuild.action.pause_unit.label"] = "Пауза",
        ["hotbuild.action.teleport.label"] = "ACU / SACU: телепорт",
        ["hotbuild.action.filter_highest_engineer_and_assist.label"] = "Оставить старших, остальные помогают",
        ["hotbuild.action.build_templates.label"] = "FAF: строительные шаблоны",
        ["hotbuild.action.build_templates.description"] = "Вызывает штатное действие FAF Templates для выбранного строителя.",
        ["hotbuild.action.upgrade_structure.label"] = "FAF: улучшить здание под курсором",
        ["hotbuild.action.upgrade_structure_pause.label"] = "Улучшить здание под курсором и поставить на паузу",
        ["hotbuild.action.create_template_factory.label"] = "Шаблон очереди с этого завода",
        ["hotbuild.action.fire_beetle_detonate.label"] = "Взорвать Fire Beetle",
        ["hotbuild.action.pause_unit_all.label"] = "Пауза всего выделения",
        ["hotbuild.action.unpause_unit_all.label"] = "Снять паузу со всего выделения",
        ["hotbuild.action.toggle_production.label"] = "Переключить производство",
        ["hotbuild.action.toggle_intel.label"] = "Переключить разведку",
        ["hotbuild.action.toggle_jamming.label"] = "Переключить глушение",
        ["hotbuild.action.toggle_cloak.label"] = "Переключить маскировку",
        ["hotbuild.action.toggle_all.label"] = "Переключить все функции",
        ["hotbuild.action.cycle_mex_screen.label"] = "Следующий добытчик на экране",
        ["hotbuild.action.cycle_mex_map.label"] = "Следующий добытчик на карте",
        ["hotbuild.action.upgrade_structure_under_cursor.label"] = "Улучшить здание под курсором",
        ["hotbuild.action.upgrade_mex_select_next.label"] = "Улучшить добытчик и выбрать ближайший следующий",
        ["hotbuild.action.upgrade_mex.label"] = "Улучшить выбранные добытчики",
        ["hotbuild.action.overcharge.label"] = "Overcharge",
        ["hotbuild.action.acu_tech.label"] = "ACU: улучшить инженерию",
        ["hotbuild.action.acu_ras.label"] = "ACU: улучшить производство ресурсов",
        ["hotbuild.action.acu_tele.label"] = "ACU: телепорт",
        ["hotbuild.action.acu_gun.label"] = "ACU: улучшить оружие",
        ["hotbuild.action.acu_nano.label"] = "ACU: улучшить защиту",
        ["hotbuild.action.acu_special.label"] = "ACU: специальное улучшение",
        ["hotbuild.action.sacu_tech.label"] = "SACU: улучшить инженерию",
        ["hotbuild.action.transport_order.label"] = "Перевозка",
        ["hotbuild.action.append_transport_cargo.label"] = "Отметить следующего юнита для высадки",
        ["hotbuild.action.append_transport_cargo.description"] = "Отмечает одного уже погруженного юнита для последующей выборочной высадки.",
        ["hotbuild.action.reclaim.label"] = "Реклейм",
        ["hotbuild.action.assist.label"] = "Помощь / охрана",
        ["hotbuild.action.move.label"] = "Движение",
        ["hotbuild.action.claret_order_reclaim.label"] = "Реклейм",
        ["hotbuild.action.claret_order_reclaim.description"] = "Включить режим реклейма, если он доступен для выбранных юнитов.",
        ["hotbuild.action.claret_order_assist.label"] = "Помощь / охрана",
        ["hotbuild.action.claret_order_assist.description"] = "Включить режим помощи или охраны, если он доступен для выбранных юнитов.",
        ["hotbuild.action.claret_order_move.label"] = "Движение",
        ["hotbuild.action.claret_order_move.description"] = "Включить режим движения, если он доступен для выбранных юнитов.",
        ["hotbuild.action.claret_strategic_rings_create.label"] = "Создать стратегические кольца",
        ["hotbuild.action.claret_strategic_rings_create.description"] = "Нарисовать доступные радиусы объекта под курсором.",
        ["hotbuild.action.claret_strategic_rings_vision.label"] = "Создать кольцо обзора",
        ["hotbuild.action.claret_strategic_rings_vision.description"] = "Нарисовать радиус обзора здания под курсором.",
        ["hotbuild.action.attack.label"] = "Атаковать цель",
        ["hotbuild.action.attack_move.label"] = "Атака с движением",
        ["hotbuild.action.smart_missile.label"] = "Запуск ракеты",
        ["hotbuild.action.nuke.label"] = "Запуск стратегической ракеты",
        ["hotbuild.action.tactical.label"] = "Запуск тактической ракеты",
        ["hotbuild.action.repeat_queue.label"] = "Повтор очереди",
        ["hotbuild.action.pause.label"] = "Пауза производства",
        ["hotbuild.action.shield.label"] = "Переключить щит",
        ["hotbuild.action.stealth.label"] = "Переключить скрытность",
        ["hotbuild.action.stop.label"] = "Остановить",
        ["hotbuild.action.soft_stop.label"] = "Мягкая остановка",
        ["hotbuild.action.remove_queue.label"] = "Удалить последний заказ завода",
        ["hotbuild.action.select_factory_level.label"] = "Все %s заводы T%s %s",
        ["hotbuild.domain.land"] = "наземные",
        ["hotbuild.domain.naval"] = "морские",
        ["hotbuild.domain.air"] = "авиационные",
        ["hotbuild.area.screen"] = "на экране",
        ["hotbuild.area.map"] = "на карте",
    },
}

Strings.en['hotbuild.section.title'] = 'Hotbuild'
Strings.ru['hotbuild.section.title'] = 'Hotbuild'
Strings.en['hotbuild.section.description'] = 'Keyboard, building, and multifunction bindings.'
Strings.ru['hotbuild.section.description'] = 'Клавиатура, бинды построек и мультифункциональные бинды.'
Strings.en['hotbuild.page.keyboard.title'] = 'Keyboard'
Strings.ru['hotbuild.page.keyboard.title'] = 'Клавиатура'
Strings.en['hotbuild.page.keyboard.description'] = 'Hotbuild actions and key combinations.'
Strings.ru['hotbuild.page.keyboard.description'] = 'Отдельные действия и сочетания клавиш Hotbuild.'
Strings.en['hotbuild.page.hotbuild.title'] = 'Hotbuild'
Strings.ru['hotbuild.page.hotbuild.title'] = 'Hotbuild'
Strings.en['hotbuild.page.hotbuild.description'] = 'Key combinations for buildings and unit production.'
Strings.ru['hotbuild.page.hotbuild.description'] = 'Сочетания клавиш для построек и производства юнитов.'
Strings.en['hotbuild.page.contexts.title'] = 'Multifunction'
Strings.ru['hotbuild.page.contexts.title'] = 'Мультифункциональные'
Strings.en['hotbuild.page.contexts.description'] = 'Create actions for different selection contexts.'
Strings.ru['hotbuild.page.contexts.description'] = 'Создание действий для разных контекстов выделения.'

Strings.en['hotbuild.common.close'] = 'Close'; Strings.ru['hotbuild.common.close'] = 'Закрыть'
Strings.en['hotbuild.common.cancel'] = 'Cancel'; Strings.ru['hotbuild.common.cancel'] = 'Отмена'
Strings.en['hotbuild.common.save'] = 'Save'; Strings.ru['hotbuild.common.save'] = 'Сохранить'
Strings.en['hotbuild.common.save_continue'] = 'Save and continue'; Strings.ru['hotbuild.common.save_continue'] = 'Сохранить и продолжить'
Strings.en['hotbuild.common.discard'] = 'Do not save'; Strings.ru['hotbuild.common.discard'] = 'Не сохранять'
Strings.en['hotbuild.common.delete'] = 'Delete'; Strings.ru['hotbuild.common.delete'] = 'Удалить'
Strings.en['hotbuild.common.new'] = 'New'; Strings.ru['hotbuild.common.new'] = 'Новый'
Strings.en['hotbuild.common.yes'] = 'Yes'; Strings.ru['hotbuild.common.yes'] = 'Да'
Strings.en['hotbuild.common.no'] = 'No'; Strings.ru['hotbuild.common.no'] = 'Нет'
Strings.en['hotbuild.common.done'] = 'Done'; Strings.ru['hotbuild.common.done'] = 'Готово'
Strings.en['hotbuild.common.understood'] = 'Got it'; Strings.ru['hotbuild.common.understood'] = 'Понятно'
Strings.en['hotbuild.common.save_failed'] = 'Could not save.'; Strings.ru['hotbuild.common.save_failed'] = 'Не удалось сохранить.'
Strings.en['hotbuild.common.saved'] = 'Saved.'; Strings.ru['hotbuild.common.saved'] = 'Сохранено.'
Strings.en['hotbuild.common.unsaved'] = 'Changes have not been saved.'; Strings.ru['hotbuild.common.unsaved'] = 'Изменения не сохранены.'
Strings.en['hotbuild.common.no_changes'] = 'There are no changes to save.'; Strings.ru['hotbuild.common.no_changes'] = 'Изменений для сохранения нет.'
Strings.en['hotbuild.common.unsaved_title'] = 'Unsaved changes'; Strings.ru['hotbuild.common.unsaved_title'] = 'Несохранённые изменения'
Strings.en['hotbuild.common.save_before_leave'] = 'Save changes before leaving?'; Strings.ru['hotbuild.common.save_before_leave'] = 'Сохранить изменения перед переходом?'
Strings.en['hotbuild.common.discarded_retry'] = 'Draft discarded. Repeat the navigation or close action.'; Strings.ru['hotbuild.common.discarded_retry'] = 'Черновик отброшен. Повторите переход или закрытие.'
Strings.en['hotbuild.common.save_draft_tooltip'] = 'Save draft'; Strings.ru['hotbuild.common.save_draft_tooltip'] = 'Сохранить черновик'
Strings.en['hotbuild.common.validate_draft_tooltip'] = 'Check and save changes before leaving.'; Strings.ru['hotbuild.common.validate_draft_tooltip'] = 'Проверить и сохранить изменения перед переходом.'
Strings.en['hotbuild.common.create_or_select'] = 'Create or select a binding.'; Strings.ru['hotbuild.common.create_or_select'] = 'Создайте или выберите бинд.'
Strings.en['hotbuild.common.name_ascii'] = 'Binding name: use English letters, digits, and ASCII punctuation only.'; Strings.ru['hotbuild.common.name_ascii'] = 'Название бинда: только английские буквы, цифры и знаки ASCII.'
Strings.en['hotbuild.common.used_keys'] = 'Keys: %s'; Strings.ru['hotbuild.common.used_keys'] = 'Клавиши: %s'
Strings.en['hotbuild.common.unavailable'] = 'Unavailable: %s'; Strings.ru['hotbuild.common.unavailable'] = 'Недоступно: %s'
Strings.en['hotbuild.common.empty_cell'] = 'Empty cell'; Strings.ru['hotbuild.common.empty_cell'] = 'Пустая ячейка'
Strings.en['hotbuild.editor.conflict_title'] = 'Cannot combine'; Strings.ru['hotbuild.editor.conflict_title'] = 'Нельзя совместить'
Strings.en['hotbuild.editor.create_new'] = 'New Hotbuild'; Strings.ru['hotbuild.editor.create_new'] = 'Новый хотбилд'
Strings.en['hotbuild.editor.buildings'] = 'Buildings'; Strings.ru['hotbuild.editor.buildings'] = 'Постройки'
Strings.en['hotbuild.editor.build_order_hint'] = 'Higher rows take priority · Right-click to clear a cell'; Strings.ru['hotbuild.editor.build_order_hint'] = 'Приоритет сверху вниз · ПКМ — очистить ячейку'
Strings.en['hotbuild.editor.move_row_up'] = 'Move row up'; Strings.ru['hotbuild.editor.move_row_up'] = 'Переместить строку вверх'
Strings.en['hotbuild.editor.move_row_down'] = 'Move row down'; Strings.ru['hotbuild.editor.move_row_down'] = 'Переместить строку вниз'
Strings.en['hotbuild.editor.unit_orders'] = 'Unit orders'; Strings.ru['hotbuild.editor.unit_orders'] = 'Заказ юнитов'
Strings.en['hotbuild.overview.buildings'] = 'All buildings'; Strings.ru['hotbuild.overview.buildings'] = 'Все постройки'
Strings.en['hotbuild.overview.units'] = 'All units'; Strings.ru['hotbuild.overview.units'] = 'Все юниты'
Strings.en['hotbuild.overview.free'] = 'Not in presets · %d'; Strings.ru['hotbuild.overview.free'] = 'Не в наборах · %d'
Strings.en['hotbuild.overview.assigned'] = 'In presets · %d'; Strings.ru['hotbuild.overview.assigned'] = 'В наборах · %d'
Strings.en['hotbuild.overview.preset'] = 'Preset'; Strings.ru['hotbuild.overview.preset'] = 'Набор'
Strings.en['hotbuild.overview.tier'] = 'Tech level'; Strings.ru['hotbuild.overview.tier'] = 'Уровень'
Strings.en['hotbuild.overview.factory'] = 'Factory type'; Strings.ru['hotbuild.overview.factory'] = 'Тип завода'
Strings.en['hotbuild.overview.no_key'] = 'No key'; Strings.ru['hotbuild.overview.no_key'] = 'Без клавиши'
Strings.en['hotbuild.overview.draft'] = 'Draft'; Strings.ru['hotbuild.overview.draft'] = 'Черновик'
Strings.en['hotbuild.overview.other'] = 'Other'; Strings.ru['hotbuild.overview.other'] = 'Прочее'
Strings.en['hotbuild.overview.search'] = 'Name, ID, preset or key'; Strings.ru['hotbuild.overview.search'] = 'Название, ID, набор или клавиша'
Strings.en['hotbuild.overview.empty'] = 'No matches'; Strings.ru['hotbuild.overview.empty'] = 'Ничего не найдено'
Strings.en['hotbuild.overview.none'] = 'No items in presets yet'; Strings.ru['hotbuild.overview.none'] = 'В наборах пока ничего нет'
Strings.en['hotbuild.overview.all_used'] = 'All items are in presets'; Strings.ru['hotbuild.overview.all_used'] = 'Все объекты уже в наборах'
Strings.en['hotbuild.overview.hint'] = 'Only direct assignments count. Each item counts once, even if several presets use it.'
Strings.ru['hotbuild.overview.hint'] = 'Учитываются только прямые назначения. Если объект есть в нескольких наборах, он считается один раз.'
Strings.en['hotbuild.editor.bindings'] = 'Bindings'; Strings.ru['hotbuild.editor.bindings'] = 'Бинды'
Strings.en['hotbuild.editor.no_bindings'] = 'No bindings'; Strings.ru['hotbuild.editor.no_bindings'] = 'Нет биндов'
Strings.en['hotbuild.editor.template'] = 'TEMPLATE'; Strings.ru['hotbuild.editor.template'] = 'ШАБЛОН'
Strings.en['hotbuild.editor.template_count'] = '▧ TEMPLATE · %s buildings'; Strings.ru['hotbuild.editor.template_count'] = '▧ ШАБЛОН · %s построек'
Strings.en['hotbuild.editor.unit_template_count'] = '▧ UNIT TEMPLATE · %s units'; Strings.ru['hotbuild.editor.unit_template_count'] = '▧ ШАБЛОН ЮНИТОВ · %s юнитов'
Strings.en['hotbuild.editor.choose_object'] = 'Choose an item · %s%s'; Strings.ru['hotbuild.editor.choose_object'] = 'Выберите объект · %s%s'
Strings.en['hotbuild.editor.tier_hint'] = 'T1 → T2 → T3; sorted by role within each tier'; Strings.ru['hotbuild.editor.tier_hint'] = 'T1 → T2 → T3; внутри уровня — по назначению'
Strings.en['hotbuild.editor.gate_hint'] = 'Select one SACU for this faction'; Strings.ru['hotbuild.editor.gate_hint'] = 'Выберите одного SACU для этой фракции'
Strings.en['hotbuild.editor.unavailable'] = 'Unavailable: %s'; Strings.ru['hotbuild.editor.unavailable'] = 'Недоступно: %s'
Strings.en['hotbuild.editor.empty'] = 'Empty cell'; Strings.ru['hotbuild.editor.empty'] = 'Пустая ячейка'
Strings.en['hotbuild.editor.picker.templates'] = 'Build templates'; Strings.ru['hotbuild.editor.picker.templates'] = 'Шаблоны строительства'
Strings.en['hotbuild.editor.picker.unit_templates'] = 'Unit templates'; Strings.ru['hotbuild.editor.picker.unit_templates'] = 'Шаблоны юнитов'
Strings.en['hotbuild.editor.picker.production'] = 'Production'; Strings.ru['hotbuild.editor.picker.production'] = 'Производство'
Strings.en['hotbuild.editor.picker.economy'] = 'Economy'; Strings.ru['hotbuild.editor.picker.economy'] = 'Экономика'
Strings.en['hotbuild.editor.picker.defense'] = 'Defense'; Strings.ru['hotbuild.editor.picker.defense'] = 'Оборона'
Strings.en['hotbuild.editor.picker.other_buildings'] = 'Other buildings'; Strings.ru['hotbuild.editor.picker.other_buildings'] = 'Другие постройки'
Strings.en['hotbuild.editor.picker.units'] = 'Units'; Strings.ru['hotbuild.editor.picker.units'] = 'Юниты'
Strings.en['hotbuild.editor.status.incompatible'] = 'Could not finish navigation: %s'; Strings.ru['hotbuild.editor.status.incompatible'] = 'Не удалось завершить переход: %s'
Strings.en['hotbuild.editor.status.delete_confirm'] = 'Press × again to delete “%s”.'; Strings.ru['hotbuild.editor.status.delete_confirm'] = 'Повторно нажмите ×, чтобы удалить «%s».'
Strings.en['hotbuild.editor.status.delete_confirm_keys'] = 'Press × again to delete “%s” and its assignments: %s'; Strings.ru['hotbuild.editor.status.delete_confirm_keys'] = 'Повторно нажмите ×, чтобы удалить «%s» и назначения: %s'
Strings.en['hotbuild.problems.summary'] = 'Damaged records: %d — %s'; Strings.ru['hotbuild.problems.summary'] = 'Повреждённых записей: %d — %s'
Strings.en['hotbuild.editor.status.deleted'] = 'Binding deleted.'; Strings.ru['hotbuild.editor.status.deleted'] = 'Бинд удалён.'
Strings.en['hotbuild.editor.status.new_binding'] = 'New binding'; Strings.ru['hotbuild.editor.status.new_binding'] = 'New binding'
Strings.en['hotbuild.editor.status.legacy_action'] = 'The old binding contains an action or an unknown item.'; Strings.ru['hotbuild.editor.status.legacy_action'] = 'Старый бинд содержит действие или неизвестный объект.'
Strings.en['hotbuild.editor.status.legacy_duplicate'] = 'The old binding contains duplicate units at one tech level or an unsupported item.'; Strings.ru['hotbuild.editor.status.legacy_duplicate'] = 'Старый бинд содержит повторный юнит одного уровня или неподдерживаемый объект.'
Strings.en['hotbuild.editor.status.legacy_unsupported'] = 'The old binding contains an unsupported item.'; Strings.ru['hotbuild.editor.status.legacy_unsupported'] = 'Старый бинд содержит неподдерживаемый объект.'
Strings.en['hotbuild.editor.status.legacy_grid'] = 'The old binding cannot be represented safely in the grid.'; Strings.ru['hotbuild.editor.status.legacy_grid'] = 'Старый бинд нельзя безопасно представить в сетке.'
Strings.en['hotbuild.editor.status.legacy_order'] = 'The old binding order cannot be transferred safely to the grid.'; Strings.ru['hotbuild.editor.status.legacy_order'] = 'Порядок старого бинда нельзя безопасно перенести в сетку.'
Strings.en['hotbuild.editor.status.create_binding'] = 'Create a new binding.'; Strings.ru['hotbuild.editor.status.create_binding'] = 'Создайте новый бинд.'
Strings.en['hotbuild.editor.status.invalid_name'] = 'Use English letters, digits, and ASCII punctuation only.'; Strings.ru['hotbuild.editor.status.invalid_name'] = 'Только английские буквы, цифры и знаки ASCII.'
Strings.en['hotbuild.editor.status.save_or_confirm'] = 'Save changes first or confirm switching.'; Strings.ru['hotbuild.editor.status.save_or_confirm'] = 'Сначала сохраните изменения или переключитесь с подтверждением.'
Strings.en['hotbuild.editor.status.save_no_changes'] = 'There are no changes to save.'; Strings.ru['hotbuild.editor.status.save_no_changes'] = 'Изменений для сохранения нет.'
Strings.en['hotbuild.editor.status.validate_failed'] = 'Could not check compatibility.'; Strings.ru['hotbuild.editor.status.validate_failed'] = 'Не удалось проверить совместимость.'
Strings.en['hotbuild.editor.status.saved_hint'] = 'Saved. Assign a key on the Keyboard page.'; Strings.ru['hotbuild.editor.status.saved_hint'] = 'Сохранено. Назначьте клавишу на вкладке «Клавиатура».'
Strings.en['hotbuild.editor.binding'] = 'Binding'; Strings.ru['hotbuild.editor.binding'] = 'Бинд'
Strings.en['hotbuild.editor.name'] = 'Name'; Strings.ru['hotbuild.editor.name'] = 'Название'
Strings.en['hotbuild.editor.delete_binding'] = 'Delete binding'; Strings.ru['hotbuild.editor.delete_binding'] = 'Удалить бинд'
Strings.en['hotbuild.editor.status.duplicate_used'] = 'This item is already used in another row.'; Strings.ru['hotbuild.editor.status.duplicate_used'] = 'Этот объект уже используется в другом ряду.'
Strings.en['hotbuild.editor.status.selected_variants'] = 'Selected. Matching variants found: %s/4.'; Strings.ru['hotbuild.editor.status.selected_variants'] = 'Выбрано. Найдено аналогов: %s/4.'
Strings.en['hotbuild.domain_header.land'] = 'Land'; Strings.ru['hotbuild.domain_header.land'] = 'Наземные'
Strings.en['hotbuild.domain_header.air'] = 'Air'; Strings.ru['hotbuild.domain_header.air'] = 'Авиация'
Strings.en['hotbuild.domain_header.naval'] = 'Naval'; Strings.ru['hotbuild.domain_header.naval'] = 'Флот'
Strings.en['hotbuild.domain_header.gate'] = 'Gates'; Strings.ru['hotbuild.domain_header.gate'] = 'Врата'

Strings.en['hotbuild.keyboard.instructions'] = 'Left-click to assign, right-click to clear. Ctrl, Shift, and Alt show combinations.'; Strings.ru['hotbuild.keyboard.instructions'] = 'ЛКМ — назначить, ПКМ — снять назначение. Ctrl, Shift и Alt показывают сочетания.'
Strings.en['hotbuild.action.faf_upgrade_selected.label'] = 'Upgrade selected structures'; Strings.ru['hotbuild.action.faf_upgrade_selected.label'] = 'Улучшить выбранные здания'
Strings.en['hotbuild.action.select_faf_air.label'] = 'FAF · Mobile aircraft without engineers'; Strings.ru['hotbuild.action.select_faf_air.label'] = 'FAF · Мобильная авиация без инженеров'
Strings.en['hotbuild.action.select_faf_land.label'] = 'FAF · Mobile land army without engineers'; Strings.ru['hotbuild.action.select_faf_land.label'] = 'FAF · Наземные войска без инженеров'
Strings.en['hotbuild.action.select_faf_naval.label'] = 'FAF · Mobile navy without engineers'; Strings.ru['hotbuild.action.select_faf_naval.label'] = 'FAF · Флот без инженеров'
Strings.en['hotbuild.action.select_faf_land_screen.label'] = 'FAF · Land army on screen without engineers'; Strings.ru['hotbuild.action.select_faf_land_screen.label'] = 'FAF · Войска на экране без инженеров'
Strings.en['hotbuild.action.select_faf_air_screen.label'] = 'FAF · All mobile aircraft on screen'; Strings.ru['hotbuild.action.select_faf_air_screen.label'] = 'FAF · Вся мобильная авиация на экране'
Strings.en['hotbuild.action.select_faf_all.label'] = 'FAF · All units'; Strings.ru['hotbuild.action.select_faf_all.label'] = 'FAF · Все юниты'
Strings.en['hotbuild.action.select_faf_screen.label'] = 'FAF · All units on screen'; Strings.ru['hotbuild.action.select_faf_screen.label'] = 'FAF · Все юниты на экране'
Strings.en['hotbuild.action.select_faf_factory_screen.label'] = 'FAF · Factories on screen'; Strings.ru['hotbuild.action.select_faf_factory_screen.label'] = 'FAF · Заводы на экране'
Strings.en['hotbuild.action.select_faf_factory.label'] = 'FAF · Nearest factory'; Strings.ru['hotbuild.action.select_faf_factory.label'] = 'FAF · Ближайший завод'
Strings.en['hotbuild.action.select_faf_land_factory.label'] = 'FAF · Nearest land factory'; Strings.ru['hotbuild.action.select_faf_land_factory.label'] = 'FAF · Ближайший наземный завод'
Strings.en['hotbuild.action.select_faf_air_factory.label'] = 'FAF · Nearest air factory'; Strings.ru['hotbuild.action.select_faf_air_factory.label'] = 'FAF · Ближайший авиазавод'
Strings.en['hotbuild.action.select_faf_naval_factory.label'] = 'FAF · Nearest naval factory'; Strings.ru['hotbuild.action.select_faf_naval_factory.label'] = 'FAF · Ближайшая верфь'
Strings.en['hotbuild.action.select_faf_mobile_factory_screen.label'] = 'FAF · Mobile factories on screen'; Strings.ru['hotbuild.action.select_faf_mobile_factory_screen.label'] = 'FAF · Мобильные заводы на экране'
Strings.en['hotbuild.action.select_faf_mobile_factory.label'] = 'FAF · Nearest mobile factory'; Strings.ru['hotbuild.action.select_faf_mobile_factory.label'] = 'FAF · Ближайший мобильный завод'
Strings.en['hotbuild.action.select_faf_land_factories.label'] = 'FAF · All land factories'; Strings.ru['hotbuild.action.select_faf_land_factories.label'] = 'FAF · Все наземные заводы'
Strings.en['hotbuild.action.select_faf_air_factories.label'] = 'FAF · All air factories'; Strings.ru['hotbuild.action.select_faf_air_factories.label'] = 'FAF · Все авиазаводы'
Strings.en['hotbuild.action.select_faf_naval_factories.label'] = 'FAF · All naval factories'; Strings.ru['hotbuild.action.select_faf_naval_factories.label'] = 'FAF · Все верфи'
Strings.en['hotbuild.action.select_faf_engineers.label'] = 'FAF · All engineers'; Strings.ru['hotbuild.action.select_faf_engineers.label'] = 'FAF · Все инженеры'
Strings.en['hotbuild.action.select_faf_engineers_screen.label'] = 'FAF · All engineers on screen'; Strings.ru['hotbuild.action.select_faf_engineers_screen.label'] = 'FAF · Все инженеры на экране'
Strings.en['hotbuild.action.select_faf_idle_engineers_screen.label'] = 'FAF · Idle engineers on screen'; Strings.ru['hotbuild.action.select_faf_idle_engineers_screen.label'] = 'FAF · Свободные инженеры на экране'
Strings.en['hotbuild.action.select_faf_engineers_t1.label'] = 'FAF · All T1 land engineers'; Strings.ru['hotbuild.action.select_faf_engineers_t1.label'] = 'FAF · Все наземные инженеры T1'
Strings.en['hotbuild.action.select_faf_idle_engineer.label'] = 'FAF · Nearest idle engineer'; Strings.ru['hotbuild.action.select_faf_idle_engineer.label'] = 'FAF · Ближайший свободный инженер'
Strings.en['hotbuild.action.select_faf_idle_engineer_t1.label'] = 'FAF · Nearest idle T1 engineer'; Strings.ru['hotbuild.action.select_faf_idle_engineer_t1.label'] = 'FAF · Ближайший свободный инженер T1'
Strings.en['hotbuild.action.select_faf_goto_engineer.label'] = 'FAF · Go to nearest idle engineer'; Strings.ru['hotbuild.action.select_faf_goto_engineer.label'] = 'FAF · Перейти к ближайшему свободному инженеру'
Strings.en['hotbuild.action.select_faf_idle_air_scouts.label'] = 'FAF · Idle air scouts'; Strings.ru['hotbuild.action.select_faf_idle_air_scouts.label'] = 'FAF · Свободные авиаразведчики'
Strings.en['hotbuild.action.select_faf_idle_air_scout.label'] = 'FAF · Nearest idle air scout'; Strings.ru['hotbuild.action.select_faf_idle_air_scout.label'] = 'FAF · Ближайший свободный авиаразведчик'
Strings.en['hotbuild.action.select_faf_mex.label'] = 'FAF · All mass extractors'; Strings.ru['hotbuild.action.select_faf_mex.label'] = 'FAF · Все экстракторы массы'
Strings.en['hotbuild.action.select_faf_idle_mex_screen.label'] = 'FAF · Idle extractors on screen'; Strings.ru['hotbuild.action.select_faf_idle_mex_screen.label'] = 'FAF · Свободные экстракторы на экране'
Strings.en['hotbuild.action.select_faf_torpedo_bombers.label'] = 'FAF · Torpedo bombers'; Strings.ru['hotbuild.action.select_faf_torpedo_bombers.label'] = 'FAF · Торпедоносцы'
Strings.en['hotbuild.action.select_faf_tml.label'] = 'FAF · All tactical launchers'; Strings.ru['hotbuild.action.select_faf_tml.label'] = 'FAF · Все тактические ракетные установки'
Strings.en['hotbuild.action.select_faf_drones.label'] = 'FAF · Station drones'; Strings.ru['hotbuild.action.select_faf_drones.label'] = 'FAF · Дроны станций'
Strings.en['hotbuild.action.select_faf_stations.label'] = 'FAF · T2 drone stations'; Strings.ru['hotbuild.action.select_faf_stations.label'] = 'FAF · Станции дронов T2'
Strings.en['hotbuild.action.select_faf_air_exp.label'] = 'FAF · All air experimentals'; Strings.ru['hotbuild.action.select_faf_air_exp.label'] = 'FAF · Все воздушные эксперименты'
Strings.en['hotbuild.action.select_faf_subs.label'] = 'FAF · Anti-navy submarines'; Strings.ru['hotbuild.action.select_faf_subs.label'] = 'FAF · Противокорабельные подлодки'
Strings.en['hotbuild.action.select_faf_land_exp.label'] = 'FAF · Direct fire land experimentals'; Strings.ru['hotbuild.action.select_faf_land_exp.label'] = 'FAF · Наземные эксперименты прямого огня'
Strings.en['hotbuild.action.select_faf_artillery.label'] = 'FAF · Land indirect fire'; Strings.ru['hotbuild.action.select_faf_artillery.label'] = 'FAF · Наземная артиллерия'
Strings.en['hotbuild.action.select_faf_direct.label'] = 'FAF · Land direct fire without engineers'; Strings.ru['hotbuild.action.select_faf_direct.label'] = 'FAF · Прямой огонь без инженеров'
Strings.en['hotbuild.action.select_faf_battleships.label'] = 'FAF · Battleships'; Strings.ru['hotbuild.action.select_faf_battleships.label'] = 'FAF · Линкоры'
Strings.en['hotbuild.action.select_faf_similar.label'] = 'FAF · Expand selection by type'; Strings.ru['hotbuild.action.select_faf_similar.label'] = 'FAF · Расширить выделение по типам'
Strings.en['hotbuild.action.select_faf_similar_units.label'] = 'FAF · Similar units'; Strings.ru['hotbuild.action.select_faf_similar_units.label'] = 'FAF · Похожие юниты'
Strings.en['hotbuild.action.select_faf_cycle_engineers.label'] = 'FAF · Cycle engineers'; Strings.ru['hotbuild.action.select_faf_cycle_engineers.label'] = 'FAF · Перебор инженеров'
Strings.en['hotbuild.action.select_faf_idle_engineer_no_acu.label'] = 'FAF · Nearest idle engineer except ACU'; Strings.ru['hotbuild.action.select_faf_idle_engineer_no_acu.label'] = 'FAF · Ближайший свободный инженер без ACU'
Strings.en['hotbuild.action.select_faf_idle_mex.label'] = 'FAF · Nearest idle extractor of lowest tech'; Strings.ru['hotbuild.action.select_faf_idle_mex.label'] = 'FAF · Ближайший свободный экстрактор низшего уровня'
Strings.en['hotbuild.action.select_faf_upgrading_mex.label'] = 'FAF · Upgrading extractors'; Strings.ru['hotbuild.action.select_faf_upgrading_mex.label'] = 'FAF · Улучшаемые экстракторы'
Strings.en['hotbuild.action.select_faf_building_engineers.label'] = 'FAF · Engineers building now'; Strings.ru['hotbuild.action.select_faf_building_engineers.label'] = 'FAF · Занятые строительством инженеры'
Strings.en['hotbuild.action.select_faf_building_engineers_screen.label'] = 'FAF · Building engineers on screen'; Strings.ru['hotbuild.action.select_faf_building_engineers_screen.label'] = 'FAF · Занятые строительством инженеры на экране'
Strings.en['hotbuild.action.select_faf_consumers.label'] = 'FAF · Resource consumers'; Strings.ru['hotbuild.action.select_faf_consumers.label'] = 'FAF · Потребители ресурсов'
Strings.en['hotbuild.action.select_faf_consumers_screen.label'] = 'FAF · Resource consumers on screen'; Strings.ru['hotbuild.action.select_faf_consumers_screen.label'] = 'FAF · Потребители ресурсов на экране'
Strings.en['hotbuild.action.select_faf_next_land_factory.label'] = 'FAF · Next land factory'; Strings.ru['hotbuild.action.select_faf_next_land_factory.label'] = 'FAF · Следующий наземный завод'
Strings.en['hotbuild.action.select_faf_next_air_factory.label'] = 'FAF · Next air factory'; Strings.ru['hotbuild.action.select_faf_next_air_factory.label'] = 'FAF · Следующий авиазавод'
Strings.en['hotbuild.action.select_faf_next_naval_factory.label'] = 'FAF · Next naval factory'; Strings.ru['hotbuild.action.select_faf_next_naval_factory.label'] = 'FAF · Следующая верфь'
Strings.en['hotbuild.action.select_faf_air_no_transport.label'] = 'FAF · Aircraft without transports'; Strings.ru['hotbuild.action.select_faf_air_no_transport.label'] = 'FAF · Авиация без транспортов'
Strings.en['hotbuild.action.select_faf_air_transport.label'] = 'FAF · Air transports'; Strings.ru['hotbuild.action.select_faf_air_transport.label'] = 'FAF · Воздушные транспорты'
Strings.en['hotbuild.action.select_faf_naval_no_sonar.label'] = 'FAF · Navy without mobile sonar'; Strings.ru['hotbuild.action.select_faf_naval_no_sonar.label'] = 'FAF · Флот без мобильных сонаров'
Strings.en['hotbuild.action.select_faf_surface_bombers.label'] = 'FAF · Surface bombers'; Strings.ru['hotbuild.action.select_faf_surface_bombers.label'] = 'FAF · Бомбардировщики по наземным целям'
Strings.en['hotbuild.action.faf_cycle_fire.label'] = 'FAF · Cycle fire mode'; Strings.ru['hotbuild.action.faf_cycle_fire.label'] = 'FAF · Сменить режим огня'
Strings.en['hotbuild.action.faf_tactical.label'] = 'FAF · Launch tactical missile'; Strings.ru['hotbuild.action.faf_tactical.label'] = 'FAF · Пуск тактической ракеты'
Strings.en['hotbuild.action.faf_nuke.label'] = 'FAF · Launch nuclear missile'; Strings.ru['hotbuild.action.faf_nuke.label'] = 'FAF · Пуск ядерной ракеты'
Strings.en['hotbuild.action.faf_context_templates.label'] = 'FAF · Cycle context templates'; Strings.ru['hotbuild.action.faf_context_templates.label'] = 'FAF · Перебрать контекстные шаблоны'
Strings.en['hotbuild.action.faf_temporary_template.label'] = 'FAF · Use or create temporary template'; Strings.ru['hotbuild.action.faf_temporary_template.label'] = 'FAF · Применить или создать временный шаблон'
Strings.en['hotbuild.action.faf_create_template.label'] = 'FAF · Create building template'; Strings.ru['hotbuild.action.faf_create_template.label'] = 'FAF · Создать шаблон строительства'
Strings.en['hotbuild.action.faf_create_factory_template.label'] = 'FAF · Create factory queue template'; Strings.ru['hotbuild.action.faf_create_factory_template.label'] = 'FAF · Создать шаблон очереди завода'
Strings.en['hotbuild.action.faf_reset_priority.label'] = 'FAF · Reset target priorities'; Strings.ru['hotbuild.action.faf_reset_priority.label'] = 'FAF · Сбросить приоритеты целей'
Strings.en['hotbuild.action.faf_cycle_types.label'] = 'FAF · Cycle selected unit types'; Strings.ru['hotbuild.action.faf_cycle_types.label'] = 'FAF · Перебрать типы выделенных юнитов'
Strings.en['hotbuild.action.faf_hard_move.label'] = 'FAF · Toggle hard move'; Strings.ru['hotbuild.action.faf_hard_move.label'] = 'FAF · Переключить принудительное движение'
Strings.en['hotbuild.action.faf_upgrade.label'] = 'FAF · Upgrade structure'; Strings.ru['hotbuild.action.faf_upgrade.label'] = 'FAF · Улучшить здание'
Strings.en['hotbuild.action.faf_upgrade_pause.label'] = 'FAF · Upgrade and pause'; Strings.ru['hotbuild.action.faf_upgrade_pause.label'] = 'FAF · Улучшить и приостановить'
Strings.en['hotbuild.action.faf_build_mode.label'] = 'FAF · Toggle build mode'; Strings.ru['hotbuild.action.faf_build_mode.label'] = 'FAF · Переключить режим строительства'
Strings.en['hotbuild.action.faf_assist.label'] = 'FAF · Distribute support units'; Strings.ru['hotbuild.action.faf_assist.label'] = 'FAF · Распределить помощников'
Strings.en['hotbuild.action.faf_cap.label'] = 'FAF · Cap structure'; Strings.ru['hotbuild.action.faf_cap.label'] = 'FAF · Обстроить здание'
Strings.en['hotbuild.action.faf_cap_shift.label'] = 'FAF · Cap structure with Shift'; Strings.ru['hotbuild.action.faf_cap_shift.label'] = 'FAF · Обстроить здание с Shift'
Strings.en['hotbuild.action.faf_dock.label'] = 'FAF · Dock aircraft'; Strings.ru['hotbuild.action.faf_dock.label'] = 'FAF · Посадить авиацию'
Strings.en['hotbuild.action.faf_dock_shift.label'] = 'FAF · Dock aircraft with Shift'; Strings.ru['hotbuild.action.faf_dock_shift.label'] = 'FAF · Посадить авиацию с Shift'
Strings.en['hotbuild.action.faf_dock_damaged_shift.label'] = 'FAF · Dock damaged aircraft with Shift'; Strings.ru['hotbuild.action.faf_dock_damaged_shift.label'] = 'FAF · Посадить повреждённую авиацию с Shift'
Strings.en['hotbuild.action.faf_load_clear.label'] = 'FAF · Load transports and clear orders'; Strings.ru['hotbuild.action.faf_load_clear.label'] = 'FAF · Погрузить в транспорты и очистить очередь'
Strings.en['hotbuild.action.priority_common.label'] = 'Prioritize target category'
Strings.ru['hotbuild.action.priority_common.label'] = 'Приоритет категории цели'
Strings.en['hotbuild.action.priority_exact.label'] = 'Prioritize exact unit type'
Strings.ru['hotbuild.action.priority_exact.label'] = 'Приоритет точного типа цели'
Strings.en['hotbuild.action.priority_evo.label'] = 'Evo · %s'
Strings.ru['hotbuild.action.priority_evo.label'] = 'Evo · %s'
Strings.en['hotbuild.transfer.lock'] = 'Hotbuild locks the whole mixed group. UI Party unlocks it.'
Strings.ru['hotbuild.transfer.lock'] = 'Hotbuild блокирует всю смешанную группу. UI Party снимает блокировку.'
Strings.en['hotbuild.transfer.evo'] = 'Requires Target Priorities Evo'
Strings.ru['hotbuild.transfer.evo'] = 'Нужен Target Priorities Evo'
Strings.en['hotbuild.transfer.priorityFallback'] = 'Without STP, use FAF categories'
Strings.ru['hotbuild.transfer.priorityFallback'] = 'Без STP — категории FAF'
Strings.en['hotbuild.transfer.priorityDouble'] = 'Same type within 1 s'
Strings.ru['hotbuild.transfer.priorityDouble'] = 'Тот же тип за 1 с'
Strings.en['hotbuild.backup.title'] = 'Gameplay backup'
Strings.ru['hotbuild.backup.title'] = 'Резервная копия'
Strings.en['hotbuild.backup.scope'] = 'Save key bindings, Claret and ReUI Hotbuild sets, building templates and factory queues.'
Strings.ru['hotbuild.backup.scope'] = 'Сохраните бинды, наборы Claret и ReUI Hotbuild, шаблоны построек и заводских очередей.'
Strings.en['hotbuild.backup.mods'] = 'Game settings, mod options and scripts are excluded. Mod actions still need their original mods.'
Strings.ru['hotbuild.backup.mods'] = 'Без настроек игры, параметров модов и скриптов. Для команд сторонних модов нужны сами моды.'
Strings.en['hotbuild.backup.save'] = 'Paste the copied code into a text file and save it outside Game.prefs. Keep the original file until tested.'
Strings.ru['hotbuild.backup.save'] = 'Вставьте код в текстовый файл и сохраните его. Оставьте старый Game.prefs до проверки восстановления.'
Strings.en['hotbuild.backup.copy'] = 'Copy backup code'
Strings.ru['hotbuild.backup.copy'] = 'Скопировать код'
Strings.en['hotbuild.backup.copied'] = 'Copied %s characters. Save them in a text file.'
Strings.ru['hotbuild.backup.copied'] = 'Скопировано символов — %s. Вставьте код в файл и сохраните его.'
Strings.en['hotbuild.backup.exportError'] = 'Could not export. Check your sets, templates and keys.'
Strings.ru['hotbuild.backup.exportError'] = 'Ошибка копирования. Проверьте наборы, шаблоны и бинды.'
Strings.en['hotbuild.backup.copyError'] = 'Clipboard unavailable. No backup was saved.'
Strings.ru['hotbuild.backup.copyError'] = 'Буфер обмена недоступен. Копия не создана.'
Strings.en['hotbuild.backup.paste'] = 'Restore from a saved code (Ctrl+V)'
Strings.ru['hotbuild.backup.paste'] = 'Восстановление из сохранённого кода (Ctrl+V)'
Strings.en['hotbuild.backup.warning'] = 'Restoring replaces all listed data in the current profile. Make a separate copy first.'
Strings.ru['hotbuild.backup.warning'] = 'Восстановление заменит перечисленные данные текущего профиля. Сначала сохраните свою копию.'
Strings.en['hotbuild.backup.restart'] = 'Restore at the end of a game. Restart FAF before editing keys or templates again.'
Strings.ru['hotbuild.backup.restart'] = 'Восстанавливайте в конце партии. До следующего запуска игры не меняйте бинды и шаблоны.'
Strings.en['hotbuild.backup.check'] = 'Check code'
Strings.ru['hotbuild.backup.check'] = 'Проверить код'
Strings.en['hotbuild.backup.clear'] = 'Clear'
Strings.ru['hotbuild.backup.clear'] = 'Очистить'
Strings.en['hotbuild.backup.restore'] = 'Replace and restore'
Strings.ru['hotbuild.backup.restore'] = 'Заменить и восстановить'
Strings.en['hotbuild.backup.invalid'] = 'Invalid or incomplete code. Check that you pasted the entire line.'
Strings.ru['hotbuild.backup.invalid'] = 'Неполный или неверный код. Убедитесь, что вставили строку целиком.'
Strings.en['hotbuild.backup.counts'] = 'Assignments %s   ·   Sets %s   ·   Building templates %s'
Strings.ru['hotbuild.backup.counts'] = 'Назначений %s   ·   Наборов %s   ·   Шаблонов построек %s'
Strings.en['hotbuild.backup.queues'] = '   ·   Factory queues %s'
Strings.ru['hotbuild.backup.queues'] = '   ·   Заводских очередей %s'
Strings.en['hotbuild.backup.blocked'] = 'Restore in a live session. Restart after restoring.'
Strings.ru['hotbuild.backup.blocked'] = 'Восстановление доступно в игре. После него перезапустите игру.'
Strings.en['hotbuild.backup.done'] = 'Restored. Restart the game now to load your keys and templates.'
Strings.ru['hotbuild.backup.done'] = 'Копия восстановлена. Перезапустите игру, чтобы загрузить бинды и шаблоны.'
Strings.en['hotbuild.backup.reverted'] = 'Save failed. Previous data restored.'
Strings.ru['hotbuild.backup.reverted'] = 'Ошибка записи. Прежние данные восстановлены.'
Strings.en['hotbuild.backup.uncertain'] = 'Restore failed. Check Game.prefs before making changes and restart the game.'
Strings.ru['hotbuild.backup.uncertain'] = 'Ошибка восстановления. Проверьте Game.prefs перед изменениями и перезапустите игру.'
Strings.en['hotbuild.action.select_idle_factories.label'] = 'All idle factories'
Strings.ru['hotbuild.action.select_idle_factories.label'] = 'Все свободные заводы'
Strings.en['hotbuild.action.claret_select_locked.label'] = 'Select all units locked in Claret'
Strings.ru['hotbuild.action.claret_select_locked.label'] = 'Выбрать всех заблокированных в Claret юнитов'
Strings.en['hotbuild.action.select_nearest_fighter.label'] = 'Nearest fighter'
Strings.ru['hotbuild.action.select_nearest_fighter.label'] = 'Ближайший истребитель'
Strings.en['hotbuild.action.select_nearest_bomber.label'] = 'Nearest bomber'
Strings.ru['hotbuild.action.select_nearest_bomber.label'] = 'Ближайший бомбардировщик'
Strings.en['hotbuild.action.attack_reclaim.label'] = 'Attack move for reclaim'
Strings.ru['hotbuild.action.attack_reclaim.label'] = 'Атакующее движение для реклейма'
Strings.en['hotbuild.action.camera_save.label'] = 'Save camera position %s'
Strings.ru['hotbuild.action.camera_save.label'] = 'Сохранить позицию камеры %s'
Strings.en['hotbuild.action.camera_recall.label'] = 'Restore camera position %s'
Strings.ru['hotbuild.action.camera_recall.label'] = 'Вернуться к позиции камеры %s'
Strings.en['hotbuild.action.camera_previous.label'] = 'Previous camera position'
Strings.ru['hotbuild.action.camera_previous.label'] = 'Предыдущая позиция камеры'
Strings.en['hotbuild.action.priority_import_ACU.label'] = 'Target priority · ACU'
Strings.ru['hotbuild.action.priority_import_ACU.label'] = 'Приоритет цели · ACU'
Strings.en['hotbuild.action.priority_import_Engies.label'] = 'Target priority · Engineers'
Strings.ru['hotbuild.action.priority_import_Engies.label'] = 'Приоритет цели · Инженеры'
Strings.en['hotbuild.action.priority_import_Mex.label'] = 'Target priority · Mass extractors'
Strings.ru['hotbuild.action.priority_import_Mex.label'] = 'Приоритет цели · Экстракторы массы'
Strings.en['hotbuild.action.priority_import_Units.label'] = 'Target priority · Mobile forces'
Strings.ru['hotbuild.action.priority_import_Units.label'] = 'Приоритет цели · Мобильная армия'
Strings.en['hotbuild.action.priority_import_Power.label'] = 'Target priority · Power generators'
Strings.ru['hotbuild.action.priority_import_Power.label'] = 'Приоритет цели · Генераторы'
Strings.en['hotbuild.action.priority_import_PD.label'] = 'Target priority · Point defense'
Strings.ru['hotbuild.action.priority_import_PD.label'] = 'Приоритет цели · Турели'
Strings.en['hotbuild.action.priority_import_Shields.label'] = 'Target priority · Shields'
Strings.ru['hotbuild.action.priority_import_Shields.label'] = 'Приоритет цели · Щиты'
Strings.en['hotbuild.action.priority_import_EXP.label'] = 'Target priority · Experimentals'
Strings.ru['hotbuild.action.priority_import_EXP.label'] = 'Приоритет цели · Экспериментальные юниты'
Strings.en['hotbuild.action.priority_import_Arty.label'] = 'Target priority · Artillery'
Strings.ru['hotbuild.action.priority_import_Arty.label'] = 'Приоритет цели · Артиллерия'
Strings.en['hotbuild.action.priority_import_Fighters.label'] = 'Target priority · Fighters'
Strings.ru['hotbuild.action.priority_import_Fighters.label'] = 'Приоритет цели · Истребители'
Strings.en['hotbuild.action.priority_import_SMD.label'] = 'Target priority · Strategic missile defense'
Strings.ru['hotbuild.action.priority_import_SMD.label'] = 'Приоритет цели · Стратегическая ПРО'
Strings.en['hotbuild.action.priority_import_Gunship.label'] = 'Target priority · Gunships'
Strings.ru['hotbuild.action.priority_import_Gunship.label'] = 'Приоритет цели · Штурмовики'
Strings.en['hotbuild.action.priority_import_Naval.label'] = 'Target priority · Ships'
Strings.ru['hotbuild.action.priority_import_Naval.label'] = 'Приоритет цели · Флот'
Strings.en['hotbuild.action.priority_import_Bships.label'] = 'Target priority · Battleships'
Strings.ru['hotbuild.action.priority_import_Bships.label'] = 'Приоритет цели · Линкоры'
Strings.en['hotbuild.action.priority_import_Destros.label'] = 'Target priority · Destroyers'
Strings.ru['hotbuild.action.priority_import_Destros.label'] = 'Приоритет цели · Эсминцы'
Strings.en['hotbuild.transfer.source'] = 'Current binding / note'
Strings.ru['hotbuild.transfer.source'] = 'Сейчас / примечание'
Strings.en['hotbuild.transfer.airScout'] = 'Nearest scout / sensors'
Strings.ru['hotbuild.transfer.airScout'] = 'Разведчик / радары'
Strings.en['hotbuild.transfer.fighter'] = 'Nearest fighter / shields'
Strings.ru['hotbuild.transfer.fighter'] = 'Истребитель / щиты'
Strings.en['hotbuild.transfer.bomber'] = 'Nearest bomber / TMD'
Strings.ru['hotbuild.transfer.bomber'] = 'Бомбардировщик / ПРО'
Strings.en['hotbuild.transfer.launch'] = 'Missile / attack move / attack'
Strings.ru['hotbuild.transfer.launch'] = 'Ракета / атака-движение / атака'
Strings.en['hotbuild.transfer.transportOC'] = 'Transport / overcharge / repeat'
Strings.ru['hotbuild.transfer.transportOC'] = 'Транспорт / перегрузка / повтор'
Strings.en['hotbuild.transfer.camera'] = 'FAF camera slots'
Strings.ru['hotbuild.transfer.camera'] = 'Позиции камеры FAF'
Strings.en['hotbuild.transfer.stockGroup'] = 'Uses the default FAF build group'
Strings.ru['hotbuild.transfer.stockGroup'] = 'Стандартный набор построек FAF'
Strings.en['hotbuild.transfer.customSensors'] = 'Replace custom set with FAF Sensors'
Strings.ru['hotbuild.transfer.customSensors'] = 'Заменить свой набор на Sensors из FAF'
Strings.en['hotbuild.transfer.stp'] = 'Without STP, use FAF categories'
Strings.ru['hotbuild.transfer.stp'] = 'При отключении STP — категории FAF'
Strings.en['hotbuild.transfer.priorityPortable'] = 'Without Evo, use a standard category. Custom filters do not carry over.'
Strings.ru['hotbuild.transfer.priorityPortable'] = 'Без Evo — обычная категория. Свои фильтры не переносятся.'
Strings.en['hotbuild.transfer.recovered'] = 'Inferred from a saved ID. Check the action before including it.'
Strings.ru['hotbuild.transfer.recovered'] = 'Определено по сохранённому ID. Проверьте действие.'
Strings.en['hotbuild.transfer.needsMod'] = 'Requires the original mod'
Strings.ru['hotbuild.transfer.needsMod'] = 'Требуется исходный мод'
Strings.en['hotbuild.transfer.lockRoster'] = 'Only Hotbuild locks are used. Existing locks are not imported.'
Strings.ru['hotbuild.transfer.lockRoster'] = 'Только блокировки Hotbuild. Текущие блокировки не переносятся.'
Strings.en['hotbuild.transfer.dependencies'] = 'Keys at risk if mods are disabled — %s. Review highlighted rows on both tabs.'
Strings.ru['hotbuild.transfer.dependencies'] = 'От модов могут зависеть бинды (%s). Перед отключением проверьте выделенные строки на обеих вкладках.'
Strings.en['hotbuild.transfer.doneMods'] = 'Imported %s keys. Check %s remaining shortcuts before disabling mods.'
Strings.ru['hotbuild.transfer.doneMods'] = 'Перенесено клавиш — %s. Перед отключением модов проверьте выделенные бинды (%s).'
Strings.en['hotbuild.transfer.title'] = 'Import my hotkeys'
Strings.ru['hotbuild.transfer.title'] = 'Перенести мои бинды'
Strings.en['hotbuild.transfer.warning'] = 'Back up Game.prefs before importing. An error could erase your hotkeys.'
Strings.ru['hotbuild.transfer.warning'] = 'Сначала сделайте копию Game.prefs. При ошибке переноса вы можете потерять бинды.'
Strings.en['hotbuild.transfer.summary'] = 'Shortcuts to transfer: %s. New sets: %s. Unchanged: %s. Review the list before importing.'
Strings.ru['hotbuild.transfer.summary'] = 'Биндов для переноса: %s. Новых наборов: %s. Без изменений: %s. Проверьте список перед переносом.'
Strings.en['hotbuild.transfer.rules'] = 'One unit per press even with Shift. Skipping a key includes its automatic shortcuts. Hover for details.'
Strings.ru['hotbuild.transfer.rules'] = 'По одному юниту даже с Shift. Пропуск клавиши касается и её автосочетаний. Подробности при наведении.'
Strings.en['hotbuild.transfer.review'] = 'Active keys take priority. Old sets stay saved. Review optional imports under Unchanged.'
Strings.ru['hotbuild.transfer.review'] = 'Приоритет у активных клавиш. Прежние наборы сохранятся. Дополнительный перенос — в «Без изменений».'
Strings.en['hotbuild.transfer.detach'] = 'Unbind'
Strings.ru['hotbuild.transfer.detach'] = 'Снять'
Strings.en['hotbuild.transfer.omit'] = 'Without'
Strings.ru['hotbuild.transfer.omit'] = 'Без'
Strings.en['hotbuild.transfer.skipped'] = 'Skipped'
Strings.ru['hotbuild.transfer.skipped'] = 'Пропущено'
Strings.en['hotbuild.transfer.beetle'] = 'Excludes Fire Beetles'
Strings.ru['hotbuild.transfer.beetle'] = 'Кроме жуков Fire Beetle'
Strings.en['hotbuild.transfer.skip'] = 'Skip'
Strings.ru['hotbuild.transfer.skip'] = 'Пропустить'
Strings.en['hotbuild.transfer.include'] = 'Include'
Strings.ru['hotbuild.transfer.include'] = 'Перенести'
Strings.en['hotbuild.transfer.chord'] = 'Key'
Strings.ru['hotbuild.transfer.chord'] = 'Клавиша'
Strings.en['hotbuild.faf.before'] = 'Current assignment'
Strings.ru['hotbuild.faf.before'] = 'Сейчас'
Strings.en['hotbuild.faf.after'] = 'New assignment'
Strings.ru['hotbuild.faf.after'] = 'После применения'
Strings.en['hotbuild.transfer.apply'] = 'Backed up, import now'
Strings.ru['hotbuild.transfer.apply'] = 'Копия есть, перенести'
Strings.en['hotbuild.transfer.changes'] = 'Changes'
Strings.ru['hotbuild.transfer.changes'] = 'Изменения'
Strings.en['hotbuild.transfer.kept'] = 'Unchanged'
Strings.ru['hotbuild.transfer.kept'] = 'Без изменений'
Strings.en['hotbuild.transfer.reason'] = 'Why it stays unchanged'
Strings.ru['hotbuild.transfer.reason'] = 'Почему без изменений'
Strings.en['hotbuild.transfer.conflict'] = 'Conflicting or saved assignment'
Strings.ru['hotbuild.transfer.conflict'] = 'Конфликт или сохранённый бинд Claret'
Strings.en['hotbuild.transfer.existing'] = 'Already assigned in Claret'
Strings.ru['hotbuild.transfer.existing'] = 'Уже назначено в Claret'
Strings.en['hotbuild.transfer.modifier'] = 'Modifier without a key'
Strings.ru['hotbuild.transfer.modifier'] = 'Только модификаторы'
Strings.en['hotbuild.transfer.invalid'] = 'Cannot convert the entire set'
Strings.ru['hotbuild.transfer.invalid'] = 'Нельзя перенести весь набор'
Strings.en['hotbuild.transfer.unknown'] = 'Missing command or set'
Strings.ru['hotbuild.transfer.unknown'] = 'Нет команды или состава набора'
Strings.en['hotbuild.transfer.native'] = 'Keep original command'
Strings.ru['hotbuild.transfer.native'] = 'Остаётся исходная команда'
Strings.en['hotbuild.transfer.done'] = 'Imported %s keys. Kept %s original shortcuts.'
Strings.ru['hotbuild.transfer.done'] = 'Перенесено клавиш: %s. Сохранено исходных назначений: %s.'
Strings.en['hotbuild.transfer.current'] = 'No further hotkeys can be transferred.'
Strings.ru['hotbuild.transfer.current'] = 'Больше нет доступных для переноса назначений.'
Strings.en['hotbuild.transfer.full'] = 'Not enough room for all sets. Each list has a limit of 64.'
Strings.ru['hotbuild.transfer.full'] = 'Недостаточно места для всех наборов. Лимит каждого списка — 64.'
Strings.en['hotbuild.transfer.changed'] = 'The profile changed. Open the import preview again.'
Strings.ru['hotbuild.transfer.changed'] = 'Профиль изменился. Откройте перенос заново и проверьте список.'
Strings.en['hotbuild.transfer.damaged'] = 'Check damaged sets and keyboard assignments before importing.'
Strings.ru['hotbuild.transfer.damaged'] = 'Перед переносом проверьте повреждённые наборы и бинды.'
Strings.en['hotbuild.transfer.unavailable'] = 'Could not read the current hotkeys. Nothing changed.'
Strings.ru['hotbuild.transfer.unavailable'] = 'Не удалось прочитать текущие бинды. Изменений нет.'
Strings.en['hotbuild.faf.restore_error'] = 'Could not restore all assignments after a save error. Check your presets and keys.'
Strings.ru['hotbuild.faf.restore_error'] = 'После ошибки сохранения не удалось восстановить все назначения. Проверьте наборы и клавиши.'
Strings.en['hotbuild.keyboard.group.selection'] = 'Unit selection'; Strings.ru['hotbuild.keyboard.group.selection'] = 'Выбор юнитов'
Strings.en['hotbuild.keyboard.picker.factories'] = 'Factories'; Strings.ru['hotbuild.keyboard.picker.factories'] = 'Заводы'
Strings.en['hotbuild.keyboard.picker.air'] = 'Air'; Strings.ru['hotbuild.keyboard.picker.air'] = 'Авиация'
Strings.en['hotbuild.keyboard.picker.land'] = 'Land'; Strings.ru['hotbuild.keyboard.picker.land'] = 'Наземные'
Strings.en['hotbuild.keyboard.picker.naval'] = 'Navy'; Strings.ru['hotbuild.keyboard.picker.naval'] = 'Флот'
Strings.en['hotbuild.keyboard.picker.builders'] = 'Builders'; Strings.ru['hotbuild.keyboard.picker.builders'] = 'Строители'
Strings.en['hotbuild.keyboard.picker.other'] = 'Other'; Strings.ru['hotbuild.keyboard.picker.other'] = 'Прочее'
Strings.en['hotbuild.keyboard.picker.claret'] = 'Claret'; Strings.ru['hotbuild.keyboard.picker.claret'] = 'Claret'
Strings.en['hotbuild.keyboard.picker.faf'] = 'FAF'; Strings.ru['hotbuild.keyboard.picker.faf'] = 'FAF'
Strings.en['hotbuild.keyboard.picker.exclusive'] = 'Exclusives'; Strings.ru['hotbuild.keyboard.picker.exclusive'] = 'Эксклюзив'
Strings.en['hotbuild.keyboard.native.regular'] = 'Standard'; Strings.ru['hotbuild.keyboard.native.regular'] = 'Основные'
Strings.en['hotbuild.keyboard.native.technical'] = 'Technical'; Strings.ru['hotbuild.keyboard.native.technical'] = 'Технические'
Strings.en['hotbuild.keyboard.native.advanced'] = 'Advanced orders'; Strings.ru['hotbuild.keyboard.native.advanced'] = 'Дополнительные приказы'
Strings.en['hotbuild.keyboard.native.hint'] = 'FAF uses the whole shortcut. Assign Shift variants separately.'
Strings.ru['hotbuild.keyboard.native.hint'] = 'FAF займёт всё сочетание. Вариант с Shift назначьте отдельно.'
Strings.en['hotbuild.keyboard.preset.replace'] = 'Replace the building preset on this shortcut?'
Strings.ru['hotbuild.keyboard.preset.replace'] = 'Заменить строительный пресет на этом сочетании?'
Strings.en['hotbuild.keyboard.native.replace'] = 'The FAF command will replace all assignments on this shortcut.'
Strings.ru['hotbuild.keyboard.native.replace'] = 'Команда FAF заменит все назначения на этом сочетании.'
Strings.en['hotbuild.keyboard.native.unavailable'] = 'Could not load the FAF command list.'
Strings.ru['hotbuild.keyboard.native.unavailable'] = 'Не удалось загрузить список команд FAF.'
Strings.en['hotbuild.keyboard.picker.exclusive_build'] = 'Mex construction'; Strings.ru['hotbuild.keyboard.picker.exclusive_build'] = 'Обстройка мексов'
Strings.en['hotbuild.keyboard.picker.exclusive_ping'] = 'Pings'; Strings.ru['hotbuild.keyboard.picker.exclusive_ping'] = 'Пинги'
Strings.en['hotbuild.keyboard.picker.exclusive_rings'] = 'Range rings'; Strings.ru['hotbuild.keyboard.picker.exclusive_rings'] = 'Радиусы'
Strings.en['hotbuild.keyboard.colors.setting'] = 'Key colors'; Strings.ru['hotbuild.keyboard.colors.setting'] = 'Цвета клавиш'
Strings.en['hotbuild.keyboard.colors.short.building'] = 'Build'; Strings.ru['hotbuild.keyboard.colors.short.building'] = 'Строительный'
Strings.en['hotbuild.keyboard.colors.short.action'] = 'Action'; Strings.ru['hotbuild.keyboard.colors.short.action'] = 'Действие'
Strings.en['hotbuild.keyboard.colors.short.composite'] = 'Multi'; Strings.ru['hotbuild.keyboard.colors.short.composite'] = 'Мульт.'
Strings.en['hotbuild.keyboard.colors.short.exclusive'] = 'Exclusive'; Strings.ru['hotbuild.keyboard.colors.short.exclusive'] = 'Эксклюзив'
Strings.en['hotbuild.keyboard.colors.short.mixed'] = 'Mixed'; Strings.ru['hotbuild.keyboard.colors.short.mixed'] = 'Смеш.'
Strings.en['hotbuild.keyboard.colors.short.groups'] = 'Groups'; Strings.ru['hotbuild.keyboard.colors.short.groups'] = 'Группы'
Strings.en['hotbuild.keyboard.colors.short.camera'] = 'Camera'; Strings.ru['hotbuild.keyboard.colors.short.camera'] = 'Камера'
Strings.en['hotbuild.keyboard.colors.short.interface'] = 'Interface'; Strings.ru['hotbuild.keyboard.colors.short.interface'] = 'Интерфейс'
Strings.en['hotbuild.keyboard.colors.short.communication'] = 'Chat & pings'; Strings.ru['hotbuild.keyboard.colors.short.communication'] = 'Связь'
Strings.en['hotbuild.keyboard.colors.short.game'] = 'Game'; Strings.ru['hotbuild.keyboard.colors.short.game'] = 'Игра'
Strings.en['hotbuild.keyboard.colors.short.system'] = 'System'; Strings.ru['hotbuild.keyboard.colors.short.system'] = 'Система'
Strings.en['hotbuild.keyboard.colors.short.foreign'] = 'FAF'; Strings.ru['hotbuild.keyboard.colors.short.foreign'] = 'FAF'
Strings.en['hotbuild.keyboard.colors.save_error'] = 'Could not save key colors.'; Strings.ru['hotbuild.keyboard.colors.save_error'] = 'Не удалось сохранить цвета клавиш.'
Strings.en['hotbuild.keyboard.colors.restore_error'] = 'Could not restore the key color preference.'; Strings.ru['hotbuild.keyboard.colors.restore_error'] = 'Не удалось восстановить настройку цветов.'
Strings.en['hotbuild.keyboard.colors.core_required'] = 'Key colors need a newer Claret Core.'; Strings.ru['hotbuild.keyboard.colors.core_required'] = 'Для цветов нужна новая версия Claret Core.'
Strings.en['hotbuild.keyboard.colors.kind.building'] = 'Type: building'; Strings.ru['hotbuild.keyboard.colors.kind.building'] = 'Тип: стройка'
Strings.en['hotbuild.keyboard.colors.kind.action'] = 'Type: action'; Strings.ru['hotbuild.keyboard.colors.kind.action'] = 'Тип: действие'
Strings.en['hotbuild.keyboard.colors.kind.composite'] = 'Type: multifunction'; Strings.ru['hotbuild.keyboard.colors.kind.composite'] = 'Тип: мультифункциональное'
Strings.en['hotbuild.keyboard.colors.kind.exclusive'] = 'Type: Claret exclusive'; Strings.ru['hotbuild.keyboard.colors.kind.exclusive'] = 'Тип: эксклюзив Claret'
Strings.en['hotbuild.keyboard.colors.kind.groups'] = 'Type: control group'; Strings.ru['hotbuild.keyboard.colors.kind.groups'] = 'Тип: группа управления'
Strings.en['hotbuild.keyboard.colors.kind.camera'] = 'Type: camera'; Strings.ru['hotbuild.keyboard.colors.kind.camera'] = 'Тип: камера'
Strings.en['hotbuild.keyboard.colors.kind.interface'] = 'Type: interface'; Strings.ru['hotbuild.keyboard.colors.kind.interface'] = 'Тип: интерфейс'
Strings.en['hotbuild.keyboard.colors.kind.communication'] = 'Type: chat and map pings'; Strings.ru['hotbuild.keyboard.colors.kind.communication'] = 'Тип: чат и метки на карте'
Strings.en['hotbuild.keyboard.colors.kind.game'] = 'Type: game controls'; Strings.ru['hotbuild.keyboard.colors.kind.game'] = 'Тип: управление игрой'
Strings.en['hotbuild.keyboard.colors.kind.system'] = 'Type: system and debug'; Strings.ru['hotbuild.keyboard.colors.kind.system'] = 'Тип: система и отладка'
Strings.en['hotbuild.keyboard.group.split'] = 'Split selection'; Strings.ru['hotbuild.keyboard.group.split'] = 'Разделение выделения'
Strings.en['hotbuild.keyboard.group.acu'] = 'ACU and abilities'; Strings.ru['hotbuild.keyboard.group.acu'] = 'ACU и способности'
Strings.en['hotbuild.keyboard.group.transport'] = 'Transport'; Strings.ru['hotbuild.keyboard.group.transport'] = 'Транспорт'
Strings.en['hotbuild.keyboard.group.build'] = 'Building and production'; Strings.ru['hotbuild.keyboard.group.build'] = 'Строительство и производство'
Strings.en['hotbuild.keyboard.group.toggle'] = 'Modes and toggles'; Strings.ru['hotbuild.keyboard.group.toggle'] = 'Режимы и переключатели'
Strings.en['hotbuild.keyboard.group.orders'] = 'Orders and other'; Strings.ru['hotbuild.keyboard.group.orders'] = 'Приказы и прочее'
Strings.en['hotbuild.keyboard.group.communication'] = 'Communication'
Strings.ru['hotbuild.keyboard.group.communication'] = 'Коммуникация'
Strings.en['hotbuild.action.ping_marker.label'] = 'Text marker'
Strings.ru['hotbuild.action.ping_marker.label'] = 'Текстовая метка'
Strings.en['hotbuild.action.ping_object_marker.label'] = 'Static marker for unit under cursor'
Strings.ru['hotbuild.action.ping_object_marker.label'] = 'Статическая метка объекта под курсором'
Strings.en['hotbuild.action.claret_selection_lock.label'] = 'Lock / unlock selected units'
Strings.ru['hotbuild.action.claret_selection_lock.label'] = 'Заблокировать / разблокировать выделенных юнитов'
Strings.en['hotbuild.action.claret_selection_lock_hover.label'] = 'Lock / unlock unit under cursor'
Strings.ru['hotbuild.action.claret_selection_lock_hover.label'] = 'Заблокировать / разблокировать юнита под курсором'
Strings.en['hotbuild.selection_lock.standalone'] = 'The cursor lock action requires its own key'
Strings.ru['hotbuild.selection_lock.standalone'] = 'Для блокировки под курсором нужна отдельная клавиша'
Strings.en['hotbuild.selection_lock.delis'] = 'Unavailable while Delis Better Selection Control is active'
Strings.ru['hotbuild.selection_lock.delis'] = 'Недоступно, пока включён Delis Better Selection Control'
Strings.en['hotbuild.selection_lock.unavailable'] = 'Selection lock is unavailable in this match'
Strings.ru['hotbuild.selection_lock.unavailable'] = 'Блокировка выделения недоступна в этом матче'
Strings.en['hotbuild.action.ping_alert.label'] = 'Alert ping'
Strings.ru['hotbuild.action.ping_alert.label'] = 'Пинг тревоги'
Strings.en['hotbuild.action.ping_move.label'] = 'Move ping'
Strings.ru['hotbuild.action.ping_move.label'] = 'Пинг движения'
Strings.en['hotbuild.action.ping_attack.label'] = 'Attack ping'
Strings.ru['hotbuild.action.ping_attack.label'] = 'Пинг атаки'
Strings.en['hotbuild.keyboard.group.air'] = 'Air'; Strings.ru['hotbuild.keyboard.group.air'] = 'Авиация'
Strings.en['hotbuild.keyboard.legacy'] = ' · obsolete assignment'; Strings.ru['hotbuild.keyboard.legacy'] = ' · старое назначение'
Strings.en['hotbuild.keyboard.building'] = 'Building: %s'; Strings.ru['hotbuild.keyboard.building'] = 'Стройка: %s'
Strings.en['hotbuild.keyboard.actions'] = 'Actions: %s'; Strings.ru['hotbuild.keyboard.actions'] = 'Действия: %s'
Strings.en['hotbuild.keyboard.occupied'] = ' · Occupied: %s'; Strings.ru['hotbuild.keyboard.occupied'] = ' · Занято: %s'
Strings.en['hotbuild.keyboard.repeat'] = 'Repeat: %s'; Strings.ru['hotbuild.keyboard.repeat'] = 'Повтор: %s'
Strings.en['hotbuild.keyboard.no_assignment'] = 'No assignment'; Strings.ru['hotbuild.keyboard.no_assignment'] = 'Нет назначения'
Strings.en['hotbuild.keyboard.assign'] = 'Assign: %s%s'; Strings.ru['hotbuild.keyboard.assign'] = 'Назначить: %s%s'
Strings.en['hotbuild.keyboard.empty'] = 'empty'; Strings.ru['hotbuild.keyboard.empty'] = 'пусто'
Strings.en['hotbuild.keyboard.double_press'] = 'Double press'; Strings.ru['hotbuild.keyboard.double_press'] = 'Двойное нажатие'
Strings.en['hotbuild.keyboard.choose_double'] = 'Choose an action for the second press:'; Strings.ru['hotbuild.keyboard.choose_double'] = 'Выберите действие для повторного нажатия:'
Strings.en['hotbuild.keyboard.double_saved'] = 'Double press saved.'; Strings.ru['hotbuild.keyboard.double_saved'] = 'Двойное нажатие сохранено.'
Strings.en['hotbuild.keyboard.double_disabled'] = 'Double press disabled.'; Strings.ru['hotbuild.keyboard.double_disabled'] = 'Двойное нажатие отключено.'
Strings.en['hotbuild.keyboard.no_repeat'] = 'No repeat'; Strings.ru['hotbuild.keyboard.no_repeat'] = 'Без повтора'
Strings.en['hotbuild.keyboard.empty_slot'] = 'The slot is already empty.'; Strings.ru['hotbuild.keyboard.empty_slot'] = 'Слот уже пуст.'
Strings.en['hotbuild.keyboard.assignment_cleared'] = 'Assignment cleared.'; Strings.ru['hotbuild.keyboard.assignment_cleared'] = 'Назначение снято.'
Strings.en['hotbuild.keyboard.clear_building'] = 'Clear building'; Strings.ru['hotbuild.keyboard.clear_building'] = 'Снять стройку'
Strings.en['hotbuild.keyboard.clear_actions'] = 'Clear actions'; Strings.ru['hotbuild.keyboard.clear_actions'] = 'Снять действия'
Strings.en['hotbuild.keyboard.set_double'] = 'Double press…'; Strings.ru['hotbuild.keyboard.set_double'] = 'Двойное нажатие…'
Strings.en['hotbuild.keyboard.bindings'] = 'Bindings'; Strings.ru['hotbuild.keyboard.bindings'] = 'Бинды'
Strings.en['hotbuild.keyboard.multifunction'] = 'Multifunction'; Strings.ru['hotbuild.keyboard.multifunction'] = 'Мультифункциональные'
Strings.en['hotbuild.keyboard.hotbuild_preset'] = 'Hotbuild preset'; Strings.ru['hotbuild.keyboard.hotbuild_preset'] = 'HotBuild пресет'
Strings.en['hotbuild.keyboard.old'] = '[OLD] '; Strings.ru['hotbuild.keyboard.old'] = '[СТАРЫЙ] '
Strings.en['hotbuild.keyboard.link_assignments'] = 'Link assignments?'; Strings.ru['hotbuild.keyboard.link_assignments'] = 'Связать назначения?'
Strings.en['hotbuild.keyboard.reassign'] = 'Reassign?'; Strings.ru['hotbuild.keyboard.reassign'] = 'Хотите переназначить?'
Strings.en['hotbuild.keyboard.combination_busy'] = 'Combination is occupied.'; Strings.ru['hotbuild.keyboard.combination_busy'] = 'Сочетание занято.'
Strings.en['hotbuild.keyboard.set_connected'] = 'The set will be linked to the preset.'; Strings.ru['hotbuild.keyboard.set_connected'] = 'Набор будет подключён к пресету.'
Strings.en['hotbuild.keyboard.link_for_combo'] = 'The link applies to this key combination.'; Strings.ru['hotbuild.keyboard.link_for_combo'] = 'Связь задаётся для этого сочетания клавиш.'
Strings.en['hotbuild.keyboard.link'] = 'Link'; Strings.ru['hotbuild.keyboard.link'] = 'Связать'
Strings.en['hotbuild.keyboard.reassign_button'] = 'Reassign'; Strings.ru['hotbuild.keyboard.reassign_button'] = 'Переназначить'
Strings.en['hotbuild.keyboard.empty_list'] = 'List is empty'; Strings.ru['hotbuild.keyboard.empty_list'] = 'Список пуст'
Strings.en['hotbuild.keyboard.of'] = 'of'; Strings.ru['hotbuild.keyboard.of'] = 'из'
Strings.en['hotbuild.keyboard.legend'] = 'Filled cells have an assignment. The tooltip shows the selected combination.'; Strings.ru['hotbuild.keyboard.legend'] = 'Закрашена — сочетание занято. Подсказка показывает выбранное сочетание.'
Strings.en['hotbuild.keyboard.no_assignment_here'] = 'This combination has no assignment.'; Strings.ru['hotbuild.keyboard.no_assignment_here'] = 'На этом сочетании нет назначения.'
Strings.en['hotbuild.keyboard.assignments_cleared'] = 'Assignments cleared.'; Strings.ru['hotbuild.keyboard.assignments_cleared'] = 'Назначения сняты.'
Strings.en['hotbuild.keyboard.claret_hotbuild'] = 'Claret Hotbuild'; Strings.ru['hotbuild.keyboard.claret_hotbuild'] = 'Claret Hotbuild'
Strings.en['hotbuild.keyboard.claret_bind'] = 'Claret action'; Strings.ru['hotbuild.keyboard.claret_bind'] = 'Действие Claret'
Strings.en['hotbuild.keyboard.claret_multi'] = 'Claret multifunction'; Strings.ru['hotbuild.keyboard.claret_multi'] = 'Мультифункциональный бинд Claret'
Strings.en['hotbuild.keyboard.action'] = 'Action: %s'; Strings.ru['hotbuild.keyboard.action'] = 'Действие: %s'
Strings.en['hotbuild.keyboard.contexts'] = 'Available for: %s'; Strings.ru['hotbuild.keyboard.contexts'] = 'Доступно для: %s'
Strings.en['hotbuild.keyboard.claret_prefix'] = 'Claret · %s'; Strings.ru['hotbuild.keyboard.claret_prefix'] = 'Claret · %s'
Strings.en['hotbuild.keyboard.numpad_closed'] = '▸ NumPad'; Strings.ru['hotbuild.keyboard.numpad_closed'] = '▸ NumPad'
Strings.en['hotbuild.keyboard.numpad_open'] = '▾ NumPad'; Strings.ru['hotbuild.keyboard.numpad_open'] = '▾ NumPad'


Strings.en['hotbuild.context_editor.s002'] = 'Use one shortcut for different actions depending on what’s selected.'; Strings.ru['hotbuild.context_editor.s002'] = 'Одна клавиша выполняет разные действия в зависимости от выделения.'
Strings.en['hotbuild.context_editor.s003'] = 'There are unsaved changes.'; Strings.ru['hotbuild.context_editor.s003'] = 'Есть несохранённые изменения.'
Strings.en['hotbuild.context_editor.s004'] = '● unsaved'; Strings.ru['hotbuild.context_editor.s004'] = '● не сохранено'
Strings.en['hotbuild.context_editor.s005'] = 'Cannot combine'; Strings.ru['hotbuild.context_editor.s005'] = 'Нельзя совместить'
Strings.en['hotbuild.context_editor.s006'] = 'Got it'; Strings.ru['hotbuild.context_editor.s006'] = 'Понятно'
Strings.en['hotbuild.context_editor.s007'] = 'Could not finish navigation: '; Strings.ru['hotbuild.context_editor.s007'] = 'Не удалось завершить переход: '
Strings.en['hotbuild.context_editor.s008'] = 'Unsaved changes'; Strings.ru['hotbuild.context_editor.s008'] = 'Несохранённые изменения'
Strings.en['hotbuild.context_editor.s009'] = 'Save changes before leaving?'; Strings.ru['hotbuild.context_editor.s009'] = 'Сохранить изменения перед переходом?'
Strings.en['hotbuild.context_editor.s010'] = 'Save'; Strings.ru['hotbuild.context_editor.s010'] = 'Сохранить'
Strings.en['hotbuild.context_editor.s011'] = 'Do not save'; Strings.ru['hotbuild.context_editor.s011'] = 'Не сохранять'
Strings.en['hotbuild.context_editor.s012'] = 'Cancel'; Strings.ru['hotbuild.context_editor.s012'] = 'Отмена'
Strings.en['hotbuild.context_editor.s013'] = 'Assigned to keys: '; Strings.ru['hotbuild.context_editor.s013'] = 'Клавиши: '
Strings.en['hotbuild.context_editor.s014'] = 'Set'; Strings.ru['hotbuild.context_editor.s014'] = 'Набор'
Strings.en['hotbuild.context_editor.s015'] = 'Name'; Strings.ru['hotbuild.context_editor.s015'] = 'Название'
Strings.en['hotbuild.context_editor.s016'] = 'Delete saved set?'; Strings.ru['hotbuild.context_editor.s016'] = 'Удалить сохранённый набор?'
Strings.en['hotbuild.context_editor.s017'] = 'Delete and unassign from keys?'; Strings.ru['hotbuild.context_editor.s017'] = 'Удалить и снять с клавиш?'
Strings.en['hotbuild.context_editor.s018'] = 'Assigned to: '; Strings.ru['hotbuild.context_editor.s018'] = 'Назначено на: '
Strings.en['hotbuild.context_editor.s019'] = 'Set is not assigned to any keys.'; Strings.ru['hotbuild.context_editor.s019'] = 'Набор не назначен на клавиши.'
Strings.en['hotbuild.context_editor.s020'] = 'Cancel'; Strings.ru['hotbuild.context_editor.s020'] = 'Отмена'
Strings.en['hotbuild.context_editor.s021'] = 'Delete'; Strings.ru['hotbuild.context_editor.s021'] = 'Удалить'
Strings.en['hotbuild.context_editor.s022'] = 'Set deleted.'; Strings.ru['hotbuild.context_editor.s022'] = 'Набор удалён.'
Strings.en['hotbuild.context_editor.s023'] = 'Delete “'; Strings.ru['hotbuild.context_editor.s023'] = 'Удалить «'
Strings.en['hotbuild.context_editor.s024'] = 'Delete set'; Strings.ru['hotbuild.context_editor.s024'] = 'Удалить набор'
Strings.en['hotbuild.context_editor.s025'] = 'Keys: '; Strings.ru['hotbuild.context_editor.s025'] = 'Клавиши: '
Strings.en['hotbuild.context_editor.s026'] = 'Open delete confirmation.'; Strings.ru['hotbuild.context_editor.s026'] = 'Открыть подтверждение удаления.'
Strings.en['hotbuild.context_editor.s027'] = 'Select set'; Strings.ru['hotbuild.context_editor.s027'] = 'Выбрать набор'
Strings.en['hotbuild.context_editor.s028'] = 'Saved sets'; Strings.ru['hotbuild.context_editor.s028'] = 'Сохранённые наборы'
Strings.en['hotbuild.context_editor.s029'] = 'Select a saved set.'; Strings.ru['hotbuild.context_editor.s029'] = 'Выберите сохранённый набор.'
Strings.en['hotbuild.context_editor.s030'] = 'No saved sets'; Strings.ru['hotbuild.context_editor.s030'] = 'Нет сохранённых наборов'
Strings.en['hotbuild.context_editor.s031'] = 'Select a saved set'; Strings.ru['hotbuild.context_editor.s031'] = 'Выберите сохранённый набор'
Strings.en['hotbuild.context_editor.s032'] = 'No saved sets yet.'; Strings.ru['hotbuild.context_editor.s032'] = 'Пока нет сохранённых наборов.'
Strings.en['hotbuild.context_editor.s033'] = '+ New set'; Strings.ru['hotbuild.context_editor.s033'] = '+ Новый набор'
Strings.en['hotbuild.context_editor.selection_override'] = 'Replace selection'
Strings.ru['hotbuild.context_editor.selection_override'] = 'Заменять выделение'
Strings.en['hotbuild.context_editor.selection_override_hint'] = 'Keep the selection if it matches the selector or each selected type has its own action. Otherwise run the selector from No selection.'
Strings.ru['hotbuild.context_editor.selection_override_hint'] = 'Сохраняет выделение, если уже выбраны нужные юниты или у каждого выбранного типа есть своё действие. Иначе запускает выбор из строки «Ничего не выделено».'
Strings.en['hotbuild.context_model.selection_override_type'] = 'The selection override setting must be a boolean.'
Strings.ru['hotbuild.context_model.selection_override_type'] = 'Некорректное значение настройки сброса выделения.'
Strings.en['hotbuild.context_editor.keep_builders'] = 'Keep selected builders'
Strings.ru['hotbuild.context_editor.keep_builders'] = 'Сохранять выбранных строителей'
Strings.en['hotbuild.context_editor.keep_builders_hint'] = 'Keep the current selection if it includes an ACU, SACU, or engineer.'
Strings.ru['hotbuild.context_editor.keep_builders_hint'] = 'Сохраняет выделение, если в нём есть БМК, ПБМК или инженер.'
Strings.en['hotbuild.context_editor.keep_builders_disabled'] = 'The shortcut uses your current selection. Turn on Replace selection to select other units first.'
Strings.ru['hotbuild.context_editor.keep_builders_disabled'] = 'Клавиша работает с текущим выделением. Чтобы сначала выбрать другие юниты, включите замену выделения.'
Strings.en['hotbuild.context_editor.actions_heading'] = 'Actions'
Strings.ru['hotbuild.context_editor.actions_heading'] = 'Действия'
Strings.en['hotbuild.context_model.keep_builders_type'] = 'The Builders exception must be a boolean.'
Strings.ru['hotbuild.context_model.keep_builders_type'] = 'Некорректное значение исключения для строителей.'
Strings.en['hotbuild.context_editor.s140'] = 'New Set'; Strings.ru['hotbuild.context_editor.s140'] = 'New Set'
Strings.en['hotbuild.context_editor.s034'] = 'Create a set first.'; Strings.ru['hotbuild.context_editor.s034'] = 'Сначала создайте набор.'
Strings.en['hotbuild.context_editor.s035'] = 'There are no changes to save.'; Strings.ru['hotbuild.context_editor.s035'] = 'Изменений для сохранения нет.'
Strings.en['hotbuild.context_editor.s036'] = 'Saved.'; Strings.ru['hotbuild.context_editor.s036'] = 'Сохранено.'
Strings.en['hotbuild.context_editor.s037'] = 'Save'; Strings.ru['hotbuild.context_editor.s037'] = 'Сохранить'
Strings.en['hotbuild.context_editor.s038'] = 'Selection contexts'; Strings.ru['hotbuild.context_editor.s038'] = 'Контексты выделения'
Strings.en['hotbuild.context_editor.s039'] = 'Empty selection is separate · child rows inherit the group action'; Strings.ru['hotbuild.context_editor.s039'] = 'Пустое выделение отдельно · дочерние строки наследуют действие группы'
Strings.en['hotbuild.context_editor.s040'] = 'Active: 0 · overridden: 0'; Strings.ru['hotbuild.context_editor.s040'] = 'Активно: 0 · переопределено: 0'
Strings.en['hotbuild.context_editor.s041'] = 'chain-occupied: '; Strings.ru['hotbuild.context_editor.s041'] = 'занято цепочкой: '
Strings.en['hotbuild.context_editor.s042'] = 'Chain-occupied: '; Strings.ru['hotbuild.context_editor.s042'] = 'Занято цепочкой: '
Strings.en['hotbuild.context_editor.s043'] = '. Free the context or change the chain.'; Strings.ru['hotbuild.context_editor.s043'] = '. Освободите контекст или измените цепочку.'
Strings.en['hotbuild.context_editor.s044'] = 'Second press performs the second action.'; Strings.ru['hotbuild.context_editor.s044'] = 'Повторное нажатие выполняет второе действие.'
Strings.en['hotbuild.context_editor.s045'] = 'Second press adds to the selection.'; Strings.ru['hotbuild.context_editor.s045'] = 'Повторное нажатие добавляет к выделению.'
Strings.en['hotbuild.context_editor.s046'] = 'Select a context to see compatible actions.'; Strings.ru['hotbuild.context_editor.s046'] = 'Выберите контекст, чтобы увидеть совместимые действия.'
Strings.en['hotbuild.context_editor.s047'] = 'Inherited'; Strings.ru['hotbuild.context_editor.s047'] = 'Из группы'
Strings.en['hotbuild.context_editor.s048'] = 'Disabled'; Strings.ru['hotbuild.context_editor.s048'] = 'Отключено'
Strings.en['hotbuild.context_editor.s049'] = 'Custom'; Strings.ru['hotbuild.context_editor.s049'] = 'Своё'
Strings.en['hotbuild.context_editor.s050'] = 'inherits'; Strings.ru['hotbuild.context_editor.s050'] = 'наследует'
Strings.en['hotbuild.context_editor.s051'] = 'inherits'; Strings.ru['hotbuild.context_editor.s051'] = 'наследует'
Strings.en['hotbuild.context_editor.s052'] = 'obsolete: '; Strings.ru['hotbuild.context_editor.s052'] = 'устарело: '
Strings.en['hotbuild.context_editor.s053'] = 'Active: '; Strings.ru['hotbuild.context_editor.s053'] = 'Активно: '
Strings.en['hotbuild.context_editor.s054'] = ' · overridden: '; Strings.ru['hotbuild.context_editor.s054'] = ' · переопределено: '
Strings.en['hotbuild.context_editor.s055'] = 'Could not identify tile context.'; Strings.ru['hotbuild.context_editor.s055'] = 'Не удалось определить контекст плитки.'
Strings.en['hotbuild.context_editor.s056'] = 'Only the empty-selection tile is available in absolute mode.'; Strings.ru['hotbuild.context_editor.s056'] = 'В абсолютном режиме доступна только плитка пустого выделения.'
Strings.en['hotbuild.context_editor.s057'] = 'This tile is blocked by the empty-selection action policy. Clear the empty-selection action first or choose an allowed tile.'; Strings.ru['hotbuild.context_editor.s057'] = 'Эта плитка заблокирована политикой действия пустого выделения. Сначала очистите действие пустого выделения либо выберите разрешённую плитку.'
Strings.en['hotbuild.context_editor.s058'] = ' · clear the conflict or change the chain.'; Strings.ru['hotbuild.context_editor.s058'] = ' · очистите конфликт или измените цепочку.'
Strings.en['hotbuild.context_editor.s059'] = 'Disable'; Strings.ru['hotbuild.context_editor.s059'] = 'Отключить'
Strings.en['hotbuild.context_editor.s060'] = 'Inherit'; Strings.ru['hotbuild.context_editor.s060'] = 'Наследовать'
Strings.en['hotbuild.context_editor.s061'] = 'Clear'; Strings.ru['hotbuild.context_editor.s061'] = 'Очистить'
Strings.en['hotbuild.context_editor.s062'] = 'Assignment cleared; child context inherits the group.'; Strings.ru['hotbuild.context_editor.s062'] = 'Назначение очищено; дочерний контекст наследует группу.'
Strings.en['hotbuild.context_editor.s063'] = '. You can clear the saved assignment; to change it, replace the chain action first.'; Strings.ru['hotbuild.context_editor.s063'] = '. Сохранённое назначение можно очистить; для изменения сначала замените действие цепочки.'
Strings.en['hotbuild.context_editor.s064'] = 'Action disabled'; Strings.ru['hotbuild.context_editor.s064'] = 'Действие отключено'
Strings.en['hotbuild.context_editor.s065'] = 'Custom action'; Strings.ru['hotbuild.context_editor.s065'] = 'Собственное действие'
Strings.en['hotbuild.context_editor.s066'] = 'Inherits action “'; Strings.ru['hotbuild.context_editor.s066'] = 'Наследует действие «'
Strings.en['hotbuild.context_editor.s067'] = 'Shared action'; Strings.ru['hotbuild.context_editor.s067'] = 'Общее действие'
Strings.en['hotbuild.context_editor.s068'] = '. You can clear the saved assignment; to change it, replace the chain action first.'; Strings.ru['hotbuild.context_editor.s068'] = '. Сохранённое назначение можно очистить; для изменения сначала замените действие цепочки.'
Strings.en['hotbuild.context_editor.s069'] = 'Priority '; Strings.ru['hotbuild.context_editor.s069'] = 'Приоритет '
Strings.en['hotbuild.context_editor.s070'] = ' of 10'; Strings.ru['hotbuild.context_editor.s070'] = ' из 10'
Strings.en['hotbuild.context_editor.s071'] = 'Empty selection'; Strings.ru['hotbuild.context_editor.s071'] = 'Пустое выделение'
Strings.en['hotbuild.context_editor.s072'] = '. You can clear the saved assignment; to change it, replace the chain action first.'; Strings.ru['hotbuild.context_editor.s072'] = '. Сохранённое назначение можно очистить; для изменения сначала замените действие цепочки.'
Strings.en['hotbuild.context_editor.s073'] = 'Assign action'; Strings.ru['hotbuild.context_editor.s073'] = 'Назначить действие'
Strings.en['hotbuild.context_editor.s074'] = 'Shared action: '; Strings.ru['hotbuild.context_editor.s074'] = 'Общее действие: '
Strings.en['hotbuild.context_editor.s075'] = 'Click to select this context.'; Strings.ru['hotbuild.context_editor.s075'] = 'Нажмите, чтобы выбрать этот контекст.'
Strings.en['hotbuild.context_editor.s076'] = 'action'; Strings.ru['hotbuild.context_editor.s076'] = 'действие'
Strings.en['hotbuild.context_editor.s077'] = 'quick repeat'; Strings.ru['hotbuild.context_editor.s077'] = 'быстрый повтор'
Strings.en['hotbuild.context_editor.s078'] = 'obsolete · '; Strings.ru['hotbuild.context_editor.s078'] = 'устарело · '
Strings.en['hotbuild.context_editor.s079'] = 'Engineers'; Strings.ru['hotbuild.context_editor.s079'] = 'Инженеры'
Strings.en['hotbuild.context_editor.s080'] = 'Army'; Strings.ru['hotbuild.context_editor.s080'] = 'Армия'
Strings.en['hotbuild.context_editor.s081'] = 'Air'; Strings.ru['hotbuild.context_editor.s081'] = 'Авиация'
Strings.en['hotbuild.context_editor.s082'] = 'Transport'; Strings.ru['hotbuild.context_editor.s082'] = 'Транспорт'
Strings.en['hotbuild.context_editor.s083'] = 'Structures'; Strings.ru['hotbuild.context_editor.s083'] = 'Структуры'
Strings.en['hotbuild.context_editor.s084'] = 'Orders'; Strings.ru['hotbuild.context_editor.s084'] = 'Приказы'
Strings.en['hotbuild.context_editor.s085'] = 'Action will run for this selection type.'; Strings.ru['hotbuild.context_editor.s085'] = 'Действие будет выполнено для этого типа выделения.'
Strings.en['hotbuild.context_editor.s086'] = ' · clear the saved row or change the chain action'; Strings.ru['hotbuild.context_editor.s086'] = ' · сохранённую строку можно очистить или изменить действие цепочки'
Strings.en['hotbuild.context_editor.s087'] = 'obsolete: '; Strings.ru['hotbuild.context_editor.s087'] = 'устарело: '
Strings.en['hotbuild.context_editor.s088'] = ' · choose a replacement or click the field button to remove'; Strings.ru['hotbuild.context_editor.s088'] = ' · выберите замену или нажмите кнопку поля для удаления'
Strings.en['hotbuild.context_editor.s089'] = 'obsolete: '; Strings.ru['hotbuild.context_editor.s089'] = 'устарело: '
Strings.en['hotbuild.context_editor.s090'] = ' · choose a replacement or clear the row'; Strings.ru['hotbuild.context_editor.s090'] = ' · выберите замену или очистите строку'
Strings.en['hotbuild.context_editor.s091'] = 'Actions: '; Strings.ru['hotbuild.context_editor.s091'] = 'Действий: '
Strings.en['hotbuild.context_editor.s092'] = ' · use the mouse wheel to scroll the list'; Strings.ru['hotbuild.context_editor.s092'] = ' · колесо мыши прокручивает список'
Strings.en['hotbuild.context_editor.s093'] = 'Obsolete rows · select one to replace or remove'; Strings.ru['hotbuild.context_editor.s093'] = 'Устаревшие строки · выберите для замены или удаления'
Strings.en['hotbuild.context_editor.s094'] = ' · shared action for three types'; Strings.ru['hotbuild.context_editor.s094'] = ' · общее действие для трёх типов'
Strings.en['hotbuild.context_editor.s095'] = 'Select a context on the left to see its actions.'; Strings.ru['hotbuild.context_editor.s095'] = 'Выберите контекст слева, чтобы увидеть действия.'
Strings.en['hotbuild.context_editor.s096'] = 'Choose a compatible action for quick repeat.'; Strings.ru['hotbuild.context_editor.s096'] = 'Выберите совместимое действие для быстрого повтора.'
Strings.en['hotbuild.context_editor.s097'] = 'Assign a primary action first.'; Strings.ru['hotbuild.context_editor.s097'] = 'Сначала назначьте основное действие.'
Strings.en['hotbuild.context_editor.s098'] = 'Choose a selection fallback action.'; Strings.ru['hotbuild.context_editor.s098'] = 'Выберите резервное действие выделения.'
Strings.en['hotbuild.context_editor.s099'] = 'Fallback is only available for custom selection actions.'; Strings.ru['hotbuild.context_editor.s099'] = 'Fallback доступен только для собственного действия выбора.'
Strings.en['hotbuild.context_editor.s100'] = 'No compatible actions for this context.'; Strings.ru['hotbuild.context_editor.s100'] = 'Для этого контекста нет совместимых действий.'
Strings.en['hotbuild.context_editor.s101'] = 'Select a context on the left.'; Strings.ru['hotbuild.context_editor.s101'] = 'Выберите контекст слева.'
Strings.en['hotbuild.context_editor.s102'] = 'No actions for this context.'; Strings.ru['hotbuild.context_editor.s102'] = 'Для этого контекста нет действий.'
Strings.en['hotbuild.context_editor.s103'] = 'Create or select a set.'; Strings.ru['hotbuild.context_editor.s103'] = 'Создайте или выберите набор.'
Strings.en['hotbuild.context_editor.s104'] = 'Set a custom primary action first.'; Strings.ru['hotbuild.context_editor.s104'] = 'Сначала задайте собственное основное действие.'
Strings.en['hotbuild.context_editor.s105'] = 'Quick repeat is incompatible with this context.'; Strings.ru['hotbuild.context_editor.s105'] = 'Быстрый повтор несовместим с этим контекстом.'
Strings.en['hotbuild.context_editor.s106'] = 'Quick repeat selected: '; Strings.ru['hotbuild.context_editor.s106'] = 'Быстрый повтор выбран: '
Strings.en['hotbuild.context_editor.s107'] = 'Fallback is only available for custom selection actions.'; Strings.ru['hotbuild.context_editor.s107'] = 'Fallback доступен только для собственного действия выбора.'
Strings.en['hotbuild.context_editor.s108'] = 'Fallback is incompatible with this context.'; Strings.ru['hotbuild.context_editor.s108'] = 'Fallback несовместим с этим контекстом.'
Strings.en['hotbuild.context_editor.s109'] = 'Fallback selected: '; Strings.ru['hotbuild.context_editor.s109'] = 'Fallback выбран: '
Strings.en['hotbuild.context_editor.s110'] = 'Absolute mode only allows an empty-selection action.'; Strings.ru['hotbuild.context_editor.s110'] = 'В абсолютном режиме назначается только действие пустого выделения.'
Strings.en['hotbuild.context_editor.s111'] = ' · change the chain or disable inheritance for “'; Strings.ru['hotbuild.context_editor.s111'] = ' · сначала измените цепочку или отключите наследование для «'
Strings.en['hotbuild.context_editor.s112'] = 'Cannot assign “'; Strings.ru['hotbuild.context_editor.s112'] = 'Нельзя назначить «'
Strings.en['hotbuild.context_editor.s113'] = '”: context “'; Strings.ru['hotbuild.context_editor.s113'] = '»: контекст «'
Strings.en['hotbuild.context_editor.s114'] = '” is already occupied. Clear or disable it first.'; Strings.ru['hotbuild.context_editor.s114'] = '» уже занят. Сначала очистите или отключите его.'
Strings.en['hotbuild.context_editor.s115'] = 'Cannot assign “'; Strings.ru['hotbuild.context_editor.s115'] = 'Нельзя назначить «'
Strings.en['hotbuild.context_editor.s116'] = '” to tile “'; Strings.ru['hotbuild.context_editor.s116'] = '» плитке «'
Strings.en['hotbuild.context_editor.s117'] = '”: the empty-selection action policy blocks this tile. Clear the conflicting assignment first.'; Strings.ru['hotbuild.context_editor.s117'] = '»: политика действия пустого выделения блокирует эту плитку. Сначала очистите конфликтующее назначение.'
Strings.en['hotbuild.context_editor.s118'] = 'exclusive'; Strings.ru['hotbuild.context_editor.s118'] = 'исключительное'
Strings.en['hotbuild.context_editor.s119'] = 'sequential'; Strings.ru['hotbuild.context_editor.s119'] = 'последовательное'
Strings.en['hotbuild.context_editor.s120'] = 'double'; Strings.ru['hotbuild.context_editor.s120'] = 'двойное'
Strings.en['hotbuild.context_editor.s121'] = 'Cannot select “'; Strings.ru['hotbuild.context_editor.s121'] = 'Нельзя выбрать «'
Strings.en['hotbuild.context_editor.s122'] = ' empty-selection action conflicts with “'; Strings.ru['hotbuild.context_editor.s122'] = ' действие пустого выделения конфликтует с «'
Strings.en['hotbuild.context_editor.s123'] = 'assignment'; Strings.ru['hotbuild.context_editor.s123'] = 'назначением'
Strings.en['hotbuild.context_editor.s124'] = '). Clear the conflicting tile first.'; Strings.ru['hotbuild.context_editor.s124'] = '). Сначала очистите конфликтующую плитку.'
Strings.en['hotbuild.context_editor.s125'] = 'Selected: '; Strings.ru['hotbuild.context_editor.s125'] = 'Выбрано: '
Strings.en['hotbuild.context_editor.s126'] = 'Suggest launching a missile for ACU/SACU?'; Strings.ru['hotbuild.context_editor.s126'] = 'Предложить запуск ракеты для ACU/SACU?'
Strings.en['hotbuild.context_editor.s127'] = 'Choose separately; assign to both or skip.'; Strings.ru['hotbuild.context_editor.s127'] = 'Выберите отдельно; можно назначить обоим или пропустить.'
Strings.en['hotbuild.context_editor.s128'] = 'disabled'; Strings.ru['hotbuild.context_editor.s128'] = 'отключено'
Strings.en['hotbuild.context_editor.s129'] = 'saved in inherit mode'; Strings.ru['hotbuild.context_editor.s129'] = 'сохраняется в режиме наследования'
Strings.en['hotbuild.context_editor.s130'] = 'occupied by inherited action'; Strings.ru['hotbuild.context_editor.s130'] = 'занято наследуемым действием'
Strings.en['hotbuild.context_editor.s131'] = 'Assign '; Strings.ru['hotbuild.context_editor.s131'] = 'Назначить '
Strings.en['hotbuild.context_editor.s132'] = ' is already occupied: '; Strings.ru['hotbuild.context_editor.s132'] = ' уже занято: '
Strings.en['hotbuild.context_editor.s133'] = 'saved row'; Strings.ru['hotbuild.context_editor.s133'] = 'сохранённой строкой'
Strings.en['hotbuild.context_editor.s134'] = 'Done'; Strings.ru['hotbuild.context_editor.s134'] = 'Готово'
Strings.en['hotbuild.context_editor.s135'] = 'Assign the same action to SACU?'; Strings.ru['hotbuild.context_editor.s135'] = 'Поставить то же для SACU?'
Strings.en['hotbuild.context_editor.s136'] = 'Yes'; Strings.ru['hotbuild.context_editor.s136'] = 'Да'
Strings.en['hotbuild.context_editor.s137'] = 'No'; Strings.ru['hotbuild.context_editor.s137'] = 'Нет'
Strings.en['hotbuild.context_editor.s138'] = 'Close'; Strings.ru['hotbuild.context_editor.s138'] = 'Закрыть'
Strings.en['hotbuild.context_editor.s139'] = ' Saving is disabled.'; Strings.ru['hotbuild.context_editor.s139'] = ' Сохранение отключено.'
Strings.en['hotbuild.context_editor.keys_empty'] = 'No key assigned · use the Keyboard tab'; Strings.ru['hotbuild.context_editor.keys_empty'] = 'Клавиша не назначена · вкладка «Клавиатура»'
Strings.en['hotbuild.context_editor.current_action'] = 'Current action'; Strings.ru['hotbuild.context_editor.current_action'] = 'Текущее действие'
Strings.en['hotbuild.context_editor.inherits_from'] = 'From %s'; Strings.ru['hotbuild.context_editor.inherits_from'] = 'Из группы «%s»'
Strings.en['hotbuild.context_editor.unassigned'] = 'No action assigned'; Strings.ru['hotbuild.context_editor.unassigned'] = 'Действие не назначено'
Strings.en['hotbuild.context_editor.disabled_detail'] = 'This context won’t use the group action.'; Strings.ru['hotbuild.context_editor.disabled_detail'] = 'Действие группы здесь не сработает.'
Strings.en['hotbuild.context_editor.chain'] = 'Reserved by a chain'; Strings.ru['hotbuild.context_editor.chain'] = 'Занято цепочкой'
Strings.en['hotbuild.context_editor.chain_help'] = 'Go to the source context to change the action that starts the chain.'; Strings.ru['hotbuild.context_editor.chain_help'] = 'Чтобы изменить цепочку, перейдите к её началу.'
Strings.en['hotbuild.context_editor.obsolete'] = 'Obsolete assignment'; Strings.ru['hotbuild.context_editor.obsolete'] = 'Устаревшее назначение'
Strings.en['hotbuild.context_editor.cleared'] = 'Assignment cleared.'; Strings.ru['hotbuild.context_editor.cleared'] = 'Назначение очищено.'
Strings.en['hotbuild.context_editor.start'] = 'Where to start'; Strings.ru['hotbuild.context_editor.start'] = 'С чего начать'
Strings.en['hotbuild.context_editor.start_hint'] = 'Use No selection to set what the key does without a selection.'; Strings.ru['hotbuild.context_editor.start_hint'] = '«Ничего не выделено» задаёт действие клавиши без выделения.'
Strings.en['hotbuild.context_editor.search_placeholder'] = 'Search actions'; Strings.ru['hotbuild.context_editor.search_placeholder'] = 'Поиск по действиям'
Strings.en['hotbuild.common.search'] = 'Search'; Strings.ru['hotbuild.common.search'] = 'Поиск'
Strings.en['hotbuild.context_editor.search_clear'] = 'Clear search'; Strings.ru['hotbuild.context_editor.search_clear'] = 'Очистить поиск'
Strings.en['hotbuild.context_editor.search_results'] = 'Matches: %d of %d'; Strings.ru['hotbuild.context_editor.search_results'] = 'Найдено: %d из %d'
Strings.en['hotbuild.context_editor.search_empty'] = 'No matching actions'; Strings.ru['hotbuild.context_editor.search_empty'] = 'Ничего не найдено'
Strings.en['hotbuild.context_editor.search_empty_help'] = 'Try a different query or clear the search with ×.'; Strings.ru['hotbuild.context_editor.search_empty_help'] = 'Измените запрос или очистите его кнопкой ×.'
Strings.en['hotbuild.context_editor.open_group'] = 'Go to group'; Strings.ru['hotbuild.context_editor.open_group'] = 'К группе'
Strings.en['hotbuild.context_editor.open_chain'] = 'Go to source'; Strings.ru['hotbuild.context_editor.open_chain'] = 'К цепочке'
Strings.en['hotbuild.context_editor.delete_keys'] = 'The set will be removed from these keys: %s'; Strings.ru['hotbuild.context_editor.delete_keys'] = 'Набор будет снят с клавиш: %s'
Strings.en['hotbuild.keyboard_bindings.s001'] = 'Launch missiles'; Strings.ru['hotbuild.keyboard_bindings.s001'] = 'Запуск ракет'
Strings.en['hotbuild.keyboard_bindings.s002'] = ' · obsolete'; Strings.ru['hotbuild.keyboard_bindings.s002'] = ' · устарело'
Strings.en['hotbuild.keyboard_bindings.s003'] = 'External assignment'; Strings.ru['hotbuild.keyboard_bindings.s003'] = 'Чужое назначение'
Strings.en['hotbuild.keyboard_bindings.s004'] = 'Key assignment profile is corrupted or has an unknown version.'; Strings.ru['hotbuild.keyboard_bindings.s004'] = 'Профиль назначений клавиш повреждён или имеет неизвестную версию.'
Strings.en['hotbuild.keyboard_bindings.damaged'] = 'This key assignment is damaged. Choose another combination.'; Strings.ru['hotbuild.keyboard_bindings.damaged'] = 'Назначение этой клавиши повреждено. Выберите другое сочетание.'
Strings.en['hotbuild.keyboard_bindings.s005'] = 'Hotbuild profile is corrupted; key migration is disabled.'; Strings.ru['hotbuild.keyboard_bindings.s005'] = 'Повреждён профиль Hotbuild; перенос клавиш отключён.'
Strings.en['hotbuild.keyboard_bindings.s006'] = 'Key assignment '; Strings.ru['hotbuild.keyboard_bindings.s006'] = 'Назначение клавиши '
Strings.en['hotbuild.keyboard_bindings.s007'] = ' does not match saved data; migration cancelled.'; Strings.ru['hotbuild.keyboard_bindings.s007'] = ' не соответствует сохранённым данным; перенос отменён.'
Strings.en['hotbuild.keyboard_bindings.s008'] = 'Conflicting old assignments for key '; Strings.ru['hotbuild.keyboard_bindings.s008'] = 'Противоречивые старые назначения клавиши '
Strings.en['hotbuild.keyboard_bindings.s009'] = '; migration cancelled.'; Strings.ru['hotbuild.keyboard_bindings.s009'] = '; перенос отменён.'
Strings.en['hotbuild.keyboard_bindings.s010'] = 'Could not migrate key assignments: '; Strings.ru['hotbuild.keyboard_bindings.s010'] = 'Не удалось перенести назначения клавиш: '
Strings.en['hotbuild.keyboard_bindings.s011'] = 'Invalid double-press pair.'; Strings.ru['hotbuild.keyboard_bindings.s011'] = 'Недопустимая пара двойного нажатия.'
Strings.en['hotbuild.keyboard_bindings.s012'] = 'Key action does not match the double-press action.'; Strings.ru['hotbuild.keyboard_bindings.s012'] = 'Действие клавиши не соответствует двойному нажатию.'
Strings.en['hotbuild.keyboard_bindings.s013'] = 'Could not save double press: '; Strings.ru['hotbuild.keyboard_bindings.s013'] = 'Не удалось сохранить двойное нажатие: '
Strings.en['hotbuild.keyboard_bindings.s014'] = 'Could not clear double press: '; Strings.ru['hotbuild.keyboard_bindings.s014'] = 'Не удалось очистить двойное нажатие: '
Strings.en['hotbuild.keyboard_bindings.s015'] = 'Assignment is no longer available.'; Strings.ru['hotbuild.keyboard_bindings.s015'] = 'Назначение больше недоступно.'
Strings.en['hotbuild.keyboard_bindings.s016'] = 'Old absolute assignments can only be cleared.'; Strings.ru['hotbuild.keyboard_bindings.s016'] = 'Старое абсолютное назначение можно только снять.'
Strings.en['hotbuild.keyboard_bindings.s017'] = 'Invalid key.'; Strings.ru['hotbuild.keyboard_bindings.s017'] = 'Некорректная клавиша.'
Strings.en['hotbuild.keyboard_bindings.s018'] = 'Key has multiple FAF assignments; saved data was not changed.'; Strings.ru['hotbuild.keyboard_bindings.s018'] = 'Клавиша занята несколькими назначениями FAF; сохранённые данные не изменены.'
Strings.en['hotbuild.keyboard_bindings.s019'] = 'automatic FAF Hotbuild modifier'; Strings.ru['hotbuild.keyboard_bindings.s019'] = 'автоматический модификатор Hotbuild FAF'
Strings.en['hotbuild.keyboard_bindings.s020'] = 'Replace old Claret data and FAF assignment: '; Strings.ru['hotbuild.keyboard_bindings.s020'] = 'Заменить старые данные Claret и назначение FAF: '
Strings.en['hotbuild.keyboard_bindings.s021'] = 'Replace old Claret data for this key?'; Strings.ru['hotbuild.keyboard_bindings.s021'] = 'Заменить старые данные Claret для этой клавиши?'
Strings.en['hotbuild.keyboard_bindings.s022'] = 'Replace the automatic FAF Hotbuild modifier for this combination?'; Strings.ru['hotbuild.keyboard_bindings.s022'] = 'Заменить автоматический модификатор Hotbuild FAF для этого сочетания?'
Strings.en['hotbuild.keyboard_bindings.s023'] = 'Build preset is unavailable.'; Strings.ru['hotbuild.keyboard_bindings.s023'] = 'Строительный пресет недоступен.'
Strings.en['hotbuild.keyboard_bindings.s024'] = 'Buildings are incompatible with builder actions.'; Strings.ru['hotbuild.keyboard_bindings.s024'] = 'Постройки несовместимы с действиями строителей.'
Strings.en['hotbuild.keyboard_bindings.s025'] = 'Production is incompatible with factory actions.'; Strings.ru['hotbuild.keyboard_bindings.s025'] = 'Производство несовместимо с действиями завода.'
Strings.en['hotbuild.keyboard_bindings.s026'] = 'Absolute bindings cannot be combined with presets.'; Strings.ru['hotbuild.keyboard_bindings.s026'] = 'Абсолютный бинд нельзя совместить с пресетом.'
Strings.en['hotbuild.keyboard_bindings.s027'] = 'Multifunction binding is unavailable or incompatible.'; Strings.ru['hotbuild.keyboard_bindings.s027'] = 'Мультифункциональный бинд недоступен или несовместим.'
Strings.en['hotbuild.keyboard_bindings.s028'] = 'Combination has multiple conflicting assignments.'; Strings.ru['hotbuild.keyboard_bindings.s028'] = 'Сочетание занято несколькими разными назначениями.'
Strings.en['hotbuild.keyboard_bindings.s029'] = 'Combination is occupied: '; Strings.ru['hotbuild.keyboard_bindings.s029'] = 'Сочетание занято: '
Strings.en['hotbuild.keyboard_bindings.s030'] = 'Unavailable: '; Strings.ru['hotbuild.keyboard_bindings.s030'] = 'Недоступно: '
Strings.en['hotbuild.keyboard_bindings.s031'] = 'Launch missiles'; Strings.ru['hotbuild.keyboard_bindings.s031'] = 'Запуск ракет'
Strings.en['hotbuild.keyboard_bindings.s032'] = 'Could not save assignment: '; Strings.ru['hotbuild.keyboard_bindings.s032'] = 'Не удалось сохранить назначение: '
Strings.en['hotbuild.keyboard_bindings.s033'] = 'Could not save assignment: '; Strings.ru['hotbuild.keyboard_bindings.s033'] = 'Не удалось сохранить назначение: '
Strings.en['hotbuild.keyboard_bindings.s034'] = 'Context binding is unavailable.'; Strings.ru['hotbuild.keyboard_bindings.s034'] = 'Контекстный бинд недоступен.'
Strings.en['hotbuild.keyboard_bindings.s035'] = 'This combination has no assignment.'; Strings.ru['hotbuild.keyboard_bindings.s035'] = 'На этом сочетании нет назначения.'
Strings.en['hotbuild.keyboard_bindings.s036'] = 'Assignment is unavailable.'; Strings.ru['hotbuild.keyboard_bindings.s036'] = 'Назначение недоступно.'
Strings.en['hotbuild.keyboard_bindings.s037'] = 'Assignment has already changed.'; Strings.ru['hotbuild.keyboard_bindings.s037'] = 'Назначение уже изменено.'
Strings.en['hotbuild.keyboard_bindings.s038'] = 'This slot has already changed.'; Strings.ru['hotbuild.keyboard_bindings.s038'] = 'Этот слот уже изменён.'
Strings.en['hotbuild.keyboard_bindings.s039'] = 'Assignment has already changed.'; Strings.ru['hotbuild.keyboard_bindings.s039'] = 'Назначение уже изменено.'
Strings.en['hotbuild.compatibility.s001'] = ' and '; Strings.ru['hotbuild.compatibility.s001'] = ' и '
Strings.en['hotbuild.compatibility.s002'] = ' and '; Strings.ru['hotbuild.compatibility.s002'] = ' и '
Strings.en['hotbuild.compatibility.s003'] = 'Engineer'; Strings.ru['hotbuild.compatibility.s003'] = 'Инженер'
Strings.en['hotbuild.compatibility.s004'] = 'Engineers'; Strings.ru['hotbuild.compatibility.s004'] = 'Инженера'
Strings.en['hotbuild.compatibility.s005'] = 'ACU and Engineer'; Strings.ru['hotbuild.compatibility.s005'] = 'ACU и Инженер'
Strings.en['hotbuild.compatibility.s006'] = 'ACU and Engineers'; Strings.ru['hotbuild.compatibility.s006'] = 'ACU и Инженера'
Strings.en['hotbuild.compatibility.s007'] = 'SACU and Engineer'; Strings.ru['hotbuild.compatibility.s007'] = 'SACU и Инженер'
Strings.en['hotbuild.compatibility.s008'] = 'SACU and Engineers'; Strings.ru['hotbuild.compatibility.s008'] = 'SACU и Инженера'
Strings.en['hotbuild.compatibility.s009'] = 'ACU, SACU, and Engineer'; Strings.ru['hotbuild.compatibility.s009'] = 'ACU, SACU и Инженер'
Strings.en['hotbuild.compatibility.s010'] = 'ACU, SACU, and Engineers'; Strings.ru['hotbuild.compatibility.s010'] = 'ACU, SACU и Инженера'
Strings.en['hotbuild.compatibility.s011'] = 'tile '; Strings.ru['hotbuild.compatibility.s011'] = 'плитку '
Strings.en['hotbuild.compatibility.s012'] = 'tiles '; Strings.ru['hotbuild.compatibility.s012'] = 'плитки '
Strings.en['hotbuild.compatibility.s013'] = 'Hotbuild “%s” contains buildings, but the set has actions assigned to the Builders and %s tiles. Clear the Builders and %s tiles or choose another set.'; Strings.ru['hotbuild.compatibility.s013'] = 'В хотбилде «%s» есть постройки, а в наборе заданы действия для плиток «Строители» и %s. Очистите плитку «Строители» и %s или выберите другой набор.'
Strings.en['hotbuild.compatibility.s014'] = 'Hotbuild “%s” contains buildings, but the set has an action assigned to the Builders tile. Clear the Builders tile or choose another set.'; Strings.ru['hotbuild.compatibility.s014'] = 'В хотбилде «%s» есть постройки, а в наборе задано действие для плитки «Строители». Очистите плитку «Строители» или выберите другой набор.'
Strings.en['hotbuild.compatibility.s015'] = 'Engineer'; Strings.ru['hotbuild.compatibility.s015'] = 'Инженер'
Strings.en['hotbuild.compatibility.s016'] = 'Engineers'; Strings.ru['hotbuild.compatibility.s016'] = 'Инженера'
Strings.en['hotbuild.compatibility.s017'] = 'ACU and Engineer'; Strings.ru['hotbuild.compatibility.s017'] = 'ACU и Инженер'
Strings.en['hotbuild.compatibility.s018'] = 'ACU and Engineers'; Strings.ru['hotbuild.compatibility.s018'] = 'ACU и Инженера'
Strings.en['hotbuild.compatibility.s019'] = 'SACU and Engineer'; Strings.ru['hotbuild.compatibility.s019'] = 'SACU и Инженер'
Strings.en['hotbuild.compatibility.s020'] = 'SACU and Engineers'; Strings.ru['hotbuild.compatibility.s020'] = 'SACU и Инженера'
Strings.en['hotbuild.compatibility.s021'] = 'ACU, SACU, and Engineer'; Strings.ru['hotbuild.compatibility.s021'] = 'ACU, SACU и Инженер'
Strings.en['hotbuild.compatibility.s022'] = 'ACU, SACU, and Engineers'; Strings.ru['hotbuild.compatibility.s022'] = 'ACU, SACU и Инженера'
Strings.en['hotbuild.compatibility.s023'] = 'tile '; Strings.ru['hotbuild.compatibility.s023'] = 'плитку '
Strings.en['hotbuild.compatibility.s024'] = 'tiles '; Strings.ru['hotbuild.compatibility.s024'] = 'плитки '
Strings.en['hotbuild.compatibility.s025'] = 'Hotbuild “%s” contains buildings, but the set has an action assigned to %s. Clear %s or choose another set.'; Strings.ru['hotbuild.compatibility.s025'] = 'В хотбилде «%s» есть постройки, а в наборе задано действие для %s. Очистите %s или выберите другой набор.'
Strings.en['hotbuild.compatibility.s026'] = 'Binding “%s” references missing multifunction binding “%s”. Select an existing multifunction binding or clear the assignment.'; Strings.ru['hotbuild.compatibility.s026'] = 'Бинд «%s» ссылается на отсутствующий мультифункциональный бинд «%s». Выберите существующий мультифункциональный бинд или очистите назначение.'
Strings.en['hotbuild.compatibility.s027'] = 'Hotbuild “%s” cannot reference absolute multifunction binding “%s”. Remove this link and assign the absolute binding to its own key.'; Strings.ru['hotbuild.compatibility.s027'] = 'Hotbuild «%s» не может ссылаться на абсолютный мультифункциональный бинд «%s». Удалите эту связь и назначьте отдельную клавишу абсолютному бинду.'
Strings.en['hotbuild.compatibility.s028'] = 'unassigned'; Strings.ru['hotbuild.compatibility.s028'] = 'не назначена'
Strings.en['hotbuild.compatibility.s029'] = 'Binding “%s” (key %s), tile “%s”: the preset contains factory-produced units. Remove this tile or change the preset.'; Strings.ru['hotbuild.compatibility.s029'] = 'Бинд «%s» (клавиша %s), плитка «%s»: пресет содержит объекты, производимые заводом. Уберите эту плитку или измените пресет.'
Strings.en['hotbuild.compatibility.s030'] = 'Warning: binding “%s” (key %s), tile “%s” is linked to a build preset. When a mobile factory is selected, the multifunction binding takes priority over the preset.'; Strings.ru['hotbuild.compatibility.s030'] = 'Предупреждение: бинд «%s» (клавиша %s), плитка «%s» связана со строительным пресетом. При выборе мобильного завода приоритет получит мультифункциональный бинд, а не пресет.'
Strings.en['hotbuild.compatibility.s031'] = 'key unassigned'; Strings.ru['hotbuild.compatibility.s031'] = 'клавиша не назначена'
Strings.en['hotbuild.compatibility.s032'] = 'Cannot enable absolute mode: multifunction binding is already linked to Hotbuild '; Strings.ru['hotbuild.compatibility.s032'] = 'Нельзя включить абсолютный режим: мультифункциональный бинд уже подключён к Hotbuild '
Strings.en['hotbuild.compatibility.s033'] = '. Unlink it from every Hotbuild first.'; Strings.ru['hotbuild.compatibility.s033'] = '. Сначала отсоедините его от каждого Hotbuild.'
Strings.en['hotbuild.compatibility.s034'] = 'unassigned'; Strings.ru['hotbuild.compatibility.s034'] = 'не назначена'
Strings.en['hotbuild.compatibility.s035'] = 'Warning: Hotbuild “%s” (key %s) contains factory-produced units; saving with tile “%s” will be rejected.'; Strings.ru['hotbuild.compatibility.s035'] = 'Предупреждение: Hotbuild «%s» (клавиша %s) содержит объекты, производимые заводом; сохранение с плиткой «%s» будет отклонено.'
Strings.en['hotbuild.compatibility.s036'] = 'occupied by building Hotbuild: “'; Strings.ru['hotbuild.compatibility.s036'] = 'занято хотбилдом зданий: «'
Strings.en['hotbuild.runtime.s001'] = 'Action is unavailable for the current selection.'; Strings.ru['hotbuild.runtime.s001'] = 'Действие недоступно для текущего выделения.'
Strings.en['hotbuild.runtime.s002'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.runtime.s002'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.runtime.s003'] = 'Action is unavailable'; Strings.ru['hotbuild.runtime.s003'] = 'Действие недоступно'
Strings.en['hotbuild.runtime.s004'] = 'Hotbuild profile is corrupted or has an unknown version; key assignments were not updated.'; Strings.ru['hotbuild.runtime.s004'] = 'Профиль Hotbuild повреждён или имеет неизвестную версию; назначения клавиш не обновлены.'
Strings.en['hotbuild.runtime.s005'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.runtime.s005'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.runtime.s006'] = 'Multifunction binding is unavailable: '; Strings.ru['hotbuild.runtime.s006'] = 'Мультифункциональный бинд недоступен: '
Strings.en['hotbuild.runtime.s007'] = 'Absolute binding is unavailable.'; Strings.ru['hotbuild.runtime.s007'] = 'Абсолютный бинд недоступен.'
Strings.en['hotbuild.runtime.s008'] = 'No empty-selection action is assigned to the absolute binding.'; Strings.ru['hotbuild.runtime.s008'] = 'В абсолютном бинде не назначено действие пустого выделения.'
Strings.en['hotbuild.runtime.s009'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.runtime.s009'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.runtime.s010'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.runtime.s010'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.runtime.s011'] = 'Action is unavailable.'; Strings.ru['hotbuild.runtime.s011'] = 'Действие недоступно.'
Strings.en['hotbuild.runtime.s012'] = 'Action is unavailable for the current selection.'; Strings.ru['hotbuild.runtime.s012'] = 'Действие недоступно для текущего выделения.'
Strings.en['hotbuild.runtime.s013'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.runtime.s013'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.runtime.s014'] = 'Multifunction binding is unavailable.'; Strings.ru['hotbuild.runtime.s014'] = 'Мультифункциональный бинд недоступен.'
Strings.en['hotbuild.runtime.s015'] = 'No action is assigned for the current selection.'; Strings.ru['hotbuild.runtime.s015'] = 'Для текущего выделения нет назначенного действия.'
Strings.en['hotbuild.runtime.s016'] = 'Key assignment is unavailable.'; Strings.ru['hotbuild.runtime.s016'] = 'Назначение клавиши недоступно.'
Strings.en['hotbuild.runtime.s017'] = 'Key assignment is empty.'; Strings.ru['hotbuild.runtime.s017'] = 'Назначение клавиши пусто.'
Strings.en['hotbuild.runtime.s018'] = 'Hotbuild profile is corrupted or has an unknown version; saving is disabled.'; Strings.ru['hotbuild.runtime.s018'] = 'Профиль Hotbuild повреждён или имеет неизвестную версию; сохранение отключено.'
Strings.en['hotbuild.runtime.s019'] = 'Binding name: English letters, digits, and ASCII punctuation only.'; Strings.ru['hotbuild.runtime.s019'] = 'Название бинда: только английские буквы, цифры и знаки ASCII.'
Strings.en['hotbuild.runtime.s020'] = 'Unassign this preset from all keys first.'; Strings.ru['hotbuild.runtime.s020'] = 'Сначала снимите этот пресет со всех клавиш.'
Strings.en['hotbuild.runtime.s021'] = 'Saved.'; Strings.ru['hotbuild.runtime.s021'] = 'Сохранено.'
Strings.en['hotbuild.runtime.s022'] = 'Multifunction binding data is corrupted or has an unknown version.'; Strings.ru['hotbuild.runtime.s022'] = 'Данные мультифункциональных биндов повреждены или имеют неизвестную версию.'
Strings.en['hotbuild.runtime.s023'] = 'Cannot edit multifunction binding: the Hotbuild profile is corrupted or has an unknown version, so linked tiles cannot be checked.'; Strings.ru['hotbuild.runtime.s023'] = 'Нельзя изменить мультифункциональный бинд: профиль Hotbuild повреждён или имеет неизвестную версию, поэтому связанные плитки нельзя проверить.'
Strings.en['hotbuild.runtime.s024'] = 'Hotbuild profile is corrupted or has an unknown version; deleting context bindings is disabled.'; Strings.ru['hotbuild.runtime.s024'] = 'Профиль Hotbuild повреждён или имеет неизвестную версию; удаление контекстного бинда отключено.'
Strings.en['hotbuild.runtime.s025'] = 'Confirm deletion of this set and its listed assignments.'; Strings.ru['hotbuild.runtime.s025'] = 'Подтвердите удаление набора и перечисленных назначений.'
Strings.en['hotbuild.runtime.s026'] = 'Could not save: '; Strings.ru['hotbuild.runtime.s026'] = 'Не удалось сохранить: '
Strings.en['hotbuild.runtime.s027'] = 'Saved.'; Strings.ru['hotbuild.runtime.s027'] = 'Сохранено.'
Strings.en['hotbuild.templates.s001'] = 'Template '; Strings.ru['hotbuild.templates.s001'] = 'Шаблон '
Strings.en['hotbuild.templates.s002'] = 'Build template · '; Strings.ru['hotbuild.templates.s002'] = 'Шаблон строительства · '
Strings.en['hotbuild.templates.s003'] = ' buildings'; Strings.ru['hotbuild.templates.s003'] = ' построек'
Strings.en['hotbuild.templates.s004'] = ' build template'; Strings.ru['hotbuild.templates.s004'] = ' шаблон строительства'
Strings.en['hotbuild.templates.s005'] = 'Unit template · '; Strings.ru['hotbuild.templates.s005'] = 'Шаблон юнитов · '
Strings.en['hotbuild.templates.s006'] = ' units'; Strings.ru['hotbuild.templates.s006'] = ' юнитов'
Strings.en['hotbuild.templates.s007'] = ' unit template'; Strings.ru['hotbuild.templates.s007'] = ' шаблон юнитов'

Strings.en['hotbuild.keyboard_editor.s001'] = 'Assignments'; Strings.ru['hotbuild.keyboard_editor.s001'] = 'Назначения'
Strings.en['hotbuild.keyboard_editor.s002'] = 'Unassigned'; Strings.ru['hotbuild.keyboard_editor.s002'] = 'Не назначено'
Strings.en['hotbuild.keyboard_editor.s003'] = 'Unassigned'; Strings.ru['hotbuild.keyboard_editor.s003'] = 'Не назначено'
Strings.en['hotbuild.keyboard_editor.s004'] = ' · Repeat: '; Strings.ru['hotbuild.keyboard_editor.s004'] = ' · Повтор: '
Strings.en['hotbuild.keyboard_editor.s005'] = 'Build:'; Strings.ru['hotbuild.keyboard_editor.s005'] = 'Стройка:'
Strings.en['hotbuild.keyboard_editor.s006'] = 'Actions:'; Strings.ru['hotbuild.keyboard_editor.s006'] = 'Действия:'
Strings.en['hotbuild.keyboard_editor.s007'] = 'Occupied: '; Strings.ru['hotbuild.keyboard_editor.s007'] = 'Занято: '
Strings.en['hotbuild.keyboard_editor.s008'] = 'Double press'; Strings.ru['hotbuild.keyboard_editor.s008'] = 'Двойное нажатие'
Strings.en['hotbuild.keyboard_editor.s009'] = 'Choose an action for the second press:'; Strings.ru['hotbuild.keyboard_editor.s009'] = 'Выберите действие для повторного нажатия:'
Strings.en['hotbuild.keyboard_editor.stop_pair_hint'] = 'Factories: soft stop, then stop. Other selections: stop.'
Strings.ru['hotbuild.keyboard_editor.stop_pair_hint'] = 'Только заводы: мягкая, затем обычная. Остальные: обычная.'
Strings.en['hotbuild.keyboard_editor.s010'] = 'Could not save.'; Strings.ru['hotbuild.keyboard_editor.s010'] = 'Не удалось сохранить.'
Strings.en['hotbuild.keyboard_editor.s011'] = 'Double press saved.'; Strings.ru['hotbuild.keyboard_editor.s011'] = 'Двойное нажатие сохранено.'
Strings.en['hotbuild.keyboard_editor.s012'] = 'No repeat'; Strings.ru['hotbuild.keyboard_editor.s012'] = 'Без повтора'
Strings.en['hotbuild.keyboard_editor.s013'] = 'Could not save.'; Strings.ru['hotbuild.keyboard_editor.s013'] = 'Не удалось сохранить.'
Strings.en['hotbuild.keyboard_editor.s014'] = 'Double press disabled.'; Strings.ru['hotbuild.keyboard_editor.s014'] = 'Двойное нажатие отключено.'
Strings.en['hotbuild.keyboard_editor.s015'] = 'Close'; Strings.ru['hotbuild.keyboard_editor.s015'] = 'Закрыть'
Strings.en['hotbuild.keyboard_editor.s016'] = 'The slot is already empty.'; Strings.ru['hotbuild.keyboard_editor.s016'] = 'Слот уже пуст.'
Strings.en['hotbuild.keyboard_editor.s017'] = 'Could not clear assignment.'; Strings.ru['hotbuild.keyboard_editor.s017'] = 'Не удалось снять назначение.'
Strings.en['hotbuild.keyboard_editor.s018'] = 'Assignment cleared.'; Strings.ru['hotbuild.keyboard_editor.s018'] = 'Назначение снято.'
Strings.en['hotbuild.keyboard_editor.s019'] = 'Assignment cleared.'; Strings.ru['hotbuild.keyboard_editor.s019'] = 'Назначение снято.'
Strings.en['hotbuild.keyboard_editor.s020'] = 'Clear building'; Strings.ru['hotbuild.keyboard_editor.s020'] = 'Снять стройку'
Strings.en['hotbuild.keyboard_editor.s021'] = 'Clear actions'; Strings.ru['hotbuild.keyboard_editor.s021'] = 'Снять действия'
Strings.en['hotbuild.keyboard_editor.s022'] = 'Double press…'; Strings.ru['hotbuild.keyboard_editor.s022'] = 'Двойное нажатие…'
Strings.en['hotbuild.keyboard_editor.s023'] = 'Actions'; Strings.ru['hotbuild.keyboard_editor.s023'] = 'Действия'
Strings.en['hotbuild.keyboard_editor.s024'] = 'Multifunction'; Strings.ru['hotbuild.keyboard_editor.s024'] = 'Мультибинды'
Strings.en['hotbuild.keyboard_editor.s025'] = 'Hotbuild presets'; Strings.ru['hotbuild.keyboard_editor.s025'] = 'Пресеты Hotbuild'
Strings.en['hotbuild.keyboard_editor.s026'] = 'Could not assign combination.'; Strings.ru['hotbuild.keyboard_editor.s026'] = 'Не удалось назначить сочетание.'
Strings.en['hotbuild.keyboard_editor.s027'] = 'Assignment saved.'; Strings.ru['hotbuild.keyboard_editor.s027'] = 'Назначение сохранено.'
Strings.en['hotbuild.keyboard_editor.s028'] = 'Untitled'; Strings.ru['hotbuild.keyboard_editor.s028'] = 'Без названия'
Strings.en['hotbuild.keyboard_editor.s029'] = '[OLD] '; Strings.ru['hotbuild.keyboard_editor.s029'] = '[СТАРЫЙ] '
Strings.en['hotbuild.keyboard_editor.s030'] = 'Could not assign combination.'; Strings.ru['hotbuild.keyboard_editor.s030'] = 'Не удалось назначить сочетание.'
Strings.en['hotbuild.keyboard_editor.s031'] = 'Link assignments?'; Strings.ru['hotbuild.keyboard_editor.s031'] = 'Связать назначения?'
Strings.en['hotbuild.keyboard_editor.s032'] = 'Reassign?'; Strings.ru['hotbuild.keyboard_editor.s032'] = 'Хотите переназначить?'
Strings.en['hotbuild.keyboard_editor.s033'] = 'Combination is occupied.'; Strings.ru['hotbuild.keyboard_editor.s033'] = 'Сочетание занято.'
Strings.en['hotbuild.keyboard_editor.s034'] = 'Set to be replaced: '; Strings.ru['hotbuild.keyboard_editor.s034'] = 'Заменится набор: '
Strings.en['hotbuild.keyboard_editor.s035'] = 'The set will be linked to the preset.'; Strings.ru['hotbuild.keyboard_editor.s035'] = 'Набор будет подключён к пресету.'
Strings.en['hotbuild.keyboard_editor.s036'] = 'The link applies to this key combination.'; Strings.ru['hotbuild.keyboard_editor.s036'] = 'Связь задаётся для этого сочетания клавиш.'
Strings.en['hotbuild.keyboard_editor.s037'] = 'Cancel'; Strings.ru['hotbuild.keyboard_editor.s037'] = 'Отмена'
Strings.en['hotbuild.keyboard_editor.s038'] = 'Link'; Strings.ru['hotbuild.keyboard_editor.s038'] = 'Связать'
Strings.en['hotbuild.keyboard_editor.s039'] = 'Reassign'; Strings.ru['hotbuild.keyboard_editor.s039'] = 'Переназначить'
Strings.en['hotbuild.keyboard_editor.s040'] = 'List is empty'; Strings.ru['hotbuild.keyboard_editor.s040'] = 'Список пуст'
Strings.en['hotbuild.keyboard_editor.s041'] = ' of '; Strings.ru['hotbuild.keyboard_editor.s041'] = ' из '
Strings.en['hotbuild.keyboard_editor.s042'] = 'Close'; Strings.ru['hotbuild.keyboard_editor.s042'] = 'Закрыть'
Strings.en['hotbuild.keyboard_editor.s043'] = 'Red outline: another mod or FAF binding. Hover for the current combination.'; Strings.ru['hotbuild.keyboard_editor.s043'] = 'Красная рамка — назначение FAF или другого мода. Наведите для подробностей.'
Strings.en['hotbuild.keyboard_editor.s044'] = 'This combination has no assignment.'; Strings.ru['hotbuild.keyboard_editor.s044'] = 'На этом сочетании нет назначения.'
Strings.en['hotbuild.keyboard_editor.s045'] = 'Could not clear assignment.'; Strings.ru['hotbuild.keyboard_editor.s045'] = 'Не удалось снять назначение.'
Strings.en['hotbuild.keyboard_editor.s046'] = 'Assignments cleared.'; Strings.ru['hotbuild.keyboard_editor.s046'] = 'Назначения сняты.'
Strings.en['hotbuild.keyboard_editor.s047'] = '+ Shift'; Strings.ru['hotbuild.keyboard_editor.s047'] = '+ Shift'
Strings.en['hotbuild.keyboard_editor.s048'] = 'Shift is already selected.'; Strings.ru['hotbuild.keyboard_editor.s048'] = 'Shift уже выбрана.'
Strings.en['hotbuild.context_model.s001'] = 'Invalid binding ID'; Strings.ru['hotbuild.context_model.s001'] = 'Некорректный ID бинда'
Strings.en['hotbuild.context_model.s002'] = 'Unknown binding field'; Strings.ru['hotbuild.context_model.s002'] = 'Неизвестное поле бинда'
Strings.en['hotbuild.context_model.s003'] = 'Binding name is required'; Strings.ru['hotbuild.context_model.s003'] = 'Название бинда обязательно'
Strings.en['hotbuild.context_model.s004'] = 'Invalid absolute binding mode'; Strings.ru['hotbuild.context_model.s004'] = 'Некорректный режим абсолютного бинда'
Strings.en['hotbuild.context_model.s005'] = 'Name must be 1–128 bytes long'; Strings.ru['hotbuild.context_model.s005'] = 'Название должно содержать от 1 до 128 байт'
Strings.en['hotbuild.context_model.s006'] = 'Entries must form a contiguous list'; Strings.ru['hotbuild.context_model.s006'] = 'Состав должен быть непрерывным списком'
Strings.en['hotbuild.context_model.s007'] = 'Row count must be between 0 and 64'; Strings.ru['hotbuild.context_model.s007'] = 'Число строк должно быть от 0 до 64'
Strings.en['hotbuild.context_model.s008'] = 'Invalid row '; Strings.ru['hotbuild.context_model.s008'] = 'Некорректная строка '
Strings.en['hotbuild.context_model.s009'] = 'Unknown row field'; Strings.ru['hotbuild.context_model.s009'] = 'Неизвестное поле строки'
Strings.en['hotbuild.context_model.s010'] = 'Invalid extra action ID'; Strings.ru['hotbuild.context_model.s010'] = 'Некорректный ID дополнительного действия'
Strings.en['hotbuild.context_model.s011'] = 'Duplicate context: '; Strings.ru['hotbuild.context_model.s011'] = 'Контекст повторяется: '
Strings.en['hotbuild.context_model.s012'] = 'Fallback action is only valid for selection'; Strings.ru['hotbuild.context_model.s012'] = 'Резервное действие допустимо только для выбора'
Strings.en['hotbuild.context_model.s013'] = 'Fallback action is not supported by context '; Strings.ru['hotbuild.context_model.s013'] = 'Резервное действие не поддерживается контекстом '
Strings.en['hotbuild.context_model.s014'] = 'Unknown context: '; Strings.ru['hotbuild.context_model.s014'] = 'Неизвестный контекст: '
Strings.en['hotbuild.context_model.s015'] = 'Invalid child context mode'; Strings.ru['hotbuild.context_model.s015'] = 'Некорректный режим дочернего контекста'
Strings.en['hotbuild.context_model.s016'] = 'Custom action requires a valid ID'; Strings.ru['hotbuild.context_model.s016'] = 'Для собственного действия нужен корректный ID'
Strings.en['hotbuild.context_model.s017'] = 'Action '; Strings.ru['hotbuild.context_model.s017'] = 'Действие '
Strings.en['hotbuild.context_model.s018'] = ' does not support context '; Strings.ru['hotbuild.context_model.s018'] = ' не поддерживает контекст '
Strings.en['hotbuild.context_model.s019'] = 'Action is not supported by child context '; Strings.ru['hotbuild.context_model.s019'] = 'Действие не поддерживается дочернему контексту '
Strings.en['hotbuild.context_model.s020'] = 'Quick repeat is not supported by context '; Strings.ru['hotbuild.context_model.s020'] = 'Быстрый повтор не поддерживается контекстом '
Strings.en['hotbuild.context_model.s021'] = 'A primary action is required before adding extra actions'; Strings.ru['hotbuild.context_model.s021'] = 'Для дополнительных действий нужно основное действие'
Strings.en['hotbuild.context_model.s022'] = 'Invalid action in row '; Strings.ru['hotbuild.context_model.s022'] = 'Некорректное действие в строке '
Strings.en['hotbuild.context_model.s023'] = 'Unknown action: '; Strings.ru['hotbuild.context_model.s023'] = 'Неизвестное действие: '
Strings.en['hotbuild.context_model.s024'] = 'Action '; Strings.ru['hotbuild.context_model.s024'] = 'Действие '
Strings.en['hotbuild.context_model.s025'] = ' does not support context '; Strings.ru['hotbuild.context_model.s025'] = ' не поддерживает контекст '
Strings.en['hotbuild.context_model.s026'] = 'Quick repeat is not supported by context '; Strings.ru['hotbuild.context_model.s026'] = 'Быстрый повтор не поддерживается контекстом '
Strings.en['hotbuild.context_model.s027'] = 'Mode is only valid for a child row'; Strings.ru['hotbuild.context_model.s027'] = 'Режим допустим только для дочерней строки'
Strings.en['hotbuild.context_model.s028'] = 'ContextActions catalog is missing'; Strings.ru['hotbuild.context_model.s028'] = 'Не передан каталог ContextActions'
Strings.en['hotbuild.context_model.s029'] = 'Maximum bindings: 64'; Strings.ru['hotbuild.context_model.s029'] = 'Максимум биндов: 64'
Strings.en['hotbuild.context_model.s030'] = 'Profile is corrupted or the action catalog is unavailable; saving is disabled'; Strings.ru['hotbuild.context_model.s030'] = 'Профиль повреждён или каталог действий недоступен; сохранение запрещено'
Strings.en['hotbuild.context_model.s031'] = 'Maximum of 64 bindings exceeded'; Strings.ru['hotbuild.context_model.s031'] = 'Превышен максимум в 64 бинда'
Strings.en['hotbuild.context_model.s032'] = 'Duplicate binding ID'; Strings.ru['hotbuild.context_model.s032'] = 'Повторный ID бинда'
Strings.en['hotbuild.context_model.s033'] = 'Binding '; Strings.ru['hotbuild.context_model.s033'] = 'Бинд '
Strings.en['hotbuild.context_model.s034'] = ': multiple old under-cursor actions; choose an action manually for the new context'; Strings.ru['hotbuild.context_model.s034'] = ': несколько прежних действий под курсором; выберите действие для нового контекста вручную'
Strings.en['hotbuild.context_model.s035'] = 'Binding '; Strings.ru['hotbuild.context_model.s035'] = 'Бинд '
Strings.en['hotbuild.context_model.s036'] = ': unknown context or unsupported action '; Strings.ru['hotbuild.context_model.s036'] = ': неизвестный контекст или неприменимое действие '
Strings.en['hotbuild.context_repeat.s001'] = 'Key is held down'; Strings.ru['hotbuild.context_repeat.s001'] = 'Клавиша удерживается'
Strings.en['hotbuild.context_repeat.s002'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.context_repeat.s002'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.context_repeat.s003'] = 'Action is unavailable for selection'; Strings.ru['hotbuild.context_repeat.s003'] = 'Действие недоступно для выделения'
Strings.en['hotbuild.keyboard.mouse4'] = 'Mouse 4'; Strings.ru['hotbuild.keyboard.mouse4'] = 'Мышь 4'
Strings.en['hotbuild.keyboard.mouse5'] = 'Mouse 5'; Strings.ru['hotbuild.keyboard.mouse5'] = 'Мышь 5'

Strings.en['hotbuild.identity.reserved'] = 'This ID is reserved by saved data.'; Strings.ru['hotbuild.identity.reserved'] = 'Этот ID занят сохранёнными данными.'
Strings.en['hotbuild.identity.ambiguous'] = 'Cannot delete: a duplicate or over-limit record may become active.'; Strings.ru['hotbuild.identity.ambiguous'] = 'Нельзя удалить: скрытая запись может стать активной.'
Strings.en['hotbuild.identity.unreadable'] = 'Saved assignments are unreadable; ownership cannot be checked.'; Strings.ru['hotbuild.identity.unreadable'] = 'Сохранённые назначения нечитаемы; невозможно проверить принадлежность.'

Strings.en['hotbuild.identity.normal'] = 'Normal'; Strings.ru['hotbuild.identity.normal'] = 'Обычная'
Strings.en['hotbuild.identity.debug'] = 'Debug'; Strings.ru['hotbuild.identity.debug'] = 'Отладочная'
Strings.en['hotbuild.identity.effective'] = 'Effective'; Strings.ru['hotbuild.identity.effective'] = 'Действующая'
Strings.en['hotbuild.identity.conflict'] = 'Replace the conflicting assignments on this key?'; Strings.ru['hotbuild.identity.conflict'] = 'Заменить конфликтующие назначения этой клавиши?'

-- Hotbuild demo and independent practice topics.
Strings.en['hotbuild.tour.open'] = 'Tutorial'
Strings.ru['hotbuild.tour.open'] = 'Обучение'
Strings.en['hotbuild.tour.exit'] = 'Exit tutorial'
Strings.ru['hotbuild.tour.exit'] = 'Выйти из обучения'
Strings.en['hotbuild.tour.home'] = 'All topics'
Strings.ru['hotbuild.tour.home'] = 'Все темы'
Strings.en['hotbuild.tour.back'] = 'Back'
Strings.ru['hotbuild.tour.back'] = 'Назад'
Strings.en['hotbuild.tour.next'] = 'Next'
Strings.ru['hotbuild.tour.next'] = 'Далее'
Strings.en['hotbuild.tour.finish'] = 'My settings'
Strings.ru['hotbuild.tour.finish'] = 'К моим настройкам'
Strings.en['hotbuild.tour.skip'] = 'Skip'
Strings.ru['hotbuild.tour.skip'] = 'Пропустить'
Strings.en['hotbuild.tour.done'] = 'Done'
Strings.ru['hotbuild.tour.done'] = 'Готово'
Strings.en['hotbuild.tour.restart'] = 'Restart'
Strings.ru['hotbuild.tour.restart'] = 'Заново'
Strings.en['hotbuild.tour.title'] = 'How Hotbuild works'
Strings.ru['hotbuild.tour.title'] = 'Как работает Hotbuild'
Strings.en['hotbuild.tour.safe'] = 'Practice never changes your settings or issues orders. Esc returns to the editor.'
Strings.ru['hotbuild.tour.safe'] = 'Это тренировка. Настройки не изменятся, юниты не получат приказов. Esc — выход в редактор.'
Strings.en['hotbuild.tour.bound'] = 'Assigned to %s in this example'
Strings.ru['hotbuild.tour.bound'] = 'В примере назначено на %s'
Strings.en['hotbuild.tour.start'] = 'How to set up W'
Strings.ru['hotbuild.tour.start'] = 'Как настроить W'
Strings.en['hotbuild.tour.topics'] = 'More examples'
Strings.ru['hotbuild.tour.topics'] = 'Другие примеры'
Strings.en['hotbuild.tour.resume'] = 'Resume: %s'
Strings.ru['hotbuild.tour.resume'] = 'Продолжить: %s'
Strings.en['hotbuild.tour.progress'] = '%s   ·   %d / %d'
Strings.ru['hotbuild.tour.progress'] = '%s   ·   %d / %d'
Strings.en['hotbuild.tour.factory'] = 'Land factory'
Strings.ru['hotbuild.tour.factory'] = 'Сухопутный завод'
Strings.en['hotbuild.tour.energy'] = 'Power generator'
Strings.ru['hotbuild.tour.energy'] = 'Генератор энергии'
Strings.en['hotbuild.tour.engineer'] = 'Engineer'
Strings.ru['hotbuild.tour.engineer'] = 'Инженер'
Strings.en['hotbuild.tour.air'] = 'Air factory'
Strings.ru['hotbuild.tour.air'] = 'Авиазавод'
Strings.en['hotbuild.tour.intro1'] = 'Setting up W'
Strings.ru['hotbuild.tour.intro1'] = 'Настройка W'
Strings.en['hotbuild.tour.intro2'] = 'Building order'
Strings.ru['hotbuild.tour.intro2'] = 'Порядок построек'
Strings.en['hotbuild.tour.sub2'] = 'Cycle between a generator and a factory'
Strings.ru['hotbuild.tour.sub2'] = 'Генератор и завод на одной клавише'
Strings.en['hotbuild.tour.intro3'] = 'Templates and queues'
Strings.ru['hotbuild.tour.intro3'] = 'Шаблоны и очереди'
Strings.en['hotbuild.tour.sub3'] = 'Build or queue two things at once'
Strings.ru['hotbuild.tour.sub3'] = 'Два генератора или два инженера за раз'
Strings.en['hotbuild.tour.intro4'] = 'W and Shift+W'
Strings.ru['hotbuild.tour.intro4'] = 'W и Shift+W'
Strings.en['hotbuild.tour.sub4'] = 'Assign both shortcuts or just one'
Strings.ru['hotbuild.tour.sub4'] = 'Как назначить оба сочетания или одно'
Strings.en['hotbuild.tour.intro5'] = 'Double press'
Strings.ru['hotbuild.tour.intro5'] = 'Двойное нажатие'
Strings.en['hotbuild.tour.sub5'] = 'Select the ACU, then use Overcharge'
Strings.ru['hotbuild.tour.sub5'] = 'Выбор командира и Overcharge на V'
Strings.en['hotbuild.tour.intro6'] = 'Multifunction keys'
Strings.ru['hotbuild.tour.intro6'] = 'Мультибинды'
Strings.en['hotbuild.tour.sub6'] = 'Change what C does with your selection'
Strings.ru['hotbuild.tour.sub6'] = 'Как действие C зависит от выделения'
Strings.en['hotbuild.tour.intro7'] = 'Groups and chains'
Strings.ru['hotbuild.tour.intro7'] = 'Группы и цепочки'
Strings.en['hotbuild.tour.sub7'] = 'Find where a unit gets its order'
Strings.ru['hotbuild.tour.sub7'] = 'Откуда берётся приказ у юнита'
Strings.en['hotbuild.tour.intro8'] = 'Claret commands'
Strings.ru['hotbuild.tour.intro8'] = 'Команды Claret'
Strings.en['hotbuild.tour.sub8'] = 'Idle engineers, ranges and selection lock'
Strings.ru['hotbuild.tour.sub8'] = 'Свободные инженеры, радиусы и блокировка'
Strings.en['hotbuild.tour.intro9'] = 'Import my hotkeys'
Strings.ru['hotbuild.tour.intro9'] = 'Перенос биндов'
Strings.en['hotbuild.tour.sub9'] = 'Check the proposed assignments'
Strings.ru['hotbuild.tour.sub9'] = 'Как проверить назначения перед переносом'
Strings.en['hotbuild.tour.step.cell'] = 'New Hotbuild is open. Click + in the UEF column to add a building.'
Strings.ru['hotbuild.tour.step.cell'] = 'Уже открыт «Новый хотбилд». Добавьте постройку через + в столбце UEF.'
Strings.en['hotbuild.tour.step.pick'] = 'Choose the T1 land factory.'
Strings.ru['hotbuild.tour.step.pick'] = 'Выберите сухопутный завод T1.'
Strings.en['hotbuild.tour.step.name'] = 'The factory is at the top. The T1 engineer is already in the lower grid. Save the preset.'
Strings.ru['hotbuild.tour.step.name'] = 'Сверху — завод, внизу для него уже выбран инженер T1. Сохраните набор.'
Strings.en['hotbuild.tour.step.press'] = 'On Keyboard, choose a free key. W is free in this example.'
Strings.ru['hotbuild.tour.step.press'] = 'На «Клавиатуре» выберите свободную клавишу. В примере это W.'
Strings.en['hotbuild.tour.step.assign'] = 'Choose “%s” under Claret → Hotbuild presets.'
Strings.ru['hotbuild.tour.step.assign'] = 'В разделе Claret → «Пресеты Hotbuild» выберите «%s».'
Strings.en['hotbuild.tour.step.order'] = 'Move the generator above the factory with the up arrow.'
Strings.ru['hotbuild.tour.step.order'] = 'Поднимите генератор выше завода стрелкой вверх.'
Strings.en['hotbuild.tour.step.cycle'] = 'Click W here twice. Watch which building the engineer gets each time.'
Strings.ru['hotbuild.tour.step.cycle'] = 'Нажмите W на карточке два раза и проследите за рамкой.'
Strings.en['hotbuild.tour.step.checklist'] = 'In All buildings, open In presets to find the factory’s key.'
Strings.ru['hotbuild.tour.step.checklist'] = 'Чтобы найти клавишу завода, откройте «Все постройки» → «В наборах».'
Strings.en['hotbuild.tour.step.templates'] = 'Hover over Power x2 to preview the building template.'
Strings.ru['hotbuild.tour.step.templates'] = 'Наведите мышь на Power x2, чтобы увидеть схему построек.'
Strings.en['hotbuild.tour.step.queues'] = 'Now hover over Engineers x2 in the factory list.'
Strings.ru['hotbuild.tour.step.queues'] = 'А теперь наведите мышь на Engineers x2 в списке заказов завода.'
Strings.en['hotbuild.tour.step.both'] = 'Shift is already on. Assign the preset to Shift+W alone.'
Strings.ru['hotbuild.tour.step.both'] = 'Shift уже включён. Назначьте набор только на Shift+W.'
Strings.en['hotbuild.tour.step.plus'] = 'Now plain W is open. Assign both W and Shift+W in one click.'
Strings.ru['hotbuild.tour.step.plus'] = 'Теперь открыта W. Назначьте набор сразу на W и Shift+W.'
Strings.en['hotbuild.tour.step.removekey'] = 'Right-click W to clear it. Shift+W and the preset will stay.'
Strings.ru['hotbuild.tour.step.removekey'] = 'Снимите назначение правым кликом по W. Сам набор и Shift+W сохранятся.'
Strings.en['hotbuild.tour.step.unlink'] = 'A build on W can take priority over the second press. Clear just the ACU action.'
Strings.ru['hotbuild.tour.step.unlink'] = 'Стройка на W может перехватить второе нажатие. Снимите только выбор командира.'
Strings.en['hotbuild.tour.step.search'] = 'V is free. Search for ACU under Actions.'
Strings.ru['hotbuild.tour.step.search'] = 'Открыта свободная V. Введите ACU в поиске действий.'
Strings.en['hotbuild.tour.step.extra'] = 'For the second press of V, choose Overcharge.'
Strings.ru['hotbuild.tour.step.extra'] = 'В меню «Двойное нажатие» выберите Overcharge.'
Strings.en['hotbuild.tour.step.tapRun'] = 'Click the on-screen V twice within 1.5 seconds.'
Strings.ru['hotbuild.tour.step.tapRun'] = 'Нажмите экранную V дважды за 1,5 секунды.'
Strings.en['hotbuild.tour.step.select'] = 'For No selection, choose Select and focus ACU.'
Strings.ru['hotbuild.tour.step.select'] = 'Для строки «Ничего не выделено» назначьте выбор командира (ACU).'
Strings.en['hotbuild.tour.step.shot'] = 'For the ACU row, choose Overcharge. It runs when the ACU is already selected.'
Strings.ru['hotbuild.tour.step.shot'] = 'Для строки ACU выберите Overcharge. Он сработает, когда командир уже выделен.'
Strings.en['hotbuild.tour.step.protect'] = 'Replace selection is on. Enable Keep selected builders to protect engineers.'
Strings.ru['hotbuild.tour.step.protect'] = 'Включена замена выделения. Чтобы не терять инженеров, включите защиту строителей.'
Strings.en['hotbuild.tour.step.contextRun'] = 'Commander is assigned to C under Multifunction. Click C twice, with any pause.'
Strings.ru['hotbuild.tour.step.contextRun'] = 'В «Мультибиндах» набор Commander назначен на C. Нажмите экранную C дважды с любой паузой.'
Strings.en['hotbuild.tour.step.inherit'] = 'Air has Patrol. Disable it for fighters, then restore it with Inherit.'
Strings.ru['hotbuild.tour.step.inherit'] = 'Отключите общий патруль для истребителей, затем верните его через «Наследовать».'
Strings.en['hotbuild.tour.step.chain'] = 'An upgrade chain uses the Extractors row. Click Go to source to find its first action.'
Strings.ru['hotbuild.tour.step.chain'] = 'Строку «Добытчики» заняла цепочка улучшений. Нажмите «К цепочке», чтобы найти её начало.'
Strings.en['hotbuild.tour.step.idleRun'] = 'Here W adds one idle engineer per click. Select both engineers.'
Strings.ru['hotbuild.tour.step.idleRun'] = 'В этом примере W добавляет по одному свободному инженеру. Выберите обоих.'
Strings.en['hotbuild.tour.step.tools'] = 'In Exclusives, find the group that shows weapon range.'
Strings.ru['hotbuild.tour.step.tools'] = 'В «Эксклюзиве» найдите раздел, который показывает дальность стрельбы.'
Strings.en['hotbuild.tour.step.lock'] = 'Lock just the unit under the cursor.'
Strings.ru['hotbuild.tour.step.lock'] = 'Заблокируйте только юнита под курсором.'
Strings.en['hotbuild.tour.step.layout'] = 'Open Import my hotkeys to review the changes.'
Strings.ru['hotbuild.tour.step.layout'] = 'Нажмите «Перенести мои бинды», чтобы увидеть список изменений.'
Strings.en['hotbuild.tour.step.compare'] = 'Find the row that imports W into Claret.'
Strings.ru['hotbuild.tour.step.compare'] = 'Найдите строку переноса W в Claret.'

-- Exercise feedback.
Strings.ru['hotbuild.tour.try.emptyName'] = 'Введите название, например Start.'
Strings.en['hotbuild.tour.try.emptyName'] = 'Enter a name, such as Start.'
Strings.ru['hotbuild.tour.try.latin'] = 'Используйте латиницу, например Base1.'
Strings.en['hotbuild.tour.try.latin'] = 'Use Latin letters, for example Base1.'
Strings.ru['hotbuild.tour.try.named'] = 'Название можно изменить. Используйте латиницу.'
Strings.en['hotbuild.tour.try.named'] = 'You can rename the preset using Latin letters.'
Strings.ru['hotbuild.tour.try.noBuildings'] = 'Совпадений нет. Сотрите часть запроса или попробуйте 0101.'
Strings.en['hotbuild.tour.try.noBuildings'] = 'No matches. Delete part of your query or try 0101.'
Strings.ru['hotbuild.tour.try.pickHint'] = 'Аналоги для других фракций заполнят пустые клетки автоматически.'
Strings.en['hotbuild.tour.try.pickHint'] = 'Matching factories for other factions fill empty cells automatically.'
Strings.ru['hotbuild.tour.try.airWrong'] = 'Это авиазавод. Для инженера нужен сухопутный завод.'
Strings.en['hotbuild.tour.try.airWrong'] = 'That is an air factory. Engineers need a land factory.'
Strings.ru['hotbuild.tour.try.energyWrong'] = 'Это генератор. Нужен сухопутный завод.'
Strings.en['hotbuild.tour.try.energyWrong'] = 'That is a generator. Choose the land factory.'
Strings.ru['hotbuild.tour.try.acuHint'] = 'ACU — английское сокращение для командира (БМК).'
Strings.en['hotbuild.tour.try.acuHint'] = 'ACU is short for Armored Command Unit, your commander.'
Strings.ru['hotbuild.tour.try.noActions'] = 'Ничего не найдено. Очистите поле и введите ACU латиницей.'
Strings.en['hotbuild.tour.try.noActions'] = 'No results. Clear the field and type ACU.'
Strings.ru['hotbuild.tour.try.narrow'] = 'Пока подходят разные команды. Уточните запрос до select_acu.'
Strings.en['hotbuild.tour.try.narrow'] = 'Several commands may match. Narrow the search to select_acu.'
Strings.ru['hotbuild.tour.try.acuFound'] = 'Первое нажатие V выберет командира и перенесёт к нему камеру.'
Strings.en['hotbuild.tour.try.acuFound'] = 'The first press of V selects and focuses the ACU.'
Strings.ru['hotbuild.tour.try.twoPower'] = 'На схеме два генератора. При размещении они сохранят это расположение.'
Strings.en['hotbuild.tour.try.twoPower'] = 'The preview shows two generators. Placing the template keeps that arrangement.'
Strings.ru['hotbuild.tour.try.twoEngineers'] = 'Одно нажатие закажет двух инженеров. Для каждой фракции нужна своя очередь.'
Strings.en['hotbuild.tour.try.twoEngineers'] = 'One press queues two engineers. Each faction needs its own queue template.'
Strings.ru['hotbuild.tour.try.freeItems'] = 'Здесь только свободные постройки. Откройте соседнюю вкладку «В наборах».'
Strings.en['hotbuild.tour.try.freeItems'] = 'Only unassigned buildings appear here. Try the In presets tab.'
Strings.ru['hotbuild.tour.try.assignedItems'] = 'Слева видно имя набора и W. В обычном обзоре по ним тоже можно искать.'
Strings.en['hotbuild.tour.try.assignedItems'] = 'The left column shows the preset and W. You can search for either in the editor.'
Strings.ru['hotbuild.tour.try.disabled'] = 'Теперь у истребителей нет приказа. Верните общий патруль кнопкой «Наследовать».'
Strings.en['hotbuild.tour.try.disabled'] = 'Fighters now have no order. Click Inherit to restore Patrol.'
Strings.ru['hotbuild.tour.try.restored'] = 'Истребители снова патрулируют по приказу группы «Авиация».'
Strings.en['hotbuild.tour.try.restored'] = 'Fighters once again inherit Patrol from Air.'
Strings.ru['hotbuild.tour.try.disableFirst'] = 'Патруль уже унаследован. Сначала отключите его для истребителей.'
Strings.en['hotbuild.tour.try.disableFirst'] = 'Fighters already inherit Patrol. Disable it for fighters first.'
Strings.ru['hotbuild.tour.try.source'] = 'Начало — «Ничего не выделено». Здесь можно изменить или снять цепочку.'
Strings.en['hotbuild.tour.try.source'] = 'The chain starts in No selection. Change or remove it here.'
Strings.ru['hotbuild.tour.try.shiftOnly'] = 'Щелчок по названию меняет только открытое сочетание.'
Strings.en['hotbuild.tour.try.shiftOnly'] = 'Clicking the name changes only the current shortcut.'
Strings.ru['hotbuild.tour.try.plainOnly'] = 'Так назначится только W. Попробуйте маленькую кнопку справа.'
Strings.en['hotbuild.tour.try.plainOnly'] = 'This sets W alone. Try the smaller button on the right.'
Strings.ru['hotbuild.tour.try.shiftAlready'] = 'Shift уже выбран. Для одного сочетания нажмите на название набора.'
Strings.en['hotbuild.tour.try.shiftAlready'] = 'Shift is already selected. Click the preset name to assign just this combination.'
Strings.ru['hotbuild.tour.try.shiftBoth'] = '«+ Shift» назначает оба сочетания. В своём профиле проверьте, свободны ли оба.'
Strings.en['hotbuild.tour.try.shiftBoth'] = '+ Shift assigns both combinations. Check that both are free in your own profile.'
Strings.ru['hotbuild.tour.try.lockOne'] = 'Shift временно вернёт юнита в выделение. Повтор команды снимет замок.'
Strings.en['hotbuild.tour.try.lockOne'] = 'Hold Shift to include the unit temporarily. Repeat the command to unlock.'
Strings.ru['hotbuild.tour.try.lockGroup'] = 'Так вы заблокируете всех выделенных. Найдите вариант «под курсором».'
Strings.en['hotbuild.tour.try.lockGroup'] = 'That locks the entire selection. Look for “under cursor”.'
Strings.ru['hotbuild.tour.try.replaceW'] = 'На W появится редактируемый набор Claret. Сначала сделайте копию Game.prefs.'
Strings.en['hotbuild.tour.try.replaceW'] = 'W keeps its key and gets an editable Claret set. Back up Game.prefs first.'
Strings.ru['hotbuild.tour.try.emptyKey'] = 'Найдите W в первом столбце.'
Strings.en['hotbuild.tour.try.emptyKey'] = 'Find W in the first column.'
Strings.ru['hotbuild.tour.try.storage'] = 'Это обстройка добытчиков. Дальность ищите в «Радиусах».'
Strings.en['hotbuild.tour.try.storage'] = 'This builds around extractors. Try Range rings.'
Strings.ru['hotbuild.tour.try.marker'] = 'Метка сообщает союзникам об объекте под курсором. Попробуйте другой раздел.'
Strings.en['hotbuild.tour.try.marker'] = 'A marker tells allies about the object under the cursor. Try another group.'
Strings.ru['hotbuild.tour.try.rings'] = 'Верно. Кольца показывают доступные радиусы объекта, в том числе обзор.'
Strings.en['hotbuild.tour.try.rings'] = 'Correct. Rings show available ranges, including vision.'
Strings.ru['hotbuild.tour.try.locks'] = 'Здесь можно заблокировать юнитов. Дальность ищите в «Радиусах».'
Strings.en['hotbuild.tour.try.locks'] = 'This group locks units. Look for Range rings.'
Strings.ru['hotbuild.tour.try.move'] = 'Это движение. Для мощного выстрела найдите Overcharge.'
Strings.en['hotbuild.tour.try.move'] = 'That orders movement. Look for Overcharge to fire a powerful shot.'
Strings.ru['hotbuild.tour.try.patrol'] = 'Патруль задаёт маршрут. Для выстрела выберите Overcharge.'
Strings.en['hotbuild.tour.try.patrol'] = 'Patrol sets a route. Choose Overcharge for the shot.'
Strings.ru['hotbuild.tour.try.engineer'] = 'Инженер'
Strings.en['hotbuild.tour.try.engineer'] = 'Engineer'
Strings.ru['hotbuild.tour.try.nothing'] = 'Снять выделение'
Strings.en['hotbuild.tour.try.nothing'] = 'Deselect all'
Strings.ru['hotbuild.tour.try.tank'] = 'Танк'
Strings.en['hotbuild.tour.try.tank'] = 'Tank'
Strings.ru['hotbuild.tour.try.builder'] = 'Выбран инженер. Проверьте C.'
Strings.en['hotbuild.tour.try.builder'] = 'Engineer selected. Try C.'
Strings.ru['hotbuild.tour.try.power'] = 'Строка 01 — генератор. Ещё одно нажатие выберет завод.'
Strings.en['hotbuild.tour.try.power'] = 'Row 01: generator. Press again for the factory.'
Strings.ru['hotbuild.tour.try.place'] = 'Строка 02 — завод. W перебирает доступные постройки сверху вниз.'
Strings.en['hotbuild.tour.try.place'] = 'Row 02: factory. W cycles through available buildings from top to bottom.'
Strings.en['hotbuild.tour.try.expired'] = 'Time is up. Click V twice to try again.'
Strings.ru['hotbuild.tour.try.expired'] = 'Время вышло. Чтобы повторить, дважды нажмите V.'
Strings.ru['hotbuild.tour.try.armed'] = 'БМК выбран. Ещё раз нажмите V в течение 1,5 секунды.'
Strings.en['hotbuild.tour.try.armed'] = 'ACU selected. Click V again within 1.5 seconds.'
Strings.ru['hotbuild.tour.try.late'] = 'Отсчёт начался заново. Ещё раз нажмите V.'
Strings.en['hotbuild.tour.try.late'] = 'The timer restarted. Click V again.'
Strings.ru['hotbuild.tour.try.fired'] = 'Успели! В игре включится Overcharge, если он доступен командиру.'
Strings.en['hotbuild.tour.try.fired'] = 'In time! Overcharge activates if your ACU can use it.'
Strings.ru['hotbuild.tour.try.none'] = 'Ничего не выделено. Нажмите C, чтобы выбрать командира.'
Strings.en['hotbuild.tour.try.none'] = 'Nothing selected. Click C to select the ACU.'
Strings.ru['hotbuild.tour.try.tankSelected'] = 'Выбран танк. У него нет своего действия. Проверьте C.'
Strings.en['hotbuild.tour.try.tankSelected'] = 'Tank selected. It has no action of its own. Try C.'
Strings.ru['hotbuild.tour.try.replaced'] = 'Вместо танка выбран БМК. Так работает «Заменять выделение». Нажмите C ещё раз.'
Strings.en['hotbuild.tour.try.replaced'] = 'The ACU replaced the tank because Replace selection is on. Click C again.'
Strings.ru['hotbuild.tour.try.selected'] = 'Выбран БМК. Теперь сработает строка ACU. Нажмите C ещё раз.'
Strings.en['hotbuild.tour.try.selected'] = 'ACU selected. Its own row now applies. Click C again.'
Strings.ru['hotbuild.tour.try.kept'] = 'Защита строителей сохранила выделение инженера. Сравните с танком.'
Strings.en['hotbuild.tour.try.kept'] = 'Keep selected builders protected the engineer. Compare with a tank.'
Strings.ru['hotbuild.tour.try.shot'] = 'Командир готов к Overcharge. Для C важно выделение, а не скорость нажатий.'
Strings.en['hotbuild.tour.try.shot'] = 'The ACU is ready for Overcharge. C checks your selection, not your timing.'
Strings.ru['hotbuild.tour.try.idleOne'] = 'Выбран ближайший свободный инженер. Нажмите W ещё раз.'
Strings.en['hotbuild.tour.try.idleOne'] = 'Nearest idle engineer selected. Click W again.'
Strings.ru['hotbuild.tour.try.idleTwo'] = 'Оба инженера выделены.'
Strings.en['hotbuild.tour.try.idleTwo'] = 'Both engineers are selected.'

-- Animated diagrams and their isolated sample assignments.
Strings.en['hotbuild.tour.flow.hotbuild'] = 'Hotbuild  ›'
Strings.ru['hotbuild.tour.flow.hotbuild'] = 'Хотбилд  ›'
Strings.en['hotbuild.tour.flow.contexts'] = 'Multifunction  ›'
Strings.ru['hotbuild.tour.flow.contexts'] = 'Мультибинд  ›'
Strings.en['hotbuild.tour.flow.assign'] = 'How to assign %s'
Strings.ru['hotbuild.tour.flow.assign'] = 'Как назначить %s'
Strings.en['hotbuild.tour.flow.pause'] = 'Pause'
Strings.ru['hotbuild.tour.flow.pause'] = 'Пауза'
Strings.en['hotbuild.tour.flow.play'] = 'Resume'
Strings.ru['hotbuild.tour.flow.play'] = 'Продолжить'
Strings.en['hotbuild.tour.flow.replay'] = 'Replay'
Strings.ru['hotbuild.tour.flow.replay'] = 'Сначала'
Strings.en['hotbuild.tour.flow.build'] = 'Hotbuild   /   Power on one key'
Strings.ru['hotbuild.tour.flow.build'] = 'Хотбилд   /   Генераторы на одной клавише'
Strings.en['hotbuild.tour.flow.buildHint'] = 'Each press of F cycles to the next building your engineer can build.'
Strings.ru['hotbuild.tour.flow.buildHint'] = 'F переключает по кругу только те постройки, которые доступны инженеру.'
Strings.en['hotbuild.tour.flow.engineer'] = 'T3 engineer'
Strings.ru['hotbuild.tour.flow.engineer'] = 'Инженер T3'
Strings.en['hotbuild.tour.flow.cursor'] = 'At the cursor'
Strings.ru['hotbuild.tour.flow.cursor'] = 'Под курсором'
Strings.en['hotbuild.tour.flow.generator'] = '%s generator'
Strings.ru['hotbuild.tour.flow.generator'] = 'Генератор %s'
Strings.en['hotbuild.tour.flow.template'] = 'Template'
Strings.ru['hotbuild.tour.flow.template'] = 'Шаблон'
Strings.en['hotbuild.tour.flow.full'] = 'T3 generator + 16 energy stores'
Strings.ru['hotbuild.tour.flow.full'] = 'Генератор T3 + 16 накопителей'
Strings.en['hotbuild.tour.flow.tiers'] = 'A T2 engineer would skip both T3 options and return to T1.'
Strings.ru['hotbuild.tour.flow.tiers'] = 'Инженер T2 пропустил бы оба варианта T3 и вернулся к T1.'
Strings.en['hotbuild.tour.flow.cycle'] = 'Click the map to place the generator or press F again to switch.'
Strings.ru['hotbuild.tour.flow.cycle'] = 'Клик по карте ставит генератор. Ещё одно нажатие F меняет его тип.'
Strings.en['hotbuild.tour.flow.together'] = 'Click once to place the whole template, or press F to return to T1.'
Strings.ru['hotbuild.tour.flow.together'] = 'Один клик ставит весь шаблон. Следующее нажатие F вернёт T1.'
Strings.en['hotbuild.tour.flow.multi'] = 'Multifunction   /   One key, different orders'
Strings.ru['hotbuild.tour.flow.multi'] = 'Мультибинд   /   Одна клавиша, разные приказы'
Strings.en['hotbuild.tour.flow.multiHint'] = 'What C does depends on your selection. There is no time limit between presses.'
Strings.ru['hotbuild.tour.flow.multiHint'] = 'Действие C зависит от выделения. Пауза между нажатиями может быть любой.'
Strings.en['hotbuild.tour.flow.empty'] = 'No selection'
Strings.ru['hotbuild.tour.flow.empty'] = 'Нет выделения'
Strings.en['hotbuild.tour.flow.fighters'] = 'Fighters'
Strings.ru['hotbuild.tour.flow.fighters'] = 'Истребители'
Strings.en['hotbuild.tour.flow.patrol'] = 'Patrol'
Strings.ru['hotbuild.tour.flow.patrol'] = 'Патруль'
Strings.en['hotbuild.tour.flow.first'] = 'First press'
Strings.ru['hotbuild.tour.flow.first'] = '1-е нажатие'
Strings.en['hotbuild.tour.flow.second'] = 'Second press'
Strings.ru['hotbuild.tour.flow.second'] = '2-е нажатие'
Strings.en['hotbuild.tour.flow.once'] = 'One press'
Strings.ru['hotbuild.tour.flow.once'] = 'Одно нажатие'
Strings.en['hotbuild.tour.flow.already'] = 'ACU already selected'
Strings.ru['hotbuild.tour.flow.already'] = 'Командир уже выбран'
Strings.en['hotbuild.tour.flow.select'] = 'The first press of C selects your fighters on the map.'
Strings.ru['hotbuild.tour.flow.select'] = 'Первое нажатие C выделяет истребители на карте.'
Strings.en['hotbuild.tour.flow.route'] = 'Pressing C again activates Patrol. Click the map to set the route.'
Strings.ru['hotbuild.tour.flow.route'] = 'Второе нажатие C включает патруль. Остаётся указать маршрут на карте.'
Strings.en['hotbuild.tour.flow.fire'] = 'C activates Overcharge if the ACU can use it.'
Strings.ru['hotbuild.tour.flow.fire'] = 'C включает Overcharge, если он доступен командиру.'
Strings.en['hotbuild.tour.introhotbuild'] = 'Power on F'
Strings.ru['hotbuild.tour.introhotbuild'] = 'Генераторы на F'
Strings.en['hotbuild.tour.introcontexts'] = 'Multifunction on C'
Strings.ru['hotbuild.tour.introcontexts'] = 'Мультибинд на C'
Strings.en['hotbuild.tour.step.powerSave'] = 'Save Power. Its four rows set the cycle order, with the template last.'
Strings.ru['hotbuild.tour.step.powerSave'] = 'Сохраните Power. Порядок строк задаёт цикл, последним идёт шаблон.'
Strings.en['hotbuild.tour.step.powerKey'] = 'Choose F on the keyboard. It is free in this example.'
Strings.ru['hotbuild.tour.step.powerKey'] = 'Выберите F на клавиатуре. В примере она свободна.'
Strings.en['hotbuild.tour.step.powerAssign'] = 'Under Claret → Hotbuild presets, choose Power.'
Strings.ru['hotbuild.tour.step.powerAssign'] = 'В разделе Claret → «Пресеты Hotbuild» выберите Power.'
Strings.en['hotbuild.tour.step.airSave'] = 'Save Air. It has actions for No selection, Fighters and ACU.'
Strings.ru['hotbuild.tour.step.airSave'] = 'Сохраните Air. В нём заданы действия для пустого выделения, истребителей и ACU.'
Strings.en['hotbuild.tour.step.airKey'] = 'Choose C on the keyboard. It is free in this example.'
Strings.ru['hotbuild.tour.step.airKey'] = 'Выберите C на клавиатуре. В примере она свободна.'
Strings.en['hotbuild.tour.step.airAssign'] = 'Under Claret → Multifunction, choose Air.'
Strings.ru['hotbuild.tour.step.airAssign'] = 'В разделе Claret → «Мультибинды» выберите Air.'
