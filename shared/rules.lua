MarketRules = {}
local R = MarketRules
function R.integer(n, low, high)
    return type(n)=='number' and n==n and n>=low and n<=high and n%1==0
end
function R.contains(t, n) for _,v in ipairs(t) do if v==n then return true end end return false end
function R.fee(amount,bps) return math.floor(amount*bps/10000) end
function R.bid(lot, actor, amount, now, cap)
    if lot.status~='active' or lot.kind~='auction' or now>=lot.ends_at then return nil,'expired' end
    if lot.seller==actor then return nil,'self_trade' end
    if not R.integer(amount,1,cap) then return nil,'invalid' end
    local minimum=lot.leader and lot.bid_amount+lot.min_step or lot.price
    if amount<minimum then return nil,'bid_low' end
    local debit=amount-(lot.leader==actor and lot.bid_amount or 0)
    local ending=lot.ends_at
    if ending-now<=lot.extend_window then ending=math.max(ending,math.min(now+lot.extend_window,lot.original_end+lot.max_extension)) end
    return {debit=debit,ending=ending}
end
function R.equal(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~='table' then return a==b end
    for k,v in pairs(a) do if not R.equal(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
