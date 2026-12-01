-- Eclipse JDT Language Server for Java.
--
-- jdtls needs one server instance per project, each with its own workspace
-- directory, so it is not started through nvim-lspconfig like the other
-- servers. The actual startup lives in `ftplugin/java.lua`.
return {
  'mfussenegger/nvim-jdtls',
  ft = 'java',
}
