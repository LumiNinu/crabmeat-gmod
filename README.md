# Crabmeat - GMod v0.1.19

Самостоятельный экспериментальный режим Garry's Mod, вдохновлённый механикой Crabmeat. Не связан с HS2. Оригинальные модели, звуки, карты и код Crabmeat не включены.

## Установка
1. Скачайте репозиторий (Code → Download ZIP).
2. Скопируйте папку gamemodes/crabmeat в GarrysMod/garrysmod/gamemodes/.
3. Перезапустите GMod, выберите Crabmeat - GMod и запустите карту, например gm_construct.
4. Для проверки предметов наведите камеру на свободный участок и выполните в консоли crabmeat_test_items (админ/одиночная игра).

## Управление
- ЛКМ на полу: идти к точке; новый клик заменяет цель.
- ЛКМ на двери, кнопке или поддерживаемом предмете: подойти и взаимодействовать.
- ПКМ: открыть/закрыть инвентарь; открытие отменяет перемещение.
- ЛКМ по слоту: использовать предмет.
- ЛКМ на левой/правой стрелке или соответствующем краю экрана: плавный поворот на 90 градусов. Одно нажатие — один поворот; наведение без нажатия не вращает камеру непрерывно.
- Внутри экрана камера мягко следует за курсором; нижний край позволяет смотреть почти вертикально вниз (89°), верхний — вверх (65°). В инвентаре камера неподвижна.
- Q/C не открывают стандартные меню GMod. При выходе из паузы/консоли сохраняются направление камеры и положение курсора.
- crabmeat_body 1: видимое тело от первого лица (0 отключает). Используется модель игрока, без головы в локальной копии. HUD: ЭКГ, уголки экрана, тонкие рамки и ромбы инвентаря.
- WASD, прыжок и стандартная атака отключены.
- crabmeat_turn_speed 260: скорость поворота камеры в градусах/сек, от 30 до 360. Старые стандартные значения 100/180 обновляются один раз.
- crabmeat_turn_angle 90: угол одного поворота, от 30 до 180.
- crabmeat_mouse_follow 1: интенсивность следования взгляда за курсором, 0 отключает.

## Реализация
Сервер проверяет луч клика, дистанцию и доступность взаимодействия; движение выполняется через SetupMove с физикой игрока. Клиент отображает курсор, камеру, цель и инвентарь. Поддерживаются HL2 аптечки, пузырьки здоровья, батареи и перечисленные в shared.lua классы дверей/кнопок/зарядников. Предметы сохраняются до смерти; постоянного сохранения нет.

## Ограничения v0.1
Прямолинейное перемещение с остановкой при блокировке, без поиска пути вокруг препятствий, прыжков и лестниц-стремянок. Поведение сложных дверей, зарядников и сетевое предсказание необходимо проверить в игре. Интерфейс вдохновлён видеозаписью, выполнен средствами GMod; ЭКГ декоративная, здоровье отображается фактическое. Видимое тело копирует базовые анимации модели игрока; специальной анимации взаимодействия рук пока нет. Нет сюжетных предметов и оригинальных карт.

## Проверка
Запустить режим; проверить ЛКМ по полу и стене, смену цели, остановку у препятствия, одиночный поворот по клику на стрелке, отсутствие непрерывного вращения у края, плавное следование курсору, контраст кружков и следов, ПКМ в движении, подбор и расход предметов, открытие двери, возрождение, отсутствие Lua-ошибок. Повторить с двумя игроками на сервере. Реальный запуск GMod при создании этой версии не выполнялся.

## v0.1.3
- F1: отдельное админское меню спавна оружия, аптечек и тестовых пропов. Двойной клик или кнопка Spawn создаёт предмет в мире. Не полное Sandbox Q-меню.
- ЛКМ на лежащем оружии: подход и подбор в свободный слот. Подбор касанием отключён. ЛКМ на оружии в инвентаре экипирует, DROP над слотом или Shift+ЛКМ выбрасывает. Стрельба по-прежнему отключена, чтобы ЛКМ оставалась командой ходьбы.
- Камера поворачивается к новой цели ходьбы, тело следует направлению движения. Тело теперь рисуется штатным рендером игрока, локально скрывается голова.
- При взаимодействии с дверью/кнопкой сервер отправляет точку касания, рука тянется к ней по двухзвенной IK, затем сервер выполняет Use с повторной проверкой дистанции. Это не полноценный захват ручки и не перенос анимационных ресурсов.
- Изученные референсы: https://github.com/uzelezz123/Z-City/blob/80016e74af5d7863c432d53ed73be2be7d94523f/lua/homigrad/cl_camera.lua и https://github.com/uzelezz123/Z-City/blob/80016e74af5d7863c432d53ed73be2be7d94523f/lua/homigrad/cl_tpik.lua (AGPL-3.0). Использована самостоятельная реализация, без копирования исходного кода/ресурсов Z-City.
- Не проверено запуском GMod: видимость тела, положение кисти, работа Use у различных дверей и сетевое поведение SWEP.

## v0.1.4
- Камера следует позиции attachment eyes, имеет переднее смещение для обзора мимо туловища, ограниченное трассировкой. В режиме прицеливания сохраняется тот же ракурс; выстрелы используют штатную позицию движка, поэтому возможен небольшой параллакс вблизи. crabmeat_head_offset 12 (4–16).
- Для двери/кнопки требуется дистанция до точки контакта 33 юнита от уровня плеча вместо 85 от глаз. Персонаж подходит, тянется, затем Use через 0.32 сек с повторной проверкой. При невозможности подойти дверь не открывается.
- ЛКМ на уже экипированном слоте убирает оружие, сохраняет экземпляр и патроны; пустые руки — отдельный SWEP. Подбор не меняет выбранное оружие. DROP по-прежнему выбрасывает.
- Короткая ПКМ — инвентарь; удержание ПКМ 0.22 сек с экипированным оружием — прицеливание мышью с центральной меткой, ЛКМ — штатная атака, R — перезарядка. Отпускание после прицеливания не открывает инвентарь. Сервер пропускает атаку только с выбранным оружием и при удержании режима прицеливания. Вторичная атака SWEP не активируется.
- Проверить реальным запуском GMod: визуальное положение головы/тела, дверные дистанции, сетевое предсказание атаки и совместимость сторонних SWEP. Статическая сборка, не игровое тестирование.

## v0.1.5
- Удержание ПКМ и стрельба передаются отдельным сетевым состоянием; сервер восстанавливает IN_ATTACK/IN_RELOAD в StartCommand для реально экипированного оружия. Состояние истекает через 0.55 сек без обновлений. Короткая ПКМ открывает инвентарь; удержание с оружием (или ПКМ+ЛКМ) включает прицеливание и не открывает инвентарь при отпускании.
- Камера при взгляде вниз смещается дальше от воротника, высота глаз стабилизирована; голова и шея скрываются только при локальном рендере. Для нестандартных моделей результат зависит от скелета.
- F1: используется cleanup.Add при наличии, без обязательного Sandbox Player:AddCleanup; undo также проверяется.
- C: меню Playermodel с поиском, 3D-превью и подтверждением. Сервер принимает только зарегистрированные player_manager модели; выбранная модель сохраняется при возрождении в текущей сессии, не между переподключениями.
- Не проверено запуском GMod: предсказание стрельбы в одиночной игре и на сервере, клиппинг на разных моделях, VGUI меню.

## v0.1.6
- Убранное оружие принудительно переключается на пустые руки и скрывается; при DROP модель вновь видна. Сохраняется оригинальная сущность оружия и её патроны.
- ПКМ удерживает режим прицеливания с тем же свободным курсором и поворотом по боковым стрелкам. ЛКМ на стрелке только поворачивает, ЛКМ в игровой области стреляет в точку под курсором; углы команды направлены к выбранной точке, видимая камера остаётся независимой.
- Камера следует координатам attachment eyes без подъёма или дополнительного смещения при взгляде вниз. crabmeat_eye_clearance 2 (0–6) регулирует малый отступ вперёд. Центральная мёртвая зона по вертикали 42–58% экрана; горизонт при центре курсора, плавное отклонение к краям.
- F1 → Ammo: стандартные коробки боеприпасов HL2. ЛКМ по коробке подбирает патроны в резерв без занятия слота. Перезарядка R при удержании ПКМ.
- Изменения не проверены запуском GMod: визуальное скрытие оружия и работа некоторых SWEP/нестандартных моделей требуют проверки.

## v0.1.7
- Высота глаз калибруется на сервере по eyes attachment, голове или габаритам модели при смене Playermodel и после перестройки скелета. Размер коллизионного hull не меняется. Клиент считывает глаза независимо от видимости тела, сбрасывает кэш при смене модели; скрываются также дочерние кости головы и дополнительные кости ушей/волос/рогов.
- При сильном взгляде вверх с экипированным оружием (ниже -23° pitch) переключается на штатный viewmodel; возврат к телу при -15° pitch. Для моделей без ValveBiped Head1 используется штатное первое лицо. Оружие в кобуре не отображается. При обычном взгляде вниз сохраняется видимое тело на поддерживаемом скелете.
- Это совместимый fallback, не полноценная TPIK оружия для всех скелетов. Некоторые нестандартные модели с геометрией, привязанной к туловищу, могут требовать индивидуального профиля. Проверить реальные маленькие модели, длинные уши, взгляд вверх, смену оружия и смену модели; запуск GMod не выполнялся.

## v0.1.8
- Экипированное оружие использует штатный ViewModel вместо WorldModel от первого лица (включая прицеливание); тело при этом не рисуется. Пустые руки и перенос предметов сохраняют тело/IK. Не универсальный TPIK для сторонних оружейных баз.
- Playermodel сохраняется через серверный PData между перезаходами и проверяется по списку зарегистрированных моделей.
- Двойной ЛКМ в пределах 0.32 сек — бег, Ctrl удерживать — присесть, Space — прыжок; Space + ЛКМ на верх препятствия — попытка прыжка при приближении. Навигация использует sweep hull, увеличенный step size и учитывает наклон, но без полноценного обхода препятствий.
- Пустые руки: ЛКМ на подвижном физическом пропе — подойти и поднять. Мелкий предмет — правая рука, большой — две руки; G положить. Ограничения 40 кг и 100 юнитов, без замороженных/закреплённых предметов. Оригинальная сущность остаётся на карте; специальные скриптовые ключи без физики требуют отдельной интеграции.
- Отдельный слот LIGHT в инвентаре переключает фонарь. Better Flashlight из предоставленного архива устанавливается отдельно в addons/better_flashlight; его autorun flashlight_anim.lua обрабатывает PlayerSwitchFlashlight. Для его экспериментальной руки от первого лица включите cl_flanim_fp_enable 1. Без аддона работает стандартный фонарик. Исходник стороннего аддона не копируется в репозиторий.
- Не проверено запуском GMod: подъём по конкретным лестницам/склонам, прыжки, скриптовые ключи, сторонние SWEP и совместимость анимации фонаря с IK.

## v0.1.9
- ViewModel оружия только при удержании ПКМ в режиме прицеливания. В остальное время — тело и руки игрока, оружие на обычной мировой модели, без дублирующего ViewModel. При прицеливании используются штатные руки оружейной базы; тело временно не рисуется, чтобы избежать дублирования. Это не полноценный TPIK.
- Встроен адаптированный Better Flashlight из предоставленного архива: оригинальная модель фонарика, углы левой руки, хват пальцев, плавное поднятие 0.3 сек и задержка включения 0.35 сек, мерцание при уроне и опциональная батарея. В обычном режиме фонарь рисуется в левой руке тела, при прицеливании — на кости левой руки ViewModel/c_hands, если база её предоставляет. Для двухручного переносимого предмета фонарь блокируется.
- Слот LIGHT в ПКМ-инвентаре включает встроенную систему; отдельная установка Better Flashlight больше не нужна. Удалите ранее установленную отдельную копию, чтобы два набора хуков не конфликтовали. Команды сервера: crabmeat_flashlight_battery 1, crabmeat_flashlight_battery_time 90, crabmeat_flashlight_recharge_time 45, crabmeat_flashlight_flicker 1. Не перенесено старое Sandbox-меню настроек, отдельные экспериментальные руки и настройка цвета.
- Проверить в GMod переходы между видом тела и прицеливанием, расположение фонаря на c_hands разных оружейных баз и совместимость сторонних моделей. Запуск GMod не выполнялся.

## v0.1.10
- F/impulse 100 blocked both in command handling and the server flashlight hook. LIGHT inventory slot is the only toggle. The engine flashlight stays off; the new replicated CrabmeatLightBeam state drives a projected texture with position and direction derived from the same model transform as the flashlight. The old battery/flicker behavior remains. If the stock model has no light attachment, the lens is estimated from model bounds and a configurable local axis.
- First-person left arm now uses the existing two-link IK with wrist rotation toward the flashlight direction. Grip offsets and angles are adjustable using crabmeat_flashlight_grip_x/y/z, crabmeat_flashlight_grip_pitch/yaw/roll; fallback lens axis crabmeat_flashlight_beam_yaw/pitch; brightness crabmeat_flashlight_brightness. Visual defaults require in-game calibration on the specific model.
- Physical carry keeps VPHYSICS with motion disabled, updates both entity and PhysObj transforms and explicitly restores the last held position and orientation before enabling physics on drop. Multi-body props excluded. The original entity and its map logic are retained.
- GMod runtime not available for verification; check hand alignment, beam orientation, F, flicker, dropping a moved prop, and model changes.

## v0.1.11
- Двойной ЛКМ: окно 0.48 сек, без сравнения экранных координат (камера может повернуться после первого клика). Второй клик ускоряет уже проверенный сервером маршрут, не пересоздавая его по новому лучу. IN_SPEED восстанавливается после фильтрации команд и в SetupMove; скорость 220 вместо 115, HUD RUN. Приседание и перенос предмета ограничивают бег.
- Первый независимый адаптер TPIK: скрытая копия активного ViewModel служит источником анимированных костей, перенос положения и поворота кистей/пальцев на тело с двухзвенным IK, поддерживающая рука следует за хватом. Штатная мировая модель оружия (только геометрия оружия) остаётся привязанной к игроку движком; сам ViewModel и его руки не рисуются при работающем TPIK. Фонарь имеет приоритет левой руки. TPIK локальный, не сетевой.
- Стандартное HL2-оружие включено в адаптер, если у моделей есть нужные кости; сторонние SWEP должны явно объявить CrabmeatTPIKCompatible=true после проверки. При отсутствии костей/поддержки — старый ViewModel при удержании ПКМ. Команды crabmeat_tpik 0/1 и crabmeat_tpik_debug. Визуальный хват, позицию оружейного меша и синхронизацию анимаций нужно проверить в GMod; не универсальная интеграция Z-City/ARC9/TFA.
- Изучены Z-City lua/homigrad/cl_tpik.lua (MainTPIKFunction, DoTPIK, итерационный IK) и lua/weapons/weapon_tpik_base.lua (SetHandPos). Код написан самостоятельно, исходники Z-City не копировались. https://github.com/uzelezz123/Z-City (AGPL-3.0).


## v0.1.13
- Исправлена ошибка TPIK: больше не вызывается несуществующий у Player метод. Локально скрывается активная SWEP через SetNoDraw(true), исходное состояние NoDraw сохраняется и восстанавливается при смене оружия, отключении TPIK, смерти или очистке клиента.
- Удалены все обращения к Player:DrawWorldModel. Проверить в GMod экипировку, смену оружия, смерть/возрождение и отключение crabmeat_tpik.


## v0.1.14
- TPIK больше не переносит weapon_bone из ViewModel на WorldModel: это разные системы координат. Модель оружия теперь привязана к anim_attachment_RH самого игрока; если attachment отсутствует, используется матрица правой кисти.
- В источнике ViewModel кисть ищется по Wrist прежде Hand, как в типичных ValveBiped-ригах, чтобы IK не цеплялся за родительскую кость вместо запястья.
- Отрисовка WorldModel переведена на состояние для каждого игрока: скрывается только соответствующий клиентский SWEP и восстанавливается его исходный NoDraw при смене оружия/смерти/очистке. Для удалённых игроков модель также привязана к правой кисти.
- Команда crabmeat_tpik_debug теперь показывает выбранный attachment, модель WorldModel и кость запястья. Нужна проверка в GMod, особенно двухручного shotgun и нестандартных playermodel.


## v0.1.15
- TPIK weapon model state is cached per player and the native SWEP model is hidden before the render pass for remote players as well, preventing duplicate meshes. Original NoDraw is retained even if the WorldModel path changes while equipped.


## v0.1.16
- TPIK now reads animated wrist and finger poses from Player:GetHands(), not from the weapon ViewModel model. If the hands entity has no compatible rig, the adapter falls back only to a c_model that actually contains hand bones.
- The IK target prioritizes ValveBiped.Bip01_*_Hand because the two-link solver moves that exact bone; Wrist is only a fallback.
- The local WorldModel is re-anchored by preserving the native SWEP entity transform relative to anim_attachment_RH, then moving that pivot onto the animated c_hands right hand. This keeps weapon-specific pivots distinct for pistol and shotgun.
- Remote players now keep the engine's native SWEP world model and hold animation; the custom clientside replacement is local-player-only. Explicit HL2 weapon hold types are assigned on equip.
- crabmeat_tpik_debug reports the GetHands model and local weapon pivot. Verify pistol, shotgun, SMG, fire/reload, weapon switching, and remote player weapon rendering in GMod. No GMod runtime test was performed.


## v0.1.17
- TPIK left-arm solve is limited to two-handed weapons (shotgun, SMG, AR2, crossbow). One-handed weapons no longer pull the left hand toward an idle c_hands target. The flashlight can still take priority over the support hand.
- HoldType is only reapplied when it differs from the intended class profile, avoiding unnecessary per-frame activity-translation resets.


## v0.1.18
- Reverted the experimental GetHands-based TPIK target source. Animated wrist/finger targets again come from the hidden copy of the active ViewModel, whose sequence, cycle and pose parameters are copied directly from the engine ViewModel.
- Restored Wrist-first target selection and the two-hand relative-grip solve: the support hand keeps its authored offset relative to the solved right wrist instead of being projected independently into world space.
- Restored the weapon's position/orientation from the player's actual anim_attachment_RH after the arm solve. Removed the invalid assumption that SWEP:GetPos()/GetAngles() describe the rendered grip pivot.
- Kept local-player-only clientside WorldModel drawing; remote players use native engine SWEP rendering. Preserved original NoDraw when the WorldModel path changes. Added target/pivot details to crabmeat_tpik_debug.
- This is a corrective code rollback of the v0.1.16/0.1.17 grip experiment. Needs in-game validation for pistol, shotgun and remote players; no GMod runtime test was performed.


## v0.1.19
- One-handed weapons no longer solve the support arm toward the ViewModel's idle left-hand pose. The left arm is solved only for two-handed weapons; the flashlight's own left-hand IK remains a separate later pass.
- Removed the unnecessary SWEP UseHands override from the TPIK adapter; hand targets come from the copied ViewModel animation source.
