Config = {
    Command = 'marketplace', AllowCommand = true,
    Points = {}, -- { {coords=vec3(0,0,0), radius=2.0} }
    CommissionBps = 500, AuctionDurations = {300,900,1800}, FixedDurations = {3600,86400,259200},
    MinStep = 100, ExtendWindow = 30, MaxExtension = 300,
    MinPrice = 1, MaxPrice = 100000000, MaxQuantity = 100, MaxActive = 20,
    PageSize = 12, MaxPage = 500, SweepSeconds = 5, SessionTTL = 180, SnapshotTTL = 120,
    Rate = {read=12, write=3, window=5}, AdminAce = 'life.marketplace.admin',
    -- Explicit allowlist; add only verified items from your server. Keys are ox item names.
    Items = {water='Храни и напитки', bread='Храни и напитки', sandwich='Храни и напитки',
        radio='Електроника', phone='Електроника', repairkit='Инструменти',
        advancedrepairkit='Инструменти', bandage='Медицински',
        binoculars='Електроника', flashlight='Инструменти'},
    -- Maximum bank value across all lots, even after changing config. Keeps arithmetic exact.
    HardMaxMoney = 1000000000,
}
