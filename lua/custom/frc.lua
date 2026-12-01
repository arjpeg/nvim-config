-- FRC robot code: build, deploy, and vendordeps.
--
-- Replaces the FRCNeovim plugin, which was unmaintained and hand-rolled its own
-- terminal window management on top of APIs deprecated in Neovim 0.11. The
-- terminal work is toggleterm's job here; everything below is FRC-specific.

local M = {}

-- Newest installed WPILib season, e.g. ~/wpilib/2026/jdk. Gradle needs the JDK
-- WPILib ships (17); it is passed explicitly so no global JAVA_HOME is needed,
-- which would otherwise break jdtls — see ftplugin/java.lua.
local function wpilib_jdk()
  local seasons = vim.fn.glob(vim.fn.expand '$HOME/wpilib/*', true, true)
  table.sort(seasons)
  local newest = seasons[#seasons]
  return newest and newest .. '/jdk' or nil
end

-- Robot project containing the current buffer.
local function robot_root()
  return vim.fs.root(0, { '.wpilib', 'settings.gradle', 'gradlew' })
end

-- GradleRIO reads the team number from here, so read it from the same place
-- rather than duplicating it in config.
local function team_number(root)
  local read, lines = pcall(vim.fn.readfile, root .. '/.wpilib/wpilib_preferences.json')
  if not read then
    return nil
  end
  local decoded, prefs = pcall(vim.json.decode, table.concat(lines, '\n'))
  return decoded and prefs.teamNumber or nil
end

-- Run a gradle task in a floating terminal rooted at the robot project. The
-- window stays open on failure so the compiler output is readable, and closes
-- itself on success.
local function gradle(label, args)
  local root = robot_root()
  if not root then
    vim.notify('Not inside an FRC robot project', vim.log.levels.ERROR)
    return
  end

  vim.cmd 'silent! wall'

  local cmd = './gradlew ' .. args
  local jdk = wpilib_jdk()
  if jdk then
    cmd = cmd .. ' -Dorg.gradle.java.home=' .. vim.fn.shellescape(jdk)
  end

  local term
  term = require('toggleterm.terminal').Terminal:new {
    cmd = cmd,
    dir = root,
    direction = 'float',
    close_on_exit = false,
    on_exit = function(_, _, code)
      vim.schedule(function()
        if code == 0 then
          vim.notify(label .. ': success')
          term:close()
        else
          vim.notify(('%s: failed (exit %d)'):format(label, code), vim.log.levels.ERROR)
        end
      end)
    end,
  }
  term:toggle()
end

-- Fetch a vendordep JSON and drop it in vendordeps/ under its declared fileName.
local function add_vendordep(url)
  local root = robot_root()
  if not root then
    vim.notify('Not inside an FRC robot project', vim.log.levels.ERROR)
    return
  end

  if not url:match '%.json$' then
    local answer = vim.fn.confirm(url .. '\ndoes not end in .json. Fetch it anyway?', '&Yes\n&No', 2)
    if answer ~= 1 then
      return
    end
  end

  vim.system({ 'curl', '-fsSL', url }, { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        vim.notify('Could not fetch ' .. url .. '\n' .. (result.stderr or ''), vim.log.levels.ERROR)
        return
      end

      local ok, dep = pcall(vim.json.decode, result.stdout)
      if not ok or type(dep) ~= 'table' or not dep.fileName then
        vim.notify('Not a vendordep: no fileName in the JSON at ' .. url, vim.log.levels.ERROR)
        return
      end

      local dir = root .. '/vendordeps'
      vim.fn.mkdir(dir, 'p')
      vim.fn.writefile(vim.split(result.stdout, '\n'), dir .. '/' .. dep.fileName)
      vim.notify(('Added %s %s — run :BuildRobotCode to pick it up'):format(dep.fileName, dep.version or ''))
    end)
  end)
end

function M.setup()
  vim.api.nvim_create_user_command('BuildRobotCode', function()
    gradle('build', 'build')
  end, { desc = 'FRC: build robot code' })

  vim.api.nvim_create_user_command('DeployRobotCode', function()
    local root = robot_root()
    local team = root and team_number(root)
    -- --offline matters at competition, where there is no internet on the field.
    local args = 'deploy --offline'
    if team then
      args = args .. ' -PteamNumber=' .. team
    end
    gradle('deploy', args)
  end, { desc = 'FRC: deploy robot code to the roboRIO' })

  -- Long-running: this blocks until the sim GUI is closed. Toggle the float
  -- away with the usual toggleterm mapping to keep working while it runs.
  vim.api.nvim_create_user_command('SimulateRobotCode', function()
    gradle('simulate', 'simulateJava')
  end, { desc = 'FRC: run robot code in simulation' })

  vim.api.nvim_create_user_command('AddVendorDep', function(opts)
    add_vendordep(opts.args)
  end, { nargs = 1, desc = 'FRC: add a vendordep from a URL' })

  vim.keymap.set('n', '<leader>rb', '<cmd>BuildRobotCode<cr>', { desc = 'FRC: [B]uild robot code' })
  vim.keymap.set('n', '<leader>rd', '<cmd>DeployRobotCode<cr>', { desc = 'FRC: [D]eploy robot code' })
  vim.keymap.set('n', '<leader>rs', '<cmd>SimulateRobotCode<cr>', { desc = 'FRC: [S]imulate robot code' })
  vim.keymap.set('n', '<leader>rv', ':AddVendorDep ', { desc = 'FRC: add [V]endordep' })
end

return M
