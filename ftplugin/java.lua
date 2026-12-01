-- Start jdtls for this buffer's project.
--
-- Tuned for WPILib / GradleRIO robot projects: the language server itself runs
-- on a modern JDK (jdtls requires 21+), while the project is compiled and
-- imported with the JDK that ships with WPILib, which is what `./gradlew` uses.

local ok, jdtls = pcall(require, 'jdtls')
if not ok then
  return
end

local mason = vim.fn.stdpath 'data' .. '/mason/packages/jdtls'

local launcher = vim.fn.glob(mason .. '/plugins/org.eclipse.equinox.launcher_*.jar', true, true)[1]
if not launcher then
  vim.notify('jdtls: launcher jar missing, run :MasonInstall jdtls', vim.log.levels.WARN)
  return
end

-- Platform-specific Equinox configuration directory.
local uname = vim.uv.os_uname()
local os_name = ({ Darwin = 'mac', Linux = 'linux', Windows_NT = 'win' })[uname.sysname] or 'linux'
local is_arm = uname.machine == 'arm64' or uname.machine == 'aarch64'
local config_dir = mason .. '/config_' .. os_name .. ((is_arm and os_name ~= 'win') and '_arm' or '')

-- The JVM that runs jdtls. It must be 21+, which rules out the WPILib JDK, and
-- looking it up explicitly means a JAVA_HOME pointed at the WPILib JDK (a
-- common thing to do for FRC) doesn't silently break the language server.
local java_bin = vim.fn.exepath 'java'
if uname.sysname == 'Darwin' then
  local home = vim.fn.system { '/usr/libexec/java_home', '-v', '21+' }
  if vim.v.shell_error == 0 then
    java_bin = vim.trim(home) .. '/bin/java'
  end
end

-- Newest installed WPILib season, e.g. ~/wpilib/2026.
local function wpilib_home()
  local seasons = vim.fn.glob(vim.fn.expand '$HOME/wpilib/*', true, true)
  table.sort(seasons)
  return seasons[#seasons]
end

local root_dir = vim.fs.root(0, { '.wpilib', 'settings.gradle', 'gradlew', 'build.gradle', 'pom.xml', '.git' })
if not root_dir then
  return
end

-- One workspace per project, kept out of the repo.
local workspace = vim.fn.stdpath 'cache' .. '/jdtls/' .. vim.fn.fnamemodify(root_dir, ':p:h:t')

local settings = {
  java = {
    signatureHelp = { enabled = true },
    contentProvider = { preferred = 'fernflower' },
    -- Pull down sources so `gd` into WPILib lands on real code, not bytecode.
    eclipse = { downloadSources = true },
    maven = { downloadSources = true },
    inlayHints = { parameterNames = { enabled = 'literals' } },
    completion = {
      favoriteStaticMembers = {
        'edu.wpi.first.units.Units.*',
        'org.junit.jupiter.api.Assertions.*',
        'org.junit.jupiter.api.Assumptions.*',
        'org.mockito.Mockito.*',
        'org.mockito.ArgumentMatchers.*',
      },
    },
    configuration = {
      updateBuildConfiguration = 'automatic',
    },
    import = {
      gradle = {
        enabled = true,
        wrapper = { enabled = true },
        -- WPILib's annotation processors (@Logged and friends) break the
        -- Gradle import; the official VS Code settings disable them too.
        annotationProcessing = { enabled = false },
      },
    },
  },
}

-- Point the compiler and the Gradle import at the WPILib JDK when it's present,
-- so jdtls resolves the same classpath `./gradlew build` does.
local wpilib = wpilib_home()
if wpilib then
  local jdk = wpilib .. '/jdk'
  settings.java.configuration.runtimes = {
    { name = 'JavaSE-17', path = jdk, default = true },
  }
  settings.java.import.gradle.java = { home = jdk }
end

local extended_capabilities = jdtls.extendedClientCapabilities
extended_capabilities.resolveAdditionalTextEditsSupport = true

jdtls.start_or_attach {
  cmd = {
    java_bin,
    '-Declipse.application=org.eclipse.jdt.ls.core.id1',
    '-Dosgi.bundles.defaultStartLevel=4',
    '-Declipse.product=org.eclipse.jdt.ls.core.product',
    '-Dlog.protocol=true',
    '-Dlog.level=ALL',
    '-Xmx2g',
    '--add-modules=ALL-SYSTEM',
    '--add-opens',
    'java.base/java.util=ALL-UNNAMED',
    '--add-opens',
    'java.base/java.lang=ALL-UNNAMED',
    '-jar',
    launcher,
    '-configuration',
    config_dir,
    '-data',
    workspace,
  },
  root_dir = root_dir,
  settings = settings,
  capabilities = require('blink.cmp').get_lsp_capabilities(),
  init_options = { extendedClientCapabilities = extended_capabilities },
}
