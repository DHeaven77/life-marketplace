fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'life-marketplace'
author 'Life Marketplace'
version '0.1.0'
description 'Character marketplace and auctions for native Qbox'
shared_scripts {'@ox_lib/init.lua','shared/config.lua','shared/rules.lua'}
server_scripts {'@oxmysql/lib/MySQL.lua','server/db.lua','server/main.lua'}
client_script 'client/main.lua'
ui_page 'web/dist/index.html'
files {'web/dist/*'}
dependencies {'qbx_core','ox_inventory','oxmysql','ox_lib','/onesync'}
