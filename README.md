# rsg-outdoorweed
Grow weed outdoors with the RSG FiveM framework (GTA V Enhanced), almost anywhere on grass or earth. A modern successor to [esx_uteknark](https://github.com/DemmyDemon/esx_uteknark).

## How it works
1. Find the **seed seller** at the old weed farm below Mount Gordo. They sell weed seeds ($20), plant food ($30) and a full watering can ($75), before the economy's multiplier and tax. There is no map icon (`Config.Seller.blip`).
2. Use a **seed** from the inventory. You see where the plant will stand, and why a place does not work: wrong ground, too steep, no open sky, or too close to another plant. Left click plants it.
3. **Look after it.** Stand next to a plant to see its growth, water, health and soil. Water it with the can. A dry plant stops growing and dies after about two hours. Rain waters it too. Plant food, once per plant, gives 2 more bags.
4. The can waters ten plants. Use it while you stand in water to fill it.
5. After about **3 hours**, depending on the soil, harvest 3 to 8 **bags of weed** (the healthier, the more) and 0 to 2 seeds. Sell the bags to street dealers or the weed shop, like those of the drug labs.

Good to know:
- Plants also grow while their owner is offline (`Config.GrowOffline`), as long as they have water. They cannot die of thirst or wither meanwhile: a dry plant waits for water, a ripe one for its owner (`Config.DieOffline`). While the owner is online, a ripe plant withers after 12 hours.
- Everybody who finds a plant can water, harvest or destroy it (`Config.Others`). Hide it well.
- A harvest can be smelled: 15% chance that officers on duty get an area on their map. They can destroy plants.
- 10 plants for each character. Police and medics on duty cannot plant, harvest or buy seeds.

## Install
1. Put `rsg-outdoorweed` in `resources` and add `ensure rsg-outdoorweed` after `rsg-drugs` in server.cfg. The table is created on start, or import `sql/rsg-outdoorweed.sql`.
2. Needs rsg-core 2.29.5, rsg-inventory 2.29.0 (shop and pictures), rsg-gizmo and oxmysql. Works with rsg-target, rsg-weather, rsg-police, rsg-reputation and rsg-anticheat when they run.
3. The items are added by themselves. If you keep your own `rsg-inventory/shared/config.lua`, copy the shop `weedseeds` into it.

Settings: `shared/config.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

## Staff
`/outdoorweed kit` (seeds, food and a full can), `grow` (+20%), `dry` and `remove` (plants within 10 metres), `soil` (the ground you stand on). Needs `rsg.admin`.

## Discord log
Channel `outdoorweed`: `set rsg_webhook_outdoorweed "https://discord.com/api/webhooks/..."` in server.cfg (or the default `set rsg_webhook`). Harvests, destroyed plants and staff commands are logged; planting is off (`Config.LogPlant`).

Not tested in game yet; see "To check in game" in DOCS.md.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3). Parts of the settings come from esx_uteknark (MIT), see [THIRD-PARTY-LICENSES.md](THIRD-PARTY-LICENSES.md).
