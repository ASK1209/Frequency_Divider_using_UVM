# Frequency Divider Verification using SystemVerilog UVM

## Project Overview

This project implements a **SystemVerilog UVM-based verification environment** for a configurable **Frequency Divider RTL design**.

The DUT divides the input clock based on a 2-bit select signal:

| `sel` | Division Mode |
|------:|---------------|
| `2'b00` | Divide by 2 |
| `2'b01` | Divide by 4 |
| `2'b10` | Divide by 8 |
| `2'b11` | Divide by 16 |

The verification environment is developed using **SystemVerilog**, **UVM**, **SVA assertions**, functional coverage, scoreboard-based checking, and constrained-random stimulus generation.

Project link: https://www.edaplayground.com/x/L7jv

---

## Features

- UVM-based reusable verification environment
- Interface with driver and monitor clocking blocks
- Modport-based driver and monitor access
- UVM sequence item with randomized stimulus
- Reset sequence
- Directed sequence for all division modes
- Random sequence for constrained-random verification
- UVM driver, monitor, sequencer, agent, environment, test, and scoreboard
- Functional coverage collection
- Assertion-based protocol and output checks
- Scoreboard-based frequency division checking
- Waveform dump support for debug

---

## DUT Functionality

The frequency divider takes an input clock and generates a divided output clock based on the `sel` input.

### DUT Signals

| Signal | Direction | Width | Description |
|--------|-----------|-------|-------------|
| `clk` | Input | 1-bit | Input clock |
| `rst_n` | Input | 1-bit | Active-low reset |
| `sel` | Input | 2-bit | Selects division factor |
| `clk_out` | Output | 1-bit | Divided output clock |

---

## Verification Architecture

```text
+------------------------------------------------------+
|                    UVM Test                          |
|                                                      |
|  +-------------------+                               |
|  |   Full Sequence   |                               |
|  |-------------------|                               |
|  | Reset Sequence    |                               |
|  | Directed Sequence |                               |
|  | Random Sequence   |                               |
|  +---------+---------+                               |
|            |                                         |
|            v                                         |
|  +-------------------+                               |
|  |    Sequencer      |                               |
|  +---------+---------+                               |
|            |                                         |
|            v                                         |
|  +-------------------+         +-------------------+ |
|  |      Driver       |         |      Monitor      | |
|  +---------+---------+         +---------+---------+ |
|            |                             |           |
|            v                             v           |
|  +-------------------+         +-------------------+ |
|  |    Interface      |         |    Scoreboard     | |
|  +---------+---------+         +-------------------+ |
|            |                                         |
|            v                                         |
|  +-------------------+                               |
|  |       DUT         |                               |
|  | Frequency Divider |                               |
|  +-------------------+                               |
+------------------------------------------------------+
```

---

## UVM Testbench Components

### 1. Interface

The interface contains:

- DUT signals
- Driver clocking block
- Monitor clocking block
- Driver modport
- Monitor modport
- SVA assertions

The driver clocking block drives only DUT inputs:

```systemverilog
clocking driver_cb @(posedge clk);
    default input #1ns output #1ns;
    output rst_n;
    output sel;
endclocking
```

The monitor clocking block observes DUT inputs and output:

```systemverilog
clocking monitor_cb @(posedge clk);
    default input #1ns;
    input rst_n;
    input sel;
    input clk_out;
endclocking
```

---

### 2. Sequence Item

The transaction class contains randomized stimulus fields:

```systemverilog
rand logic       rst_n;
rand logic [1:0] sel;
logic            clk_out;
```

It also includes constraints for reset and select signal generation.

---

### 3. Sequences

The project includes three main sequences:

#### Reset Sequence

Applies reset for multiple clock cycles and then releases reset.

#### Directed Sequence

Checks all supported division modes:

- Divide by 2
- Divide by 4
- Divide by 8
- Divide by 16

#### Random Sequence

Generates constrained-random values for `rst_n` and `sel`.

#### Full Sequence

Runs all sequences in order:

```text
Reset Sequence -> Directed Sequence -> Random Sequence
```

---

### 4. Driver

The driver receives transactions from the sequencer and drives DUT inputs through the virtual interface.

```systemverilog
vif.driver_cb.rst_n <= item.rst_n;
vif.driver_cb.sel   <= item.sel;
```

---

### 5. Monitor

The monitor samples DUT signals through the monitor clocking block and sends observed transactions to the scoreboard using an analysis port.

```systemverilog
item.rst_n   = vif.monitor_cb.rst_n;
item.sel     = vif.monitor_cb.sel;
item.clk_out = vif.monitor_cb.clk_out;
```

---

### 6. Scoreboard

The scoreboard checks whether `clk_out` toggles according to the expected division factor.

Expected half-period values:

| Mode | Expected Half Period |
|------|----------------------|
| Divide by 2 | 1 clock cycle |
| Divide by 4 | 2 clock cycles |
| Divide by 8 | 4 clock cycles |
| Divide by 16 | 8 clock cycles |

The scoreboard also tracks:

- Pass count
- Fail count
- Toggle count
- Functional coverage

---

### 7. Functional Coverage

The scoreboard includes coverage for:

- All division modes
- Reset active/inactive states
- `clk_out` low/high values
- Cross coverage between `sel` and `clk_out`
- Cross coverage between `sel` and `rst_n`
- Select signal transitions
- Reset applied in each division mode
- Clock output activity per mode

---

### 8. Assertions

The interface includes SVA checks such as:

- `clk_out` should be low during reset
- `clk_out` should not be X/Z after reset
- `clk_out` should toggle within the expected cycle range for each division mode
- `clk_out` should be zero immediately after reset release

Example:

```systemverilog
property rst_clkout_low;
    @(posedge clk)
    !rst_n |-> (clk_out == 1'b0);
endproperty
```

---

## Simulation Flow

```text
1. Compile RTL and testbench
2. Start UVM test
3. Apply reset sequence
4. Run directed tests for div2, div4, div8, and div16
5. Run constrained-random tests
6. Monitor DUT output
7. Scoreboard checks expected frequency division
8. Functional coverage is reported
9. Simulation ends after test completion
```

---

## How to Run

### Option 1: Run on EDA Playground

Open the project here:

https://www.edaplayground.com/x/L7jv

Recommended settings:

| Setting | Value |
|---------|-------|
| Language | SystemVerilog/Verilog |
| Library | UVM 1.2 |
| Simulator | Aldec Riviera Pro / Questa / Xcelium / VCS |
| Top Module | `freq_div_tb_top` |

Click **Run** to compile and simulate the project.

---

### Option 2: Run Locally

If running locally, use any simulator that supports SystemVerilog and UVM.

Example simulator command format:

```bash
vlog design.sv testbench.sv
vsim freq_div_tb_top
run -all
```

For commercial simulators, commands may differ depending on the tool.

---

## Expected Output

At the end of simulation, the scoreboard prints a summary similar to:

```text
==========================================
  SCOREBOARD SUMMARY
  PASS : <number_of_passes>
  FAIL : <number_of_fails>
  TOGGLES OBSERVED: <toggle_count>
==========================================
```

If all checks pass:

```text
*** ALL CHECKS PASSED ***
```

Coverage summary is also printed:

```text
==========================================
  FUNCTIONAL COVERAGE REPORT
  cg_sel             : xx.xx%
  cg_rst             : xx.xx%
  cg_clkout          : xx.xx%
  cg_sel_clkout      : xx.xx%
  cg_sel_rst         : xx.xx%
  cg_transitions     : xx.xx%
  cg_rst_in_mode     : xx.xx%
  cg_clkout_per_mode : xx.xx%
==========================================
```

---

## Repository Structure

Suggested GitHub repository structure:

```text
frequency-divider-uvm-verification/
│
├── rtl/
│   └── freq_divider.sv
│
├── tb/
│   ├── freq_divider_if.sv
│   ├── freq_div_item.sv
│   ├── freq_div_sequences.sv
│   ├── freq_div_driver.sv
│   ├── freq_div_monitor.sv
│   ├── freq_div_scoreboard.sv
│   ├── freq_div_agent.sv
│   ├── freq_div_env.sv
│   ├── freq_div_test.sv
│   └── freq_div_tb_top.sv
│
├── sim/
│   └── run.do
│
├── README.md
└── LICENSE
```

If you keep everything in a single EDA Playground file, you can use this simpler structure:

```text
frequency-divider-uvm-verification/
│
├── design.sv
├── testbench.sv
├── README.md
└── LICENSE
```

---

## Key Concepts Demonstrated

This project demonstrates:

- UVM testbench architecture
- Sequence and sequence item creation
- Driver-sequencer communication
- Monitor-analysis port communication
- Scoreboard checking
- Functional coverage
- Assertion-based verification
- Clocking blocks and modports
- Virtual interface usage
- Directed and constrained-random testing
- Frequency divider verification strategy

---

## Learning Outcomes

After completing this project, you will understand how to:

- Build a UVM environment from scratch
- Connect UVM components using TLM ports
- Drive DUT inputs using a UVM driver
- Monitor DUT outputs using a UVM monitor
- Check DUT behavior using a scoreboard
- Add functional coverage to a UVM environment
- Write basic SVA assertions inside an interface
- Verify clock divider behavior using directed and random stimulus

---

## Tools Used

- SystemVerilog
- UVM
- SVA
- EDA Playground
- EPWave / waveform viewer
- Aldec Riviera Pro / Questa / Xcelium / VCS compatible simulation flow

---

## Future Enhancements

Possible improvements:

- Add separate package files for better code organization
- Add configuration class for virtual interface and active/passive control
- Add multiple tests for reset, random, directed, and corner cases
- Add more accurate duty-cycle checking
- Add code coverage collection
- Add regression script
- Add waveform screenshots
- Add GitHub Actions simulation flow if using an open-source simulator
- Add detailed test plan document

---

## Author

**Ahalya S Kumar**

Aspiring Design Verification Engineer  
Skills: SystemVerilog, UVM, SVA, Functional Coverage, RTL Verification

---

## License

This project is open-source and available under the MIT License.
