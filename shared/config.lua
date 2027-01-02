Config = {}
Config.AutoDatabase = true   -- create the table on start (false: import sql/rsg-outdoorweed.sql yourself)
Config.UseTarget = true      -- rsg-target on the plants and the seller; without it a prompt and keys are used

-- Growing. All times are real time while the server runs; nothing changes while it is off.
Config.GrowMinutes = 180     -- from seed to harvest on soil of quality 1.0, when the plant never runs dry
Config.GrowOffline = true    -- plants also grow while their owner is not on the server (others can still find them). false: they stand still
Config.DieOffline = false    -- with GrowOffline: a dry plant also loses health and a ripe one withers meanwhile. false: a dry plant waits for water, a ripe one for its owner
Config.StartWater = 50       -- percent of water in a new plant
Config.WaterPerHour = 60     -- percent of water a plant uses in an hour
Config.DryPerHour = 50       -- percent of health a dry plant loses in an hour. It does not grow meanwhile, and dies at 0
Config.HealPerHour = 20      -- percent of health a plant with water gets back in an hour
Config.Rain = { Types = { RAIN = true, THUNDER = true }, PerMinute = 5 } -- rain waters the plants (needs rsg-weather). PerMinute = 0: no
Config.RipeHours = 12        -- a ripe plant withers after this many hours

Config.MaxPlants = 10        -- for each character
Config.Space = 1.5           -- metres between two plants
Config.Above = 5.0           -- metres of free sky a plant needs
Config.MaxSlope = 35.0       -- degrees
Config.PlaceDistance = 3.0   -- metres from the player when planting
Config.Distance = 2.0        -- metres from a plant to work on it

-- What may be done with the plants of somebody else. Officers on duty can always destroy one.
Config.Others = { care = true, harvest = true, destroy = true }
Config.BlockedJobs = { 'police', 'ambulance' } -- cannot plant or harvest while they work in this job

Config.Items = { Seed = 'weed_seed', Can = 'watering_can', Food = 'plant_food', Product = 'weed_bag' } -- weed_bag is what street dealers, the weed shop and the drug labs use
Config.Yield = { 3, 8 }      -- bags from a plant with 0 and with 100 percent health
Config.FoodBonus = 2         -- more bags from a plant that got plant food (once for each plant)
Config.Seeds = { 0, 2 }      -- seeds that come back with a harvest, from and to
Config.CanUses = 10          -- plants that can be watered with a full can
Config.CanWeight = { empty = 600, full = 5600 } -- grams

-- Seconds of work
Config.Seconds = { plant = 6, water = 4, feed = 4, harvest = 8, destroy = 6, refill = 6 }

-- How watering looks. flag 49: loops on the upper body. sweep: degrees the player swings the can from side to side (0: not).
-- The can is kept upright below the hand, with the spout ahead and tilted down by tilt degrees.
-- spout: the side of the model with the spout: 'x', '-x', 'y', '-y', or false to find it from the shape of the model.
-- grip: metres the can is moved in the hand: x ahead, y up. water: scale of the water.
-- Another animation to try: dict = 'timetable@gardener@filling_can', clip = 'gar_ig_5_filling_can'
Config.Watering = {
    dict = 'weapon@w_sp_jerrycan', clip = 'fire', flag = 49, sweep = 8.0, prop = 'prop_wateringcan',
    tilt = 35.0, spout = false, grip = vector2(0.0, 0.0), water = 2.0,
}

-- What can be grown on, and how good it is: 1.1 grows 10 percent faster, 0.8 slower. The numbers are the game's ground materials.
-- /outdoorweed soil shows the number of the ground you stand on.
Config.Soil = {
    [1109728704] = 1.5, -- deep mud
    [223086562]  = 1.1, -- marsh
    [2352068586] = 1.1, -- hard mud
    [581794674]  = 1.1, -- bushes
    [3833216577] = 1.0, -- long grass
    [3008270349] = 1.0, -- short grass
    [2409420175] = 1.0, -- dirt track
    [1333033863] = 0.9, -- grass
    [1144315879] = 0.9, -- hard clay
    [3594309083] = 0.8, -- soil
    [2461440131] = 0.8, -- hay
}

-- What a plant looks like: from = percent grown, sink = metres it is still in the ground.
Config.Looks = {
    { from = 0,   model = 'prop_weed_02', sink = 0.95 },
    { from = 10,  model = 'prop_weed_02', sink = 0.85 },
    { from = 20,  model = 'prop_weed_02', sink = 0.75 },
    { from = 30,  model = 'prop_weed_02', sink = 0.65 },
    { from = 40,  model = 'prop_weed_02', sink = 0.55 },
    { from = 50,  model = 'prop_weed_02', sink = 0.45 },
    { from = 60,  model = 'prop_weed_01', sink = 0.65 },
    { from = 70,  model = 'prop_weed_01', sink = 0.50 },
    { from = 80,  model = 'prop_weed_01', sink = 0.35 },
    { from = 90,  model = 'prop_weed_01', sink = 0.20 },
    { from = 100, model = 'prop_weed_01', sink = 0.0 },
}

-- Who sells seeds, the watering can and plant food. Goods and prices: shop "weedseeds" in rsg-inventory/shared/config.lua.
-- The place is the old weed farm below Mount Gordo. The height is corrected to the ground.
Config.Seller = {
    enabled = true, shop = 'weedseeds', model = 'a_m_y_hippy_01', at = vector4(2221.72, 5614.65, 54.90, 108.11), scenario = 'WORLD_HUMAN_SMOKING_POT',
    blip = false, -- players have to find the seller. To show it: { sprite = 140, colour = 25, scale = 0.8 }
}

-- Somebody may smell a harvest and call the police: chance in percent, quiet = seconds between two calls, radius of the area on their map.
Config.Police = { chance = 15, quiet = 300, job = 'police', radius = 150.0, seconds = 180 }

-- Reputation for each harvested plant (needs rsg-reputation). false for none.
Config.Reputation = { street = 1, citizen = -1 }

Config.Ace = 'rsg.admin'
Config.TestCommand = 'outdoorweed' -- staff: kit, grow, dry, remove or soil (false for none)

-- Discord log (rsg-core webhook channel "outdoorweed")
Config.LogPlant = false
Config.LogHarvest = true
Config.LogDestroy = true
Config.LogAdmin = true

-- Added to rsg-inventory when they are missing. Change them later in the admin menu, not here. Weights in grams.
Config.Definitions = {
    weed_seed = { label = 'Weed seed', weight = 1, stack = 100, close = true, description = 'Plant it outdoors, in grass or earth under the open sky.' },
    watering_can = { label = 'Watering can', weight = 600, stack = 1, close = true, description = 'Holds five litres. Use it while you stand in water to fill it.' },
    plant_food = { label = 'Plant food', weight = 250, stack = 20, close = true, description = 'One plant, one bag. Gives a bigger harvest.' },
    weed_bag = { label = 'Bag of weed', weight = 5, stack = 50, description = 'A few grams in a small bag. Street dealers buy it.' },
}
