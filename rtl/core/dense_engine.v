`timescale 1ns/1ps
// Flatten 8x5x5 CHW. Weights advance continuously in [class][input] order.
module dense_engine (
    input wire clk, init, advance,
    output reg [7:0] feature_addr,
    output reg [10:0] weight_addr
);
    always @(posedge clk) begin
        if (init) begin
            feature_addr <= 0;
            weight_addr <= 0;
        end else if (advance) begin
            feature_addr <= feature_addr == 199 ? 0 : feature_addr + 1'b1;
            weight_addr <= weight_addr + 1'b1;
        end
    end
endmodule
