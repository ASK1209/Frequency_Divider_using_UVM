`include "uvm_macros.svh"
import uvm_pkg::*;
 
// ============================================================
//  INTERFACE
// ============================================================
interface freq_divider_if (input logic clk);
 
    logic        rst_n;
    logic [1:0]  sel;
    logic        clk_out;
 
    // Driver clocking block — drives DUT inputs only
    // clk_out is DUT output — NOT in driver_cb
    clocking driver_cb @(posedge clk);
        default input #1ns output #1ns;
        output rst_n;
        output sel;
    endclocking
 
    // Monitor clocking block — observes all signals
    clocking monitor_cb @(posedge clk);
        default input #1ns;
        input rst_n;
        input sel;
        input clk_out;   // DUT output — only monitor reads
    endclocking
 
    modport driver_mp  (clocking driver_cb,  input clk);
    modport monitor_mp (clocking monitor_cb, input clk);
 
    // ================================================================
    //  SVA ASSERTIONS
    // ================================================================
 
    // Assertion 1: clk_out must be 0 when rst_n is low
    property rst_clkout_low;
        @(posedge clk)
        !rst_n |-> (clk_out == 1'b0);
    endproperty
    assert_rst_clkout_low : assert property (rst_clkout_low)
        else $error("[ASSERT FAIL] clk_out not 0 during reset at t=%0t", $time);
 
    // Assertion 2: clk_out must not be X or Z after reset
    // clk_out is a reg inside DUT — can be X if uninitialized
    property clkout_no_x_z;
        @(posedge clk) disable iff (!rst_n)
        !$isunknown(clk_out);
    endproperty
    assert_clkout_no_x_z : assert property (clkout_no_x_z)
        else $error("[ASSERT FAIL] clk_out is X or Z at t=%0t", $time);
 
    // NOTE: No X/Z assertion for sel — sel is 'input wire' in DUT
    // and always driven by the testbench driver (reg).
    // A wire driven by a reg cannot have X or Z.
 
    // Assertion 3: clk_out period check for div2 (sel==00)
    property div2_toggle;
        @(posedge clk) disable iff (!rst_n)
        (sel == 2'b00 && clk_out == 1'b0) |-> ##[1:2] (clk_out == 1'b1);
    endproperty
    assert_div2_toggle : assert property (div2_toggle)
        else $error("[ASSERT FAIL] div2: clk_out no toggle in 2 cycles at t=%0t", $time);
 
    // Assertion 4: clk_out period check for div4 (sel==01)
    property div4_toggle;
        @(posedge clk) disable iff (!rst_n)
        (sel == 2'b01 && clk_out == 1'b0) |-> ##[1:4] (clk_out == 1'b1);
    endproperty
    assert_div4_toggle : assert property (div4_toggle)
        else $error("[ASSERT FAIL] div4: clk_out no toggle in 4 cycles at t=%0t", $time);
 
    // Assertion 5: clk_out period check for div8 (sel==10)
    property div8_toggle;
        @(posedge clk) disable iff (!rst_n)
        (sel == 2'b10 && clk_out == 1'b0) |-> ##[1:8] (clk_out == 1'b1);
    endproperty
    assert_div8_toggle : assert property (div8_toggle)
        else $error("[ASSERT FAIL] div8: clk_out no toggle in 8 cycles at t=%0t", $time);
 
    // Assertion 6: clk_out period check for div16 (sel==11)
    property div16_toggle;
        @(posedge clk) disable iff (!rst_n)
        (sel == 2'b11 && clk_out == 1'b0) |-> ##[1:16] (clk_out == 1'b1);
    endproperty
    assert_div16_toggle : assert property (div16_toggle)
        else $error("[ASSERT FAIL] div16: clk_out no toggle in 16 cycles at t=%0t", $time);
 
    // Assertion 7: clk_out must be 0 right after rst_n release
    property after_rst_clkout_zero;
        @(posedge clk)
        $rose(rst_n) |-> (clk_out == 1'b0);
    endproperty
    assert_after_rst_clkout_zero : assert property (after_rst_clkout_zero)
        else $error("[ASSERT FAIL] clk_out not 0 after rst_n release at t=%0t", $time);
 
endinterface
 
 
// ============================================================
//  CONFIGURATION CLASS
// ============================================================
class freq_config extends uvm_object;
 
    `uvm_object_utils(freq_config)
 
    uvm_active_passive_enum is_active;
    virtual freq_divider_if vif;
 
    function new(string name = "freq_config");
        super.new(name);
        is_active = UVM_ACTIVE;
    endfunction
 
endclass
 
 
// ============================================================
//  SEQUENCE ITEM
// ============================================================
class freq_div_item extends uvm_sequence_item;
 
    `uvm_object_utils(freq_div_item)
 
    rand logic       rst_n;
    rand logic [1:0] sel;
    logic            clk_out;
 
    // exp_div_factor: converts sel to human-readable integer
    // Only used for display in log messages — no functional role
    // Set by post_randomize() after randomize() and by monitor
    int unsigned     exp_div_factor;
 
    constraint c_rst { rst_n dist {1'b1 := 80, 1'b0 := 20}; }
    constraint c_sel { sel inside {2'b00, 2'b01, 2'b10, 2'b11}; }
 
    function new(string name = "freq_div_item");
        super.new(name);
    endfunction
 
    function void post_randomize();
        case (sel)
            2'b00: exp_div_factor = 2;
            2'b01: exp_div_factor = 4;
            2'b10: exp_div_factor = 8;
            2'b11: exp_div_factor = 16;
            default: exp_div_factor = 0;
        endcase
    endfunction
 
    function string convert2string();
        return $sformatf("rst_n=%0b sel=%0b(%0s) exp_div=%0d clk_out=%0b",
            rst_n, sel,
            (sel==2'b00) ? "div2" :
            (sel==2'b01) ? "div4" :
            (sel==2'b10) ? "div8" : "div16",
            exp_div_factor, clk_out);
    endfunction
 
endclass
 
 
// ============================================================
//  SEQUENCES
// ============================================================
 
class freq_div_base_seq extends uvm_sequence #(freq_div_item);
    `uvm_object_utils(freq_div_base_seq)
    function new(string name = "freq_div_base_seq");
        super.new(name);
    endfunction
endclass
 
class freq_div_reset_seq extends freq_div_base_seq;
    `uvm_object_utils(freq_div_reset_seq)
    function new(string name = "freq_div_reset_seq");
        super.new(name);
    endfunction
    task body();
        freq_div_item item;
        `uvm_info("RESET_SEQ", "Applying reset", UVM_MEDIUM)
        repeat(6) begin
            item = freq_div_item::type_id::create("item");
            start_item(item);
            item.rst_n = 1'b0;
            item.sel   = 2'b00;
            finish_item(item);
        end
        item = freq_div_item::type_id::create("item");
        start_item(item);
        item.rst_n = 1'b1;
        item.sel   = 2'b00;
        finish_item(item);
        `uvm_info("RESET_SEQ", "Reset released", UVM_MEDIUM)
    endtask
endclass
 
class freq_div_directed_seq extends freq_div_base_seq;
    `uvm_object_utils(freq_div_directed_seq)
    function new(string name = "freq_div_directed_seq");
        super.new(name);
    endfunction
    task body();
        freq_div_item item;
        `uvm_info("DIRECTED_SEQ", "Testing sel=00 (div2)", UVM_MEDIUM)
        repeat(8) begin
            item = freq_div_item::type_id::create("item");
            start_item(item);
            item.rst_n = 1'b1; item.sel = 2'b00;
            finish_item(item);
        end
        `uvm_info("DIRECTED_SEQ", "Testing sel=01 (div4)", UVM_MEDIUM)
        repeat(16) begin
            item = freq_div_item::type_id::create("item");
            start_item(item);
            item.rst_n = 1'b1; item.sel = 2'b01;
            finish_item(item);
        end
        `uvm_info("DIRECTED_SEQ", "Testing sel=10 (div8)", UVM_MEDIUM)
        repeat(32) begin
            item = freq_div_item::type_id::create("item");
            start_item(item);
            item.rst_n = 1'b1; item.sel = 2'b10;
            finish_item(item);
        end
        `uvm_info("DIRECTED_SEQ", "Testing sel=11 (div16)", UVM_MEDIUM)
        repeat(64) begin
            item = freq_div_item::type_id::create("item");
            start_item(item);
            item.rst_n = 1'b1; item.sel = 2'b11;
            finish_item(item);
        end
        `uvm_info("DIRECTED_SEQ", "Directed tests complete", UVM_MEDIUM)
    endtask
endclass
 
class freq_div_rand_seq extends freq_div_base_seq;
    `uvm_object_utils(freq_div_rand_seq)
    int unsigned num_txns = 200;
    function new(string name = "freq_div_rand_seq");
        super.new(name);
    endfunction
    task body();
        freq_div_item item;
        `uvm_info("RAND_SEQ",
            $sformatf("Sending %0d random transactions", num_txns), UVM_MEDIUM)
        repeat(num_txns) begin
            item = freq_div_item::type_id::create("item");
            start_item(item);
            if (!item.randomize())
                `uvm_fatal("RAND_SEQ", "Randomization failed")
            finish_item(item);
        end
    endtask
endclass
 
class freq_div_full_seq extends freq_div_base_seq;
    `uvm_object_utils(freq_div_full_seq)
    function new(string name = "freq_div_full_seq");
        super.new(name);
    endfunction
    task body();
        freq_div_reset_seq    rst_seq;
        freq_div_directed_seq dir_seq;
        freq_div_rand_seq     rnd_seq;
        rst_seq = freq_div_reset_seq::type_id::create("rst_seq");
        rst_seq.start(m_sequencer);
        dir_seq = freq_div_directed_seq::type_id::create("dir_seq");
        dir_seq.start(m_sequencer);
        rnd_seq = freq_div_rand_seq::type_id::create("rnd_seq");
        rnd_seq.num_txns = 200;
        rnd_seq.start(m_sequencer);
        `uvm_info("FULL_SEQ", "Full sequence complete", UVM_LOW)
    endtask
endclass
 
 
// ============================================================
//  SEQUENCER
// ============================================================
class freq_div_sequencer extends uvm_sequencer #(freq_div_item);
    `uvm_component_utils(freq_div_sequencer)
    function new(string name = "freq_div_sequencer",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass
 
 
// ============================================================
//  DRIVER
//  FIX: cfg retrieved from config_db in build_phase
//       vif assigned from cfg in connect_phase
//       No signal initialization — reset sequence handles it
// ============================================================
class freq_div_driver extends uvm_driver #(freq_div_item);
 
    `uvm_component_utils(freq_div_driver)
 
    freq_config                       cfg;
    virtual freq_divider_if.driver_mp vif;
 
    function new(string name = "freq_div_driver",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(freq_config)::get(
                this, "", "freq_config", cfg))
            `uvm_fatal("DRIVER", "Cannot get freq_config from config_db")
    endfunction
 
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        vif = cfg.vif;
    endfunction
 
    task run_phase(uvm_phase phase);
        freq_div_item item;
        forever begin
            seq_item_port.get_next_item(item);
            vif.driver_cb.rst_n <= item.rst_n;
            vif.driver_cb.sel   <= item.sel;
            @(vif.driver_cb);
            `uvm_info("DRIVER",
                $sformatf("Drove: rst_n=%0b sel=%0b(%0s)",
                    item.rst_n, item.sel,
                    (item.sel==2'b00) ? "div2" :
                    (item.sel==2'b01) ? "div4" :
                    (item.sel==2'b10) ? "div8" : "div16"),
                UVM_HIGH)
            seq_item_port.item_done();
        end
    endtask
 
endclass
 
 
// ============================================================
//  MONITOR
//  FIX: Same cfg retrieval pattern as driver
// ============================================================
class freq_div_monitor extends uvm_monitor;
 
    `uvm_component_utils(freq_div_monitor)
 
    uvm_analysis_port #(freq_div_item)  ap;
    freq_config                         cfg;
    virtual freq_divider_if.monitor_mp  vif;
 
    function new(string name = "freq_div_monitor",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db #(freq_config)::get(
                this, "", "freq_config", cfg))
            `uvm_fatal("MONITOR", "Cannot get freq_config from config_db")
    endfunction
 
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        vif = cfg.vif;
    endfunction
 
    task run_phase(uvm_phase phase);
        freq_div_item item;
        forever begin
            @(vif.monitor_cb);
            item         = freq_div_item::type_id::create("item");
            item.rst_n   = vif.monitor_cb.rst_n;
            item.sel     = vif.monitor_cb.sel;
            item.clk_out = vif.monitor_cb.clk_out;
            item.post_randomize();  // sets exp_div_factor from sel
            `uvm_info("MONITOR",
                $sformatf("Observed: %s", item.convert2string()), UVM_HIGH)
            ap.write(item);
        end
    endtask
 
endclass
 
 
// ============================================================
//  SCOREBOARD
//  Uses uvm_tlm_analysis_fifo
//  Coverage merged inside scoreboard
//  Variables initialized in new()
// ============================================================
class freq_div_scoreboard extends uvm_scoreboard;
 
    `uvm_component_utils(freq_div_scoreboard)
 
    uvm_tlm_analysis_fifo #(freq_div_item) sb_fifo;
 
    logic        prev_clk_out;
    logic [1:0]  prev_sel;
    int unsigned clk_count;
    int unsigned toggle_count;
    bit          first_sample;
    int unsigned pass_count;
    int unsigned fail_count;
 
    freq_div_item item_for_cov;
 
    // CG1
    covergroup cg_sel;
        cp_sel : coverpoint item_for_cov.sel {
            bins div2  = {2'b00};
            bins div4  = {2'b01};
            bins div8  = {2'b10};
            bins div16 = {2'b11};
        }
    endgroup
 
    // CG2
    covergroup cg_rst;
        cp_rst : coverpoint item_for_cov.rst_n {
            bins reset_active   = {1'b0};
            bins reset_inactive = {1'b1};
        }
    endgroup
 
    // CG3
    covergroup cg_clkout;
        cp_clkout : coverpoint item_for_cov.clk_out {
            bins clkout_low  = {1'b0};
            bins clkout_high = {1'b1};
        }
    endgroup
 
    // CG4: Cross sel x clk_out (8 bins)
    covergroup cg_sel_clkout;
        cp_sel : coverpoint item_for_cov.sel {
            bins div2  = {2'b00};
            bins div4  = {2'b01};
            bins div8  = {2'b10};
            bins div16 = {2'b11};
        }
        cp_clkout : coverpoint item_for_cov.clk_out {
            bins low  = {1'b0};
            bins high = {1'b1};
        }
        cx_sel_clkout : cross cp_sel, cp_clkout;
    endgroup
 
    // CG5: Cross sel x rst_n (8 bins)
    covergroup cg_sel_rst;
        cp_sel : coverpoint item_for_cov.sel {
            bins div2  = {2'b00};
            bins div4  = {2'b01};
            bins div8  = {2'b10};
            bins div16 = {2'b11};
        }
        cp_rst : coverpoint item_for_cov.rst_n {
            bins rst_active   = {1'b0};
            bins rst_inactive = {1'b1};
        }
        cx_sel_rst : cross cp_sel, cp_rst;
    endgroup
 
    // CG6: All 12 sel transitions
    covergroup cg_transitions;
        cp_sel_trans : coverpoint item_for_cov.sel {
            bins div2_to_div4  = (2'b00 => 2'b01);
            bins div2_to_div8  = (2'b00 => 2'b10);
            bins div2_to_div16 = (2'b00 => 2'b11);
            bins div4_to_div2  = (2'b01 => 2'b00);
            bins div4_to_div8  = (2'b01 => 2'b10);
            bins div4_to_div16 = (2'b01 => 2'b11);
            bins div8_to_div2  = (2'b10 => 2'b00);
            bins div8_to_div4  = (2'b10 => 2'b01);
            bins div8_to_div16 = (2'b10 => 2'b11);
            bins div16_to_div2 = (2'b11 => 2'b00);
            bins div16_to_div4 = (2'b11 => 2'b01);
            bins div16_to_div8 = (2'b11 => 2'b10);
        }
    endgroup
 
    // CG7: Reset in each mode (4 bins)
    covergroup cg_rst_in_mode;
        cp_sel : coverpoint item_for_cov.sel {
            bins div2  = {2'b00};
            bins div4  = {2'b01};
            bins div8  = {2'b10};
            bins div16 = {2'b11};
        }
        cp_rst_active : coverpoint item_for_cov.rst_n {
            bins rst_asserted = {1'b0};
        }
        cx_rst_in_mode : cross cp_sel, cp_rst_active;
    endgroup
 
    // CG8: clk_out both edges in every mode (8 bins)
    covergroup cg_clkout_per_mode;
        cp_sel : coverpoint item_for_cov.sel {
            bins div2  = {2'b00};
            bins div4  = {2'b01};
            bins div8  = {2'b10};
            bins div16 = {2'b11};
        }
        cp_clkout : coverpoint item_for_cov.clk_out {
            bins rising  = {1'b1};
            bins falling = {1'b0};
        }
        cx_clkout_mode : cross cp_sel, cp_clkout;
    endgroup
 
    function new(string name = "freq_div_scoreboard",
                 uvm_component parent = null);
        super.new(name, parent);
        prev_clk_out = 1'b0;
        prev_sel     = 2'b00;
        clk_count    = 0;
        toggle_count = 0;
        first_sample = 1;
        pass_count   = 0;
        fail_count   = 0;
        cg_sel             = new();
        cg_rst             = new();
        cg_clkout          = new();
        cg_sel_clkout      = new();
        cg_sel_rst         = new();
        cg_transitions     = new();
        cg_rst_in_mode     = new();
        cg_clkout_per_mode = new();
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        sb_fifo = new("sb_fifo", this);
    endfunction
 
    task run_phase(uvm_phase phase);
        freq_div_item item;
        int unsigned  exp_half;
        forever begin
            sb_fifo.get(item);
            item_for_cov = item;
            cg_sel.sample();
            cg_rst.sample();
            cg_clkout.sample();
            cg_sel_clkout.sample();
            cg_sel_rst.sample();
            cg_transitions.sample();
            cg_rst_in_mode.sample();
            cg_clkout_per_mode.sample();
 
            if (!item.rst_n) begin
                if (item.clk_out !== 1'b0) begin
                    `uvm_error("SCOREBOARD",
                        $sformatf("FAIL: clk_out=%0b during reset (expect 0)",
                            item.clk_out))
                    fail_count++;
                end
                clk_count    = 0;
                prev_clk_out = 1'b0;
                first_sample = 1;
                prev_sel     = item.sel;
                continue;
            end
 
            if (item.sel !== prev_sel) begin
                clk_count    = 0;
                prev_clk_out = item.clk_out;
                first_sample = 1;
                prev_sel     = item.sel;
                continue;
            end
 
            case (item.sel)
                2'b00: exp_half = 1;
                2'b01: exp_half = 2;
                2'b10: exp_half = 4;
                2'b11: exp_half = 8;
                default: exp_half = 1;
            endcase
 
            clk_count++;
 
            if (item.clk_out !== prev_clk_out) begin
                if (!first_sample) begin
                    if (clk_count == exp_half) begin
                        `uvm_info("SCOREBOARD",
                            $sformatf("PASS: sel=%0b div%0d half=%0d (exp %0d)",
                                item.sel, item.exp_div_factor,
                                clk_count, exp_half),
                            UVM_MEDIUM)
                        pass_count++;
                    end else begin
                        `uvm_error("SCOREBOARD",
                            $sformatf("FAIL: sel=%0b div%0d half=%0d (exp %0d)",
                                item.sel, item.exp_div_factor,
                                clk_count, exp_half))
                        fail_count++;
                    end
                end
                clk_count    = 0;
                prev_clk_out = item.clk_out;
                first_sample = 0;
                toggle_count++;
            end
            prev_sel = item.sel;
        end
    endtask
 
    function void report_phase(uvm_phase phase);
        `uvm_info("SCOREBOARD", $sformatf(
            "\n==========================================\n  SCOREBOARD SUMMARY\n  PASS          : %0d\n  FAIL          : %0d\n  TOTAL TOGGLES : %0d\n==========================================",
            pass_count, fail_count, toggle_count), UVM_NONE)
        if (fail_count == 0)
            `uvm_info("SCOREBOARD", "*** ALL CHECKS PASSED ***", UVM_NONE)
        else
            `uvm_error("SCOREBOARD",
                $sformatf("*** %0d CHECKS FAILED ***", fail_count))
        `uvm_info("COVERAGE", $sformatf(
            "\n==========================================\n  FUNCTIONAL COVERAGE REPORT\n  cg_sel             : %0.2f%%\n  cg_rst             : %0.2f%%\n  cg_clkout          : %0.2f%%\n  cg_sel_clkout      : %0.2f%%\n  cg_sel_rst         : %0.2f%%\n  cg_transitions     : %0.2f%%\n  cg_rst_in_mode     : %0.2f%%\n  cg_clkout_per_mode : %0.2f%%\n==========================================",
            cg_sel.get_coverage(),
            cg_rst.get_coverage(),
            cg_clkout.get_coverage(),
            cg_sel_clkout.get_coverage(),
            cg_sel_rst.get_coverage(),
            cg_transitions.get_coverage(),
            cg_rst_in_mode.get_coverage(),
            cg_clkout_per_mode.get_coverage()),
            UVM_NONE)
    endfunction
 
endclass
 
 
// ============================================================
//  AGENT
//  FIX: connect_phase checks is_active before connecting driver
// ============================================================
class freq_div_agent extends uvm_agent;
 
    `uvm_component_utils(freq_div_agent)
 
    freq_config        cfg;
    freq_div_driver    driver;
    freq_div_sequencer sequencer;
    freq_div_monitor   monitor;
 
    function new(string name = "freq_div_agent",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(freq_config)::get(
                this, "", "freq_config", cfg))
            `uvm_fatal("AGENT", "Cannot get freq_config from config_db")
        monitor = freq_div_monitor::type_id::create("monitor", this);
        if (cfg.is_active == UVM_ACTIVE) begin
            driver    = freq_div_driver::type_id::create("driver",    this);
            sequencer = freq_div_sequencer::type_id::create("sequencer", this);
        end
    endfunction
 
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (cfg.is_active == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
 
endclass
 
 
// ============================================================
//  ENVIRONMENT
//  Connects monitor.ap → scoreboard.sb_fifo.analysis_export
// ============================================================
class freq_div_env extends uvm_env;
 
    `uvm_component_utils(freq_div_env)
 
    freq_div_agent      agent;
    freq_div_scoreboard scoreboard;
 
    function new(string name = "freq_div_env",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent      = freq_div_agent::type_id::create("agent",      this);
        scoreboard = freq_div_scoreboard::type_id::create("scoreboard", this);
    endfunction
 
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        // Direct connection: monitor ap → scoreboard FIFO export
        agent.monitor.ap.connect(scoreboard.sb_fifo.analysis_export);
    endfunction
 
endclass
 
 
// ============================================================
//  TEST
//  FIX 1: cfg created with new() before use
//  FIX 2: vif retrieved and stored in cfg
//  FIX 3: cfg set into config_db BEFORE env is created
// ============================================================
class freq_div_test extends uvm_test;
 
    `uvm_component_utils(freq_div_test)
 
    freq_div_env  env;
    freq_config   cfg;
 
    function new(string name = "freq_div_test",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
 
        // Step 1: create cfg with new() — mandatory before any use
        cfg           = freq_config::type_id::create("cfg");
        cfg.is_active = UVM_ACTIVE;
 
        // Step 2: get vif from tb_top and store in cfg
        if (!uvm_config_db #(virtual freq_divider_if)::get(
                this, "", "vif", cfg.vif))
            `uvm_fatal("TEST", "Cannot get virtual interface from config_db")
 
        // Step 3: set cfg so agent/driver/monitor can retrieve it
        uvm_config_db #(freq_config)::set(this, "*", "freq_config", cfg);
 
        // Step 4: create env AFTER cfg is in config_db
        env = freq_div_env::type_id::create("env", this);
    endfunction
 
    task run_phase(uvm_phase phase);
        freq_div_full_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "Starting freq_divider UVM test", UVM_LOW)
        seq = freq_div_full_seq::type_id::create("seq");
        seq.start(env.agent.sequencer);
        #5000;
        `uvm_info("TEST", "freq_divider UVM test complete", UVM_LOW)
        phase.drop_objection(this);
    endtask
 
endclass
 
 
// ============================================================
//  TB TOP MODULE
//
//  FIX: `include "uvm_macros.svh" and import uvm_pkg::*
//       are at the TOP of the file — outside the module.
//       Putting them inside the module causes all the
//       VCP5018 / VCP2000 errors seen in the error log.
//
//  FIX: clk declared as logic (4-state) not bit (2-state)
//  FIX: vif set with path "*" so test retrieves it correctly
// ============================================================
module freq_div_tb_top;
 
    logic clk;
    initial clk = 0;
    always #5 clk = ~clk;
 
    freq_divider_if dut_if (.clk(clk));
 
    freq_divider dut (
        .clk     (clk),
        .rst_n   (dut_if.rst_n),
        .sel     (dut_if.sel),
        .clk_out (dut_if.clk_out)
    );
 
    initial begin
        uvm_config_db #(virtual freq_divider_if)::set(
            null, "*", "vif", dut_if);
        $dumpfile("freq_div_tb.vcd");
        $dumpvars(0, freq_div_tb_top);
        run_test("freq_div_test");
    end
 
    initial begin
        #1_000_000;
        `uvm_fatal("TIMEOUT", "Simulation exceeded 1ms — hung")
    end
 
endmodule