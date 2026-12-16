`timescale 1ns/1ps
module requantize (
    input wire signed [31:0] acc,
    input wire signed [31:0] multiplier,
    input wire [5:0] shift,
    output wire signed [7:0] q,
    output wire signed [7:0] relu_q
);
    wire signed [63:0] product = acc * multiplier;
    wire [63:0] magnitude = product[63] ? -product : product;
    // Half a step is zero when shift is zero.
    wire [63:0] half_step = (64'd1 << shift) >> 1;
    wire [63:0] rounded = (magnitude + half_step) >> shift;
    wire signed [7:0] limited = rounded > 64'd127 ? 8'sd127 : rounded[7:0];
    assign q = product[63] ? -limited : limited;
    assign relu_q = product[63] ? 8'sd0 : limited;
endmodule
