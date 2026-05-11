-- Test the Ruler game fix
local function test_ruler_fix()
  print("🔧 Testing Ruler Game Fix...")
  
  local games = require("vimmaster.games")
  
  -- Test the first Ruler scenario that had the confusing instruction
  local state = games.spawn("ruler", "Easy", {})
  
  if state and state.lines and #state.lines > 0 then
    print("✅ Ruler game spawns successfully")
    
    -- Check if the instruction is clearer now
    if state.instruction and state.instruction:find("Copy line 1") then
      print("✅ Instruction is now clearer: 'Copy line 1' instead of confusing 'copy line 3'")
    else
      print("❌ Instruction still unclear")
    end
    
    print("📝 Instruction:", state.instruction)
    print("🎯 Objective:", state.objective)
  else
    print("❌ Ruler game failed to spawn")
  end
end

test_ruler_fix()
