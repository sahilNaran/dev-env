return {
  "mfussenegger/nvim-dap",
  dependencies = {
    "rcarriga/nvim-dap-ui",
    "nvim-neotest/nvim-nio",
    "theHamsta/nvim-dap-virtual-text",
    "williamboman/mason.nvim",
    "jay-babu/mason-nvim-dap.nvim",
  },
  config = function()
    local dap = require("dap")
    local dapui = require("dapui")
    local langs = require("banana.langs")

    -- automasonintaller.lua installs the adapters listed by the language modules.
    require("mason-nvim-dap").setup({
      automatic_installation = true,
      handlers = {},
    })

    dapui.setup()
    require("nvim-dap-virtual-text").setup({})

    -- Open/close DAP UI automatically
    dap.listeners.before.attach.dapui_config = function() dapui.open() end
    dap.listeners.before.launch.dapui_config = function() dapui.open() end
    dap.listeners.before.event_terminated.dapui_config = function() dapui.close() end
    dap.listeners.before.event_exited.dapui_config = function() dapui.close() end

    -- Adapters and launch configurations from lua/banana/langs/*.lua. They run
    -- after mason-nvim-dap.setup() so they override its defaults.
    for _, setup in ipairs(langs.dap_setups) do
      setup(dap)
    end

    local sign = vim.fn.sign_define
    sign("DapBreakpoint", { text = "●", texthl = "DiagnosticError", linehl = "", numhl = "" })
    sign("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn", linehl = "", numhl = "" })
    sign("DapStopped", { text = "▶", texthl = "DiagnosticInfo", linehl = "Visual", numhl = "" })

    local map = function(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { desc = desc })
    end
    map("<leader>db", dap.toggle_breakpoint, "Toggle breakpoint")
    map("<leader>dB", function() dap.set_breakpoint(vim.fn.input("Condition: ")) end, "Conditional breakpoint")
    map("<leader>dc", dap.continue, "Continue / Start")
    map("<leader>dC", dap.run_to_cursor, "Run to cursor")
    map("<leader>do", dap.step_over, "Step over")
    map("<leader>di", dap.step_into, "Step into")
    map("<leader>dO", dap.step_out, "Step out")
    map("<leader>dr", dap.repl.toggle, "Toggle REPL")
    map("<leader>dl", dap.run_last, "Run last")
    map("<leader>dq", dap.terminate, "Terminate")
    map("<leader>du", dapui.toggle, "Toggle DAP UI")
    map("<leader>de", function() dapui.eval(nil, { enter = true }) end, "Eval expression")
  end,
}
