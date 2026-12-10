local R,Q=MarketRules,DB.q
local sessions,rates={},{}
local ready,busy=false,false
local boot
local function ok(data) return {ok=true,data=data or {}} end
local function no(code) return {ok=false,error=code} end
local function player(src)
    local p=exports.qbx_core:GetPlayer(src)
    if not p or not p.PlayerData or not p.PlayerData.citizenid then return end
    local d=p.PlayerData; local c=d.charinfo or {}
    return d.citizenid, ((c.firstname or '')..' '..(c.lastname or '')):sub(1,128),p
end
local function same(src,cid,session)
    return player(src)==cid and sessions[src]==session and session.expires>=os.time()
end
local function rate(src,kind)
    local t=os.time(); local k=tostring(src)..':'..kind; local b=rates[k]
    if not b or t-b.t>=Config.Rate.window then b={t=t,n=0}; rates[k]=b end
    b.n=b.n+1; return b.n<=Config.Rate[kind]
end
local function serial(fn)
    if not ready then return no('unavailable') end
    if busy then return no('busy') end
    busy=true
    local success,result=xpcall(fn,debug.traceback)
    busy=false
    if not success then print('[life-marketplace] '..tostring(result)); return no('unknown') end
    return result
end
local function authorized(src)
    if Config.AllowCommand then return true end
    local ped=GetPlayerPed(src); if ped==0 then return false end
    local pos=GetEntityCoords(ped)
    for _,p in ipairs(Config.Points) do if #(pos-p.coords)<=p.radius+1.0 then return true end end
    return false
end
local function sessionFor(src,body)
    local s=sessions[src]
    if not s or type(body)~='table' or body.session~=s.token or not same(src,s.cid,s) or not authorized(src) then return end
    s.expires=os.time()+Config.SessionTTL; return s
end
local function uuid(s) return type(s)=='string' and #s==36 and s:match('^[%x%-]+$')~=nil end
local function reqId(s) return type(s)=='string' and #s>=8 and #s<=80 and s:match('^[%w_%-]+$')~=nil end
local function notice(cid,code,lot)
    if not cid then return end
    local p=exports.qbx_core:GetPlayerByCitizenId(cid)
    if p and p.PlayerData and player(p.PlayerData.source)==cid then
        TriggerClientEvent('life-marketplace:notice',p.PlayerData.source,cid,code,lot)
    end
end
local function changed(lot)
    for src,s in pairs(sessions) do
        if same(src,s.cid,s) then TriggerClientEvent('life-marketplace:changed',src,s.token,lot) else sessions[src]=nil end
    end
end
local function push(lot,cid,code) changed(lot); if code then notice(cid,code,lot) end end
local function opResult(op) if op.state=='done' then return ok({lot=op.lot_id,operation=op.id,replayed=true}) elseif op.state=='failed' then return no(op.result or 'failed') else return no('review') end end
local function prior(cid,req,action)
    local op=DB.one('SELECT * FROM lm_ops WHERE actor=? AND request_id=?',{cid,req})
    if op then if op.action~=action then return no('invalid') end return opResult(op) end
end
local function closeRows(rows,lot,status,buyer,amount,op,reason)
    local t=os.time()
    rows[#rows+1]=Q('UPDATE lm_lots SET status=?,buyer=NULLIF(?,\'\'),closed_at=?,reason=?,version=version+1 WHERE id=?',{status,buyer or '',t,reason or '',lot.id})
    if status=='sold' then
        local fee=R.fee(amount,lot.fee_bps)
        rows[#rows+1]=DB.claim(lot.id..':item',lot.id,buyer,'item','purchase',lot.quantity)
        if amount-fee>0 then rows[#rows+1]=DB.claim(lot.id..':proceeds',lot.id,lot.seller,'money','proceeds',amount-fee) end
        rows[#rows+1]=DB.journal(op,lot.id,lot.seller,'commission',fee,'burned fee')
        rows[#rows+1]=DB.journal(op,lot.id,lot.seller,'proceeds_claim',amount-fee,'seller entitlement')
    else
        rows[#rows+1]=DB.claim(lot.id..':item',lot.id,lot.seller,'item','return',lot.quantity)
        if lot.leader then
            rows[#rows+1]=DB.claim(lot.id..':terminal_refund',lot.id,lot.leader,'money','refund',lot.bid_amount)
            rows[#rows+1]=DB.journal(op,lot.id,lot.leader,'refund_claim',lot.bid_amount,'terminal refund')
        end
    end
    rows[#rows+1]=DB.journal(op,lot.id,buyer or lot.seller,'item_claim',lot.quantity,status)
end
local function finish(op)
    if op.state~='applied' then error('Not applied') end
    local p=json.decode(op.payload); local lot=DB.lot(op.lot_id)
    local scope=op.claim_id and ('claim:'..op.claim_id) or ('lot:'..op.lot_id)
    if DB.locked(scope)~=op.id then error('Missing persistent lock') end
    local rows={}
    if op.action=='publish' then
        rows[#rows+1]=Q("UPDATE lm_lots SET status='active',version=version+1 WHERE id=?",{lot.id})
    elseif op.action=='buy' then
        closeRows(rows,lot,'sold',op.actor,lot.price,op.id,'purchase')
    elseif op.action=='bid' then
        if lot.leader and lot.leader~=op.actor then
            rows[#rows+1]=DB.claim(op.id..':refund',lot.id,lot.leader,'money','refund',lot.bid_amount)
            rows[#rows+1]=DB.journal(op.id,lot.id,lot.leader,'refund_claim',lot.bid_amount,'outbid')
        end
        rows[#rows+1]=Q('INSERT INTO lm_bids(id,lot_id,bidder,bidder_name,amount,created_at) VALUES (?,?,?,?,?,?)',{op.id,lot.id,op.actor,p.name,p.amount,p.accepted_at})
        rows[#rows+1]=Q('UPDATE lm_lots SET leader=?,leader_name=?,bid_amount=?,ends_at=?,version=version+1 WHERE id=?',{op.actor,p.name,p.amount,p.ending,lot.id})
    elseif op.action=='claim' then
        rows[#rows+1]=Q("UPDATE lm_claims SET status='claimed',claimed_at=? WHERE id=?",{os.time(),op.claim_id})
    else error('Unknown operation') end
    rows[#rows+1]=Q("UPDATE lm_ops SET state='done',result='ok',updated_at=? WHERE id=?",{os.time(),op.id})
    rows[#rows+1]=DB.journal(op.id,lot.id,op.actor,op.action..'_done',op.amount,'SQL finalised')
    rows[#rows+1]=Q('DELETE FROM lm_locks WHERE scope=? AND op_id=?',{scope,op.id})
    DB.tx(rows)
    changed(lot.id)
    if op.action=='buy' then notice(lot.seller,'sold',lot.id) end
    if op.action=='bid' and lot.leader~=op.actor then notice(lot.leader,'outbid',lot.id) end
    return ok({lot=lot.id,operation=op.id})
end
local function failure(op,code)
    local rows={Q("UPDATE lm_ops SET state='failed',result=?,updated_at=? WHERE id=?",{code,os.time(),op.id}),
        DB.journal(op.id,op.lot_id,op.actor,op.action..'_failed',op.amount,code),Q('DELETE FROM lm_locks WHERE op_id=?',{op.id})}
    if op.action=='publish' then rows[#rows+1]=Q("UPDATE lm_lots SET status='failed' WHERE id=?",{op.lot_id}) end
    DB.tx(rows); changed(op.lot_id); return no(code)
end
local function review(op,why)
    DB.tx({Q("UPDATE lm_ops SET state='review',result=?,updated_at=? WHERE id=?",{why,os.time(),op.id}),DB.journal(op.id,op.lot_id,op.actor,'review',op.amount,why)})
    changed(op.lot_id); return no('review')
end
local function external(op,fn)
    -- fn must return true only for known success, false for documented no-effect refusal.
    local called,result,code=pcall(fn)
    if not called or (result~=true and result~=false) then return review(op,'export outcome unknown') end
    if result==false then return failure(op,code or 'failed') end
    DB.tx({Q("UPDATE lm_ops SET state='applied',result='export returned true',updated_at=? WHERE id=?",{os.time(),op.id}),DB.journal(op.id,op.lot_id,op.actor,'export_applied',op.amount,op.action)})
    op.state='applied'; return finish(op)
end
local function inventory(src,s)
    local out={}; s.snapshots={}
    local items=exports.ox_inventory:GetInventoryItems(src) or {}
    for _,i in pairs(items) do
        if i and Config.Items[i.name] and R.integer(i.slot,1,10000) and #out<200 then
            local m=json.encode(i.metadata or {})
            if #m<=16000 then
                local token=tostring(i.slot)..':'..s.token..':'..tostring(s.sequence or 0)
                local entry={token=token,slot=i.slot,item=i.name,label=i.label or i.name,count=i.count,metadata=json.decode(m),category=Config.Items[i.name]}
                s.snapshots[token]=entry; out[#out+1]=entry
            end
        end
    end
    s.snapshotExpiry=os.time()+Config.SnapshotTTL; s.sequence=(s.sequence or 0)+1
    table.sort(out,function(a,b) return a.slot<b.slot end)
    return out
end
local function slotMatches(src,snap,quantity)
    local i=exports.ox_inventory:GetSlot(src,snap.slot)
    return i and i.name==snap.item and i.count==snap.count and i.count>=quantity and R.equal(i.metadata or {},snap.metadata)
end
local function publish(src,s,b)
    local snap=type(b.token)=='string' and s.snapshots and s.snapshots[b.token]
    if not snap or s.snapshotExpiry<os.time() or not Config.Items[snap.item] then return no('stale_slot') end
    local qty,price=b.quantity,b.price
    if not R.integer(qty,1,math.min(snap.count,Config.MaxQuantity)) or not R.integer(price,Config.MinPrice,Config.MaxPrice) then return no('invalid') end
    if b.kind~='fixed' and b.kind~='auction' then return no('invalid') end
    if not R.contains(b.kind=='fixed' and Config.FixedDurations or Config.AuctionDurations,b.duration) then return no('invalid') end
    if DB.scalar("SELECT COUNT(*) FROM lm_lots WHERE seller=? AND status IN ('publishing','active')",{s.cid})>=Config.MaxActive then return no('limit') end
    -- snapshot exact terms shown when inventory form was opened; config change makes old confirmation invalid.
    if s.terms~=json.encode({Config.CommissionBps,Config.MinStep,Config.ExtendWindow,Config.MaxExtension,Config.MaxPrice,Config.MinPrice,Config.MaxQuantity,Config.FixedDurations,Config.AuctionDurations}) then return no('terms_changed') end
    if not same(src,s.cid,s) or not slotMatches(src,snap,qty) then return no('stale_slot') end
    local id,opid=DB.uuid(),DB.uuid(); local now=os.time(); local ending=now+b.duration
    local payload={boot=boot,slot=snap.slot,metadata=snap.metadata,item=snap.item,quantity=qty,original_count=snap.count}
    DB.tx({Q([[INSERT INTO lm_lots(id,seller,seller_name,item,label,category,quantity,metadata,kind,price,fee_bps,min_step,extend_window,max_extension,max_bid,created_at,original_end,ends_at,status) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,'publishing')]],
        {id,s.cid,s.name,snap.item,snap.label,snap.category,qty,json.encode(snap.metadata),b.kind,price,Config.CommissionBps,Config.MinStep,Config.ExtendWindow,Config.MaxExtension,Config.MaxPrice,now,ending,ending}),
        DB.operation(opid,s.cid,b.request,id,nil,'publish',qty,payload),DB.guard('lot:'..id,opid,'lm_lots',id,'publishing',0),DB.journal(opid,id,s.cid,'publish_intent',qty,snap.item)})
    local op={id=opid,lot_id=id,actor=s.cid,action='publish',amount=qty,payload=json.encode(payload)}
    return external(op,function()
        if not same(src,s.cid,s) or not authorized(src) or not slotMatches(src,snap,qty) then return false,'stale_slot' end
        -- No async DB or network call between last GetSlot validation and RemoveItem.
        local success=exports.ox_inventory:RemoveItem(src,snap.item,qty,snap.metadata,snap.slot,false,true)
        return success,'inventory_failed'
    end)
end
local function trade(src,s,b,action)
    if not uuid(b.id) then return no('invalid') end
    local lot=DB.lot(b.id)
    if not lot or lot.status~='active' or lot.ends_at<=os.time() then return no('expired') end
    if DB.locked('lot:'..lot.id) then return no('review') end
    if lot.seller==s.cid then return no('self_trade') end
    local debit,payload,now=lot.price,{boot=boot},os.time()
    if action=='buy' then
        if lot.kind~='fixed' or b.amount~=lot.price then return no('terms_changed') end
    else
        local plan,err=R.bid(lot,s.cid,b.amount,now,lot.max_bid)
        if not plan then return no(err) end
        debit=plan.debit; payload.amount=b.amount; payload.ending=plan.ending; payload.accepted_at=now; payload.name=s.name
    end
    if not same(src,s.cid,s) then return no('session') end
    local opid=DB.uuid()
    DB.tx({DB.operation(opid,s.cid,b.request,lot.id,nil,action,debit,payload),DB.guard('lot:'..lot.id,opid,'lm_lots',lot.id,'active',lot.version),DB.journal(opid,lot.id,s.cid,action..'_intent',debit,'bank debit')})
    local op={id=opid,lot_id=lot.id,actor=s.cid,action=action,amount=debit,payload=json.encode(payload)}
    return external(op,function()
        if not same(src,s.cid,s) or not authorized(src) then return false,'session' end
        if os.time()>=lot.ends_at then return false,'expired' end
        if action=='bid' then
            -- Recompute extension at the acceptance check; stored plan was calculated at reservation.
            -- If the second boundary moved, fail safely and ask client to retry, without charging.
            if os.time()~=payload.accepted_at then return false,'retry' end
        end
        local balance=exports.qbx_core:GetMoney(src,'bank')
        if type(balance)~='number' or balance<debit then return false,'funds' end
        local success=exports.qbx_core:RemoveMoney(src,'bank',debit,'marketplace:'..opid)
        return success,'funds'
    end)
end
local function claim(src,s,b)
    if not uuid(b.id) then return no('invalid') end
    local c=DB.one('SELECT * FROM lm_claims WHERE id=? AND owner=?',{b.id,s.cid})
    if not c or c.status~='available' then return no('not_available') end
    if DB.locked('claim:'..c.id) then return no('review') end
    local lot=DB.lot(c.lot_id); local meta=json.decode(lot.metadata); local opid=DB.uuid(); local payload={boot=boot,kind=c.kind,item=lot.item,metadata=meta}
    DB.tx({DB.operation(opid,s.cid,b.request,lot.id,c.id,'claim',c.amount,payload),DB.guard('claim:'..c.id,opid,'lm_claims',c.id,'available'),DB.journal(opid,lot.id,s.cid,'claim_intent',c.amount,c.kind)})
    local op={id=opid,lot_id=lot.id,claim_id=c.id,actor=s.cid,action='claim',amount=c.amount,payload=json.encode(payload)}
    return external(op,function()
        if not same(src,s.cid,s) or not authorized(src) then return false,'session' end
        if c.kind=='money' then return exports.qbx_core:AddMoney(src,'bank',c.amount,'marketplace:'..opid),'payment_failed' end
        if not exports.ox_inventory:CanCarryItem(src,lot.item,c.amount,meta) then return false,'inventory_full' end
        if not same(src,s.cid,s) then return false,'session' end
        local success=exports.ox_inventory:AddItem(src,lot.item,c.amount,meta)
        return success,'inventory_failed'
    end)
end
local function terminate(lot,actor,status,reason,request)
    if not lot or lot.status~='active' then return no('not_available') end
    if DB.locked('lot:'..lot.id) then return no('review') end
    local op=DB.uuid(); local rows={DB.operation(op,actor,request or op,lot.id,nil,'close',lot.quantity,{status=status,reason=reason}),DB.guard('lot:'..lot.id,op,'lm_lots',lot.id,'active',lot.version)}
    closeRows(rows,lot,status,status=='sold' and lot.leader or nil,lot.bid_amount,op,reason)
    rows[#rows+1]=Q("UPDATE lm_ops SET state='done',result='ok',updated_at=? WHERE id=?",{os.time(),op})
    rows[#rows+1]=Q('DELETE FROM lm_locks WHERE op_id=?',{op})
    rows[#rows+1]=DB.journal(op,lot.id,actor,'close_done',lot.quantity,reason)
    DB.tx(rows); changed(lot.id); notice(lot.seller,status,lot.id); if lot.leader then notice(lot.leader,status=='sold' and 'won' or status,lot.id) end
    return ok({lot=lot.id})
end
local function cancel(src,s,b)
    if not uuid(b.id) then return no('invalid') end
    local lot=DB.lot(b.id)
    if not lot or lot.seller~=s.cid or lot.status~='active' or lot.ends_at<=os.time() or lot.leader then return no('not_available') end
    if not same(src,s.cid,s) then return no('session') end
    return terminate(lot,s.cid,'cancelled','seller cancellation',b.request)
end
local function terms()
    local t={Config.CommissionBps,Config.MinStep,Config.ExtendWindow,Config.MaxExtension,Config.MaxPrice,Config.MinPrice,Config.MaxQuantity,Config.FixedDurations,Config.AuctionDurations}
    return {fee=t[1],step=t[2],window=t[3],extension=t[4],max=t[5],min=t[6],quantity=t[7],fixed=t[8],auction=t[9]},json.encode(t)
end
local function publicLot(l,cid)
    local mine=l.seller==cid; local leading=l.leader==cid
    l.mine=mine; l.leading=leading; l.seller=nil; l.leader=nil; l.buyer=nil
    l.metadata=json.decode(l.metadata or '{}'); return l
end
local function list(s,b)
    local view=b.view or 'market'; local page=R.integer(b.page,1,Config.MaxPage) and b.page or 1
    local size=Config.PageSize; local offset=(page-1)*size
    local args,where={},{}
    local function add(sql,value) where[#where+1]=sql; if value~=nil then args[#args+1]=value end end
    if view=='claims' then
        local rows=DB.all([[SELECT c.id,c.lot_id,c.kind,c.reason,c.amount,c.status,c.created_at,l.label,l.item,l.metadata,EXISTS(SELECT 1 FROM lm_locks k WHERE k.scope=CONCAT('claim:',c.id)) locked FROM lm_claims c JOIN lm_lots l ON l.id=c.lot_id WHERE c.owner=? AND c.status='available' ORDER BY c.created_at DESC,c.id LIMIT ? OFFSET ?]],{s.cid,size+1,offset})
        for _,r in ipairs(rows) do r.metadata=json.decode(r.metadata) end
        local more=#rows>size; if more then table.remove(rows) end
        return {rows=rows,more=more,page=page}
    end
    if view=='market' or view=='auctions' then
        add("l.status='active'"); add('l.ends_at>?',os.time()); if view=='auctions' then add("l.kind='auction'") end
    elseif view=='mine' then add('l.seller=?',s.cid)
    elseif view=='bids' then add('EXISTS(SELECT 1 FROM lm_bids b WHERE b.lot_id=l.id AND b.bidder=?)',s.cid)
    elseif view=='history' then
        add("l.status IN ('sold','expired','cancelled','admin_cancelled','failed')"); add('(l.seller=? OR l.buyer=? OR EXISTS(SELECT 1 FROM lm_bids b WHERE b.lot_id=l.id AND b.bidder=?))',s.cid); args[#args+1]=s.cid; args[#args+1]=s.cid
    else return nil end
    if type(b.search)=='string' and #b.search<=80 and b.search~='' then add('LOCATE(?,l.label)>0',b.search) end
    if type(b.category)=='string' and #b.category<=100 and b.category~='' then add('l.category=?',b.category) end
    if b.kind=='fixed' or b.kind=='auction' then add('l.kind=?',b.kind) end
    local effective='IF(l.bid_amount>0,l.bid_amount,l.price)'
    if R.integer(b.min,0,Config.HardMaxMoney) then add(effective..'>=?',b.min) end
    if R.integer(b.max,0,Config.HardMaxMoney) then add(effective..'<=?',b.max) end
    local sort=({newest='l.created_at DESC,l.id',price_up=effective..' ASC,l.id',price_down=effective..' DESC,l.id',ending='l.ends_at ASC,l.id'})[b.sort] or 'l.created_at DESC,l.id'
    args[#args+1]=size+1; args[#args+1]=offset
    local rows=DB.all("SELECT l.*,EXISTS(SELECT 1 FROM lm_locks k WHERE k.scope=CONCAT('lot:',l.id)) locked FROM lm_lots l WHERE "..table.concat(where,' AND ')..' ORDER BY '..sort..' LIMIT ? OFFSET ?',args)
    local more=#rows>size; if more then table.remove(rows) end
    for i,l in ipairs(rows) do rows[i]=publicLot(l,s.cid) end
    return {rows=rows,more=more,page=page}
end
local function detail(s,id)
    if not uuid(id) then return end
    local l=DB.lot(id); if not l then return end
    if l.status~='active' and l.seller~=s.cid and l.buyer~=s.cid and not DB.scalar('SELECT 1 FROM lm_bids WHERE lot_id=? AND bidder=? LIMIT 1',{id,s.cid}) then return end
    l.locked=DB.locked('lot:'..id) and 1 or 0
    l.bids=DB.all('SELECT bidder_name,amount,created_at,(bidder=?) mine FROM lm_bids WHERE lot_id=? ORDER BY created_at DESC,amount DESC LIMIT 10',{s.cid,id})
    return publicLot(l,s.cid)
end
local function safely(fn) local yes,res=xpcall(fn,debug.traceback); if yes then return res end; print('[life-marketplace] '..tostring(res)); return no('unknown') end
lib.callback.register('life-marketplace:open',function(src)
    if not ready or not rate(src,'read') or not authorized(src) then return no('unavailable') end
    local cid,name=player(src); if not cid then return no('session') end
    return safely(function()
        local token=DB.uuid(); if player(src)~=cid then return no('session') end
        local s={cid=cid,name=name,token=token,expires=os.time()+Config.SessionTTL}; sessions[src]=s
        return ok({session=token,name=name,bank=exports.qbx_core:GetMoney(src,'bank'),serverTime=os.time(),terms=terms()})
    end)
end)
lib.callback.register('life-marketplace:read',function(src,b)
    if not ready or not rate(src,'read') then return no('rate') end
    local s=sessionFor(src,b); if not s then return no('session') end
    return safely(function()
        local result
        if b.action=='inventory' then local t,key=terms(); s.terms=key; result={items=inventory(src,s),terms=t}
        elseif b.action=='detail' then result=detail(s,b.id); if not result then return no('not_available') end
        elseif b.action=='list' then result=list(s,b); if not result then return no('invalid') end
        elseif b.action=='summary' then
            local c=DB.all([[SELECT c.id,c.lot_id,c.kind,c.reason,c.amount,l.label,l.item,EXISTS(SELECT 1 FROM lm_locks k WHERE k.scope=CONCAT('claim:',c.id)) locked FROM lm_claims c JOIN lm_lots l ON l.id=c.lot_id WHERE c.owner=? AND c.status='available' ORDER BY c.created_at DESC LIMIT 4]],{s.cid})
            result={claims=c,count=DB.scalar("SELECT COUNT(*) FROM lm_claims WHERE owner=? AND status='available'",{s.cid}),bank=exports.qbx_core:GetMoney(src,'bank'),categories={}}
            local set={}; for _,v in pairs(Config.Items) do set[v]=true end; for v in pairs(set) do result.categories[#result.categories+1]=v end; table.sort(result.categories)
        else return no('invalid') end
        if not same(src,s.cid,s) then return no('session') end
        return ok({result=result,serverTime=os.time()})
    end)
end)
lib.callback.register('life-marketplace:write',function(src,b)
    if not rate(src,'write') then return no('rate') end
    local s=sessionFor(src,b); if not s or not reqId(b.request) then return no('session') end
    local actions={publish=publish,buy=function(a,c,d)return trade(a,c,d,'buy')end,bid=function(a,c,d)return trade(a,c,d,'bid')end,claim=claim,cancel=cancel}
    local fn=actions[b.action]; if not fn then return no('invalid') end
    return serial(function()
        if not same(src,s.cid,s) then return no('session') end
        local replay=prior(s.cid,b.request,b.action=='cancel' and 'close' or b.action); if replay then return replay end
        return fn(src,s,b)
    end)
end)
RegisterNetEvent('life-marketplace:close',function(token) local s=sessions[source]; if s and s.token==token then sessions[source]=nil end end)
AddEventHandler('playerDropped',function() local src=source; sessions[src]=nil; rates[tostring(src)..':read']=nil; rates[tostring(src)..':write']=nil end)
local function recover()
    local rows=DB.all("SELECT * FROM lm_ops WHERE state IN ('intent','applied') ORDER BY created_at LIMIT 1000")
    for _,op in ipairs(rows) do
        local p=json.decode(op.payload)
        if op.state=='applied' and p.boot==boot then finish(op) else review(op,'restart: external outcome or persistence uncertain') end
    end
    if #rows==1000 then return recover() end
end
local function sweep()
    local lots=DB.all([[SELECT l.* FROM lm_lots l WHERE l.status='active' AND l.ends_at<=? AND NOT EXISTS(SELECT 1 FROM lm_locks k WHERE k.scope=CONCAT('lot:',l.id)) ORDER BY l.ends_at LIMIT 25]],{os.time()})
    for _,lot in ipairs(lots) do terminate(lot,'@system',lot.leader and 'sold' or 'expired','deadline') end
end
MySQL.ready(function()
    local yes,err=xpcall(function()
        assert(R.integer(Config.CommissionBps,0,10000) and R.integer(Config.MaxPrice,1,Config.HardMaxMoney) and R.integer(Config.MinStep,1,Config.HardMaxMoney),'invalid config')
        -- GlobalState survives a resource restart, not an FXServer process restart. Not an external durability guarantee.
        boot=GlobalState.lifeMarketplaceBoot
        if not boot then boot=DB.uuid(); GlobalState.lifeMarketplaceBoot=boot end
        recover(); sweep(); ready=true
        print('[life-marketplace] ready')
        CreateThread(function() while true do Wait(Config.SweepSeconds*1000); serial(function() sweep(); return ok() end) end end)
    end,debug.traceback)
    if not yes then print('[life-marketplace] startup failed: '..tostring(err)) end
end)
local function adminOutput(src,data)
    local text=json.encode(data); print('[life-marketplace admin] '..text)
    if src>0 then TriggerClientEvent('ox_lib:notify',src,{description='Резултатът е записан в сървърната конзола.',type='inform'}) end
end
RegisterCommand('marketadmin',function(src,args)
    if src~=0 and not IsPlayerAceAllowed(src,Config.AdminAce) then return end
    if not ready then return adminOutput(src,{error='not ready'}) end
    local cmd,id=args[1],args[2]
    if cmd=='review' then return adminOutput(src,DB.all("SELECT * FROM lm_ops WHERE state IN ('review','intent','applied') ORDER BY created_at LIMIT 100")) end
    if not uuid(id) then return adminOutput(src,{usage='marketadmin lot|journal|cancel <uuid> [reason]; marketadmin review'}) end
    if cmd=='lot' then return adminOutput(src,{lot=DB.lot(id),claims=DB.all('SELECT * FROM lm_claims WHERE lot_id=? LIMIT 100',{id}),lock=DB.locked('lot:'..id)}) end
    if cmd=='journal' then return adminOutput(src,{journal=DB.all('SELECT * FROM lm_journal WHERE lot_id=? ORDER BY id DESC LIMIT 100',{id}),operations=DB.all('SELECT * FROM lm_ops WHERE lot_id=? ORDER BY created_at DESC LIMIT 100',{id})}) end
    if cmd=='cancel' then
        local reason=table.concat(args,' ',3):sub(1,255); if #reason<3 then return adminOutput(src,{error='reason required'}) end
        local actor=src==0 and '@console' or (player(src) or '@admin')
        return adminOutput(src,serial(function() local lot=DB.lot(id); if lot and lot.ends_at<=os.time() then return no('expired') end; return terminate(lot,actor,'admin_cancelled',reason) end))
    end
end,false)
