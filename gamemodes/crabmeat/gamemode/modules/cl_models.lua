local C=Crabmeat
local function open()
    if IsValid(C.ModelPanel) then C.ModelPanel:Close(); return end
    if not IsValid(LocalPlayer()) or not LocalPlayer():Alive() then return end
    if IsValid(C.SpawnPanel) then C.SpawnPanel:Close() end
    C.SetInventory(false)
    net.Start("CrabmeatStop"); net.SendToServer()
    local frame=vgui.Create("DFrame")
    C.ModelPanel=frame
    frame:SetTitle("Crabmeat - Playermodel (C)")
    frame:SetSize(math.min(750,ScrW()-30),math.min(560,ScrH()-30))
    frame:Center()
    frame:MakePopup()
    local left=vgui.Create("DPanel",frame)
    left:Dock(LEFT)
    left:SetWide(math.floor(frame:GetWide()*0.45))
    local search=vgui.Create("DTextEntry",left)
    search:Dock(TOP)
    search:SetPlaceholderText("Search playermodels")
    frame.CrabmeatSearch=search
    local list=vgui.Create("DListView",left)
    list:Dock(FILL)
    list:AddColumn("Playermodel")
    local preview=vgui.Create("DModelPanel",frame)
    preview:Dock(FILL)
    preview:SetModel(LocalPlayer():GetModel())
    local chosen
    local function fit()
        local ent=preview:GetEntity()
        if not IsValid(ent) then return end
        local mins,maxs=ent:GetRenderBounds()
        local center=(mins+maxs)*0.5
        local radius=math.max((maxs-mins):Length(),32)
        preview:SetLookAt(center)
        preview:SetCamPos(center+Vector(radius*0.9,radius*0.5,radius*0.1))
        preview:SetFOV(35)
    end
    fit()
    local apply=vgui.Create("DButton",frame)
    apply:Dock(BOTTOM)
    apply:SetText("Apply model")
    apply:SetEnabled(false)
    apply.DoClick=function()
        if not chosen then return end
        net.Start("CrabmeatModel")
        net.WriteString(chosen)
        net.SendToServer()
        frame:Close()
    end
    local models=player_manager.AllValidModels()
    local names={}
    for name in pairs(models) do names[#names+1]=name end
    table.sort(names)
    local function fill(query)
        list:Clear()
        query=string.lower(query or "")
        for _,name in ipairs(names) do
            if string.find(string.lower(name),query,1,true) then list:AddLine(name) end
        end
    end
    list.OnRowSelected=function(_,_,line)
        chosen=line:GetColumnText(1)
        preview:SetModel(models[chosen])
        fit()
        apply:SetEnabled(true)
    end
    list.DoDoubleClick=function() apply:DoClick() end
    search.OnChange=function(self) fill(self:GetValue()) end
    fill("")
end
local last=false
hook.Add("Think","Crabmeat.CPlayerModels",function()
    local down=input.IsKeyDown(KEY_C)
    if down and not last and not gui.IsGameUIVisible() and not gui.IsConsoleVisible() then
        if not IsValid(C.ModelPanel) or vgui.GetKeyboardFocus()~=C.ModelPanel.CrabmeatSearch then
            open()
        end
    end
    last=down
end)
