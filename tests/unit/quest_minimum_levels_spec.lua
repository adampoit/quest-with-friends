describe("listed quest minimums", function()
	it("loads only the current game's values and leaves unknown IDs unknown", function()
		for game, minimum in pairs({ retail = 7, forever = 20 }) do
			local addon = { QuestEquivalencesGame = game }
			assert(loadfile("src/QuestMinimumLevels.lua"))("QuestWithFriends", addon)
			assert.are.equal(minimum, addon.questMinimumLevel(2))
			assert.is_nil(addon.questMinimumLevel(-1))
			assert.are.equal(minimum, addon.questMinimumLevel(2))
		end
	end)
end)
