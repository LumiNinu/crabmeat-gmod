-- Local-only first-person body. Never manipulate the real player's bones.
local C = Crabmeat
local enabled = CreateClientConVar("crabmeat_body", "1", true, false, "Show first person body", 0, 1)
local body, sourceModel, headReady
local hidden = Vector(0.001, 0.001, 0.001)

local function removeBody()
    if IsValid(body) then body:Remove() end
    body, sourceModel, headReady = nil, nil, nil
end

local function ensureBody(ply)
    local model = ply:GetModel()
    if not model or model == "" then return end
    if IsValid(body) and sourceModel == model then return body end
    removeBody()
    sourceModel = model
    body = ClientsideModel(model, RENDERGROUP_OPAQUE)
    if not IsValid(body) then return end
    body:SetNoDraw(true)
    body:SetupBones()
    local head = body:LookupBone("ValveBiped.Bip01_Head1")
    if head == nil then
        -- Unknown skeletons are not rendered in first person to avoid face clipping.
        headReady = false
        return body
    end
    body:ManipulateBoneScale(head, hidden)
    local neck = body:LookupBone("ValveBiped.Bip01_Neck1")
    if neck then body:ManipulateBoneScale(neck, hidden) end
    headReady = true
    return body
end

hook.Add("PostDrawOpaqueRenderables", "Crabmeat.FirstPersonBody", function(depth, sky, sky3d)
    if depth or sky or sky3d or not enabled:GetBool() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() or ply:InVehicle() or GetViewEntity() ~= ply then return end
    if ply:GetObserverMode() ~= OBS_MODE_NONE or ply:ShouldDrawLocalPlayer() then return end
    local mdl = ensureBody(ply)
    if not IsValid(mdl) or not headReady then return end
    local yaw = Angle(0, C.GetFacingYaw() or ply:EyeAngles().y, 0)
    -- Offset the local visual copy slightly backwards to keep chest out of the near plane.
    local pos = ply:GetPos() - yaw:Forward() * 10
    mdl:SetPos(pos)
    mdl:SetAngles(yaw)
    mdl:SetSkin(ply:GetSkin())
    for i=0,ply:GetNumBodyGroups()-1 do
        mdl:SetBodygroup(i,ply:GetBodygroup(i))
    end
    local seq = ply:GetSequence()
    if seq >= 0 then
        if mdl:GetSequence() ~= seq then mdl:ResetSequence(seq) end
        mdl:SetCycle(ply:GetCycle())
        mdl:SetPlaybackRate(ply:GetPlaybackRate())
    end
    for i=0,mdl:GetNumPoseParameters()-1 do
        local name=mdl:GetPoseParameterName(i)
        local id=ply:LookupPoseParameter(name)
        if id and id >= 0 then
            local lo,hi=mdl:GetPoseParameterRange(i)
            if lo and hi then
                mdl:SetPoseParameter(name,Lerp(ply:GetPoseParameter(name),lo,hi))
            end
        end
    end
    mdl:InvalidateBoneCache()
    mdl:SetupBones()
    mdl:DrawModel()
end)

hook.Add("ShutDown", "Crabmeat.RemoveFirstPersonBody", removeBody)
hook.Add("OnReloaded", "Crabmeat.ReloadFirstPersonBody", removeBody)
