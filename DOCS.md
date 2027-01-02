# rsg-outdoorweed documentation

> **For FiveM for GTA V Enhanced only.** Nothing here has been tested in game.

## Files
| File | What it does |
|---|---|
| `shared/config.lua` | All settings |
| `server/main.lua` | The plants: loading, growing, saving, and who is told about which plant |
| `server/actions.lua` | Planting, watering, feeding, harvesting, destroying, the seller, items, staff command |
| `client/plants.lua` | Props, targets and the card next to a plant |
| `client/actions.lua` | Checking the ground, animations, police area |
| `client/seller.lua` | The seed seller |
| `html/` | The card. It never takes the cursor, so push-to-talk keeps working |

## Settings (`shared/config.lua`)
| Setting | Meaning |
|---|---|
| `GrowMinutes` | minutes from seed to harvest on soil of quality 1.0 |
| `GrowOffline` | plants also grow while their owner is offline (on). They still use water and stop when dry. `false`: they stand still |
| `DieOffline` | with `GrowOffline`: dry plants lose health and ripe ones wither while the owner is offline (off) |
| `StartWater`, `WaterPerHour`, `DryPerHour`, `HealPerHour` | percent of water at the start and used in an hour; health lost when dry and won back when wet |
| `Rain` | weather types that water plants, and how much a minute |
| `RipeHours` | how long a ripe plant stays |
| `MaxPlants`, `Space`, `Above`, `MaxSlope`, `PlaceDistance`, `Distance` | limits for planting and reach |
| `Others`, `BlockedJobs` | what may be done with somebody else's plants; jobs that cannot plant, harvest or buy |
| `Items`, `Yield`, `FoodBonus`, `Seeds`, `CanUses`, `CanWeight` | items and amounts |
| `Seconds` | length of each piece of work |
| `Watering` | animation, swing, can and water while watering |
| `Soil` | ground materials and their quality. Add one with the number that `/outdoorweed soil` shows |
| `Looks` | model and depth for each stage of growth |
| `Seller`, `Police`, `Reputation` | the seller, the chance of a report, points for each harvest |
| `Definitions` | items that are added when they are missing |

Growing per minute: `100 / GrowMinutes * quality` percent while there is water.

## Items
| Item | Weight | Stack |
|---|---|---|
| `weed_seed` | 1 g | 100 |
| `plant_food` | 250 g | 20 |
| `watering_can` | 600 g empty, 5,600 g full | 1 |
| `weed_bag` (also of rsg-drugs and rsg-streetdealer) | 5 g | 50 |

The durability of a can shows how full it is. An empty one stays at 1%, because rsg-inventory does not let players use items at 0%. By hand: `rsg-inventory/sql/add-outdoorweed.sql`.

## Money
The shop `weedseeds` of rsg-inventory sells the goods (`shop:weedseeds`, with the shop price, demand and sales tax). This resource pays nothing. Ten healthy plants without food give about 80 bags, worth about $1,050 to $1,450 at street dealers, who buy at most 20 a day each from one character.

## Security
- Each piece of work is announced, timed and checked on the server at its start and its end: alive, on foot, in the normal world, not cuffed, near enough, items, job, owner, limits. Work that ends too early is reported to rsg-anticheat.
- A player's game is only told about plants in its own 100 metre square and the eight around it, so nobody can read all plants from memory.
- The server cannot see the ground. It trusts the player's game about the material (only those in `Config.Soil` count), the slope, the sky, and standing in water when filling a can. A modified game could plant on a road or claim better soil; the number of plants, the distance and the harvest stay limited.

## Different from esx_uteknark
- The server checks the real position of a player. In the original, the player's game sent the position for planting, tending, harvesting and destroying, so a modified game could harvest every plant on the map from anywhere.
- Every player was sent every plant on the map. Now only those nearby.
- Good soil really is faster. In the original, a higher quality made plants grow slower, and `TimeMultiplier` counted twice.
- Two server messages for a player who is too far away stopped the script with an error (`distance'm)'`). Gone.
- New: water, health, rain, plant food, owners, a limit for each character, a preview while planting, a card, a seller, police reports, reputation, Discord log, ten languages.

## Database
`rsg_outdoorweed`: one row for each plant. Saved every two minutes and when the resource stops; removed with the character.

## Commands
`/outdoorweed kit | grow | dry | remove | soil` for `rsg.admin`.

## Discord log
Channel `outdoorweed`: `set rsg_webhook_outdoorweed "<url>"`. Events: `plant` (`Config.LogPlant`, off), `harvest`, `destroy`, `admin`.

## To check in game
1. The depth of the plants at each stage, and the see-through plant while planting.
2. Which ground works, and whether the sky check refuses places it should not. `/outdoorweed soil` helps.
3. Where the seller stands and faces. The place is from the game's scripts, the heading is a guess.
4. The watering can in the hand and where the water comes out (`Config.Watering`), and the animations for planting, watering and harvesting.
5. Filling the can while standing in shallow water.
6. The fire when a plant is destroyed, and that other players see it.
7. Times and amounts, after some real play.

## 1.1.0: growing while offline
`Config.PauseOffline` is replaced by `Config.GrowOffline` (on by default) and `Config.DieOffline` (off). If you keep your own config, add both lines.

## 1.1.1: watering
The player now pours: the animation plays on the upper body and starts again when something ends it, the can swings from side to side, and water comes out of it (only on the player's own screen). Settings: `Config.Watering`. If you keep your own config, copy that block into it.

## 1.1.2: the can is upright
The watering can was upside down. It no longer follows the wrist: the script keeps it upright below the hand, with the spout ahead and tilted down. `Config.Watering` changed: `tilt`, `spout`, `grip` and `water` replace `pos`, `rot` and the old `water`. If you keep your own config, copy that block into it.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
