local opened,opening=false,false
local token
local function close()
    if token then TriggerServerEvent('life-marketplace:close',token) end
    token=nil; opened=false; opening=false
    SetNuiFocus(false,false); SetNuiFocusKeepInput(false)
    SendNUIMessage({type='close'})
end
local function open()
    if opened or opening then return end
    opening=true
    local success,response=pcall(lib.callback.await,'life-marketplace:open',false)
    if not opening then
        if success and response and response.ok then TriggerServerEvent('life-marketplace:close',response.data.session) end
        return
    end
    opening=false
    if not success or not response or not response.ok then lib.notify({type='error',description='Пазарът не е достъпен.'}); return end
    token=response.data.session; opened=true
    SetNuiFocus(true,true); SetNuiFocusKeepInput(false)
    SendNUIMessage({type='open',data=response.data})
end
if Config.AllowCommand then RegisterCommand(Config.Command,open,false) end
local points={}
for _,p in ipairs(Config.Points) do
    local point=lib.points.new({coords=p.coords,distance=p.radius})
    function point:onEnter() if not opened then lib.showTextUI('[E] Пазар') end end
    function point:onExit() lib.hideTextUI(); if not Config.AllowCommand and opened then close() end end
    function point:nearby() if not opened and IsControlJustReleased(0,38) then lib.hideTextUI(); open() end end
    points[#points+1]=point
end
RegisterNUICallback('close',function(_,cb) close(); cb({ok=true}) end)
local function forward(kind,data,cb)
    if not opened or type(data)~='table' then cb({ok=false,error='session'}); return end
    local old=token; data.session=old
    local success,response=pcall(lib.callback.await,'life-marketplace:'..kind,false,data)
    if not opened or token~=old then cb({ok=false,error='session'}); return end
    cb(success and response or {ok=false,error='unknown'})
end
RegisterNUICallback('read',function(data,cb) forward('read',data,cb) end)
RegisterNUICallback('write',function(data,cb) forward('write',data,cb) end)
RegisterNetEvent('life-marketplace:changed',function(session,lot) if opened and token==session then SendNUIMessage({type='changed',lot=lot}) end end)
local notices={outbid='Офертата ви е надмината. Депозитът е в Получаване.',won='Спечелихте търг! Предметът е в Получаване.',sold='Вашата обява е продадена.',expired='Вашата обява изтече.',cancelled='Обявата е отменена.',admin_cancelled='Обявата е прекратена от администратор.'}
RegisterNetEvent('life-marketplace:notice',function(_,code) if notices[code] then lib.notify({type='inform',description=notices[code]}) end end)
AddEventHandler('QBCore:Client:OnPlayerUnload',close)
AddEventHandler('onResourceStop',function(resource) if resource~=GetCurrentResourceName() then return end; close(); for _,p in ipairs(points) do p:remove() end; if #points>0 then lib.hideTextUI() end end)
