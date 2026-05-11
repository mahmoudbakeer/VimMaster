-- Test Ninja game line numbering fix
local function test_ninja_fix()
  print("🥷 Testing Ninja Game Line Numbering Fix...")
  
  local games = require("vimmaster.games")
  
  -- Test multiple Ninja scenarios to check line numbering
  local line_number_issues = 0
  local total_scenarios = 0
  
  -- Test several Ninja scenarios
  for i = 1, 5 do
    local state = games.spawn("ninja", "Easy", {})
    if state and state.objective and state.hint then
      total_scenarios = total_scenarios + 1
      
      -- Check if objective shows correct line number
      local actual_line = state.target_row + 5 -- HEADER_SIZE + 1
      local displayed_line = tonumber(state.objective:match("line (%d+)"))
      
      if displayed_line and displayed_line == actual_line then
        print("✅ Scenario " .. i .. ": Line numbers match")
        print("   Target: " .. actual_line .. ", Displayed: " .. displayed_line)
      else
        line_number_issues = line_number_issues + 1
        print("❌ Scenario " .. i .. ": Line number mismatch")
        print("   Target: " .. (actual_line or "unknown") .. ", Displayed: " .. (displayed_line or "unknown"))
        print("   Objective: " .. state.objective)
        print("   Hint: " .. state.hint)
      end
    else
      print("❌ Scenario " .. i .. ": Failed to spawn")
    end
  end
  
  print("\n📊 Results:")
  print("Total scenarios tested: " .. total_scenarios)
  print("Scenarios with line number issues: " .. line_number_issues)
  
  if line_number_issues == 0 then
    print("🎉 All Ninja line numbers are now correct!")
    return true
  else
    print("⚠️ Some Ninja line numbers still need fixing")
    return false
  end
end

test_ninja_fix()
