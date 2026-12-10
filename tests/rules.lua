dofile('shared/rules.lua')
local R=MarketRules
local lot={status='active',kind='auction',seller='A',price=1000,bid_amount=0,min_step=100,ends_at=1000,original_end=1000,extend_window=30,max_extension=300}
assert(R.fee(101,500)==5)
assert(R.fee(19,500)==0)
assert(R.integer(10,1,100) and not R.integer(0/0,1,100) and not R.integer(1.1,1,100))
assert(R.bid(lot,'B',1000,900,100000).debit==1000)
assert(not R.bid(lot,'A',1000,900,100000))
assert(not R.bid(lot,'B',1000,1000,100000))
lot.leader='B'; lot.bid_amount=1000
assert(not R.bid(lot,'C',1000,900,100000))
assert(R.bid(lot,'B',1100,900,100000).debit==100)
assert(R.bid(lot,'C',1100,980,100000).ending==1010)
assert(R.bid(lot,'C',1100,970,100000).ending==1000)
lot.ends_at=1295
assert(R.bid(lot,'C',1100,1290,100000).ending==1300)
assert(R.equal({serial='x',nested={1,2}}, {nested={1,2},serial='x'}))
assert(not R.equal({serial='x'},{serial='y'}))
print('PASS: auction, fee, integer and metadata assertions')
