local C=Crabmeat
local function spawn(kind,value)
    net.Start("CrabmeatSpawn")
    net.WriteUInt(kind,2)
    net.WriteString(value)
    net.SendToServer()
end

local function open()
    if IsValid(C.SpawnPanel) then C.SpawnPanel:Close(); return end
    if IsValid(C.ModelPanel) then C.ModelPanel:Close() end
    if not IsValid(LocalPlayer()) or not LocalPlayer():Alive() then return end
    if not LocalPlayer():IsAdmin() then return end
    C.SetInventory(false)
    net.Start("CrabmeatStop"); net.SendToServer()
    local frame=vgui.Create("DFrame")
    C.SpawnPanel=frame
    frame:SetTitle("Crabmeat - Spawn menu (F1)")
    frame:SetSize(math.min(680,ScrW()-30),math.min(520,ScrH()-30))
    frame:Center()
    frame:MakePopup()
    local tabs=vgui.Create("DPropertySheet",frame)
    tabs:Dock(FILL)
    local function listTab(name,kind,values)
        local panel=vgui.Create("DPanel",tabs)
        local search=vgui.Create("DTextEntry",panel)
        search:Dock(TOP)
        search:SetPlaceholderText("Search")
        local list=vgui.Create("DListView",panel)
        list:Dock(FILL)
        list:AddColumn("Name")
        list:AddColumn("Class / model")
        local function fill(query)
            list:Clear()
            query=string.lower(query or "")
            for _,entry in ipairs(values) do
                if string.find(string.lower(entry.name.." "..entry.class),query,1,true) then
                    list:AddLine(entry.name,entry.class)
                end
            end
        end
        search.OnChange=function(self) fill(self:GetValue()) end
        list.DoDoubleClick=function(_,_,line) spawn(kind,line:GetColumnText(2)) end
        local button=vgui.Create("DButton",panel)
        button:Dock(BOTTOM)
        button:SetText("Spawn selected on ground")
        button.DoClick=function()
            local line=list:GetLine(list:GetSelectedLine() or 0)
            if IsValid(line) then spawn(kind,line:GetColumnText(2)) end
        end
        fill("")
        tabs:AddSheet(name,panel)
    end
    local guns,seen={},{}
    for class,name in pairs(C.WeaponClasses) do guns[#guns+1]={class=class,name=name};seen[class]=true end
    for _,w in ipairs(weapons.GetList()) do
        if w.Spawnable and w.ClassName and not seen[w.ClassName] then
            guns[#guns+1]={class=w.ClassName,name=w.PrintName or w.ClassName}
        end
    end
    table.sort(guns,function(a,b) return a.name<b.name end)
    listTab("Weapons",0,guns)
    local items={}
    for class,item in pairs(C.Items) do items[#items+1]={class=class,name=item.name} end
    listTab("Items",1,items)
    local ammo={}
    for class,name in pairs(C.AmmoBoxes) do ammo[#ammo+1]={class=class,name=name} end
    table.sort(ammo,function(a,b) return a.name<b.name end)
    listTab("Ammo",3,ammo)
    local props={}
    for _,path in ipairs({"models/props_c17/oildrum001.mdl","models/props_junk/wood_crate001a.mdl","models/props_c17/FurnitureChair001a.mdl","models/props_c17/FurnitureTable001a.mdl","models/props_junk/TrafficCone001a.mdl"}) do
        props[#props+1]={class=path,name=string.GetFileFromFilename(path)}
    end
    listTab("Props",2,props)
end

local last=false
hook.Add("Think","Crabmeat.F1Spawn",function()
    local down=input.IsKeyDown(KEY_F1)
    if down and not last and not gui.IsGameUIVisible() and not gui.IsConsoleVisible() then open() end
    last=down
end)
hook.Add("PlayerBindPress","Crabmeat.NoHelpMenu",function(_,bind)
    if string.lower(bind)=="gm_showhelp" then return true end
end)
