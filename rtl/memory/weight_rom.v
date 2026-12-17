`timescale 1ns/1ps
// Global offsets for conv1, conv2, fc: weights 0/36/324, biases 0/4/12.
module weight_rom #(
    parameter WEIGHTS = "weights.mem",
    parameter BIASES = "biases.mem"
)(
    input wire clk, rd_en, bias_en,
    input wire [11:0] weight_addr,
    input wire [4:0] bias_addr,
    output reg signed [7:0] weight,
    output reg signed [31:0] bias
);
    reg signed [7:0] weights [0:2323];
    reg signed [31:0] biases [0:21];
    initial begin
        $readmemh(WEIGHTS, weights);
        $readmemh(BIASES, biases);
    end
    always @(posedge clk) begin
        if (rd_en) weight <= weights[weight_addr];
        if (bias_en) bias <= biases[bias_addr];
    end
endmodule
