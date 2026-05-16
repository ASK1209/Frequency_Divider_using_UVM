// Code your design here
// ============================================================
//  Frequency Divider
//
//  Divides input clock by a factor selected by sel[1:0]:
//    sel = 2'b00  ->  clk_out = clk / 2
//    sel = 2'b01  ->  clk_out = clk / 4
//    sel = 2'b10  ->  clk_out = clk / 8
//    sel = 2'b11  ->  clk_out = clk / 16
//
//  Reset : Active-low asynchronous (rst_n)
//  When rst_n=0 : counter=0, clk_out=0
// ============================================================
module freq_divider (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [1:0] sel,      // division factor select
    output reg        clk_out   // divided clock output
);

    reg [3:0] counter;          // 4-bit counter (max divide by 16 needs 4 bits)

    // ── Half-period thresholds for each division factor ───
    // clk_out toggles when counter reaches half the period
    //   div2  -> toggle every 1 clk  (counter reaches 1)
    //   div4  -> toggle every 2 clks (counter reaches 2)
    //   div8  -> toggle every 4 clks (counter reaches 4)
    //   div16 -> toggle every 8 clks (counter reaches 8)
    reg [3:0] half_period;

    always @(*) begin
        case (sel)
            2'b00 : half_period = 4'd1;
            2'b01 : half_period = 4'd2;
            2'b10 : half_period = 4'd4;
            2'b11 : half_period = 4'd8;
            default: half_period = 4'd1;
        endcase
    end

    // ── Counter and output toggle logic ───────────────────
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 4'd0;
            clk_out <= 1'b0;
        end
        else begin
            if (counter == half_period - 1) begin
                counter <= 4'd0;
                clk_out <= ~clk_out;   // toggle output at half period
            end
            else begin
                counter <= counter + 1;
            end
        end
    end

endmodule