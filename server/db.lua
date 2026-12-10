DB = {}
function DB.q(sql,p) return {query=sql,values=p or {}} end
function DB.tx(rows)
    if not MySQL.transaction.await(rows) then error('Marketplace SQL transaction failed') end
end
function DB.uuid() return MySQL.scalar.await('SELECT UUID()') end
function DB.one(sql,p) return MySQL.single.await(sql,p or {}) end
function DB.all(sql,p) return MySQL.query.await(sql,p or {}) end
function DB.scalar(sql,p) return MySQL.scalar.await(sql,p or {}) end
function DB.lot(id) return DB.one('SELECT * FROM lm_lots WHERE id=?',{id}) end
function DB.op(id) return DB.one('SELECT * FROM lm_ops WHERE id=?',{id}) end
function DB.locked(scope) return DB.scalar('SELECT op_id FROM lm_locks WHERE scope=?',{scope}) end
function DB.guard(scope,op,tableName,id,status,version)
    -- tableName is internal constant, never client input. NOT NULL target makes a stale guard fail.
    local sql='INSERT INTO lm_locks(scope,target,op_id) VALUES (?,(SELECT id FROM '..tableName..' WHERE id=? AND status=?'
    local p={scope,id,status}
    if version~=nil then sql=sql..' AND version=?'; p[#p+1]=version end
    p[#p+1]=op
    return DB.q(sql..'),?)',p)
end
function DB.journal(op,lot,actor,event,amount,detail)
    return DB.q('INSERT INTO lm_journal(op_id,lot_id,actor,event,amount,detail,created_at) VALUES (?,?,?,?,?,?,?)',
        {op,lot,actor,event,amount,tostring(detail):sub(1,255),os.time()})
end
function DB.claim(origin,lot,owner,kind,reason,amount)
    return DB.q('INSERT INTO lm_claims(id,origin,lot_id,owner,kind,reason,amount,created_at) VALUES (UUID(),?,?,?,?,?,?,?)',
        {origin,lot,owner,kind,reason,amount,os.time()})
end
function DB.operation(id,actor,req,lot,claim,action,amount,payload)
    return DB.q('INSERT INTO lm_ops(id,actor,request_id,lot_id,claim_id,action,state,amount,payload,created_at,updated_at) VALUES (?,?,?,?,NULLIF(?,\'\'),?,\'intent\',?,?,?,?)',
        {id,actor,req,lot,claim or '',action,amount,json.encode(payload),os.time(),os.time()})
end
