--!strict
require(script.Parent.Hud.Hud).start()
task.spawn(function() require(script.Parent.World.ShopView).start() end)
task.spawn(function() require(script.Parent.World.WorldView).start() end)
require(script.Parent.Wipe.WipeController).start()
