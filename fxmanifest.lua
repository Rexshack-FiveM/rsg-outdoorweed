fx_version 'cerulean'
game 'gta5'
name 'rsg-outdoorweed'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-outdoorweed'
description 'RSG outdoor weed for FiveM for GTA V Enhanced: players buy weed seeds, plant them almost anywhere on grass or earth, look after the plants and harvest them'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua' }
client_scripts { 'client/plants.lua', 'client/actions.lua', 'client/seller.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', 'server/main.lua', 'server/actions.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'rsg-gizmo', 'oxmysql' }
