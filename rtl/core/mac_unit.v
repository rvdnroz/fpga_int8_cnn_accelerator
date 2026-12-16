`timescale 1ns/1ps
module mac_unit (
    input wire clk,
    input wire reset,
    input wire clear,
    input wire enable,
    input wire signed [7:0] activation,
    input wire signed [7:0] weight,
    input wire signed [31:0] bias,
    output reg signed [31:0] acc
);
    wire signed [15:0] product = activation * weight;
    wire signed [31:0] extended_product = {{16{product[15]}}, product};

    always @(posedge clk) begin
        if (reset)
            acc <= 32'sd0;
        else if (clear)
            acc <= bias;
        else if (enable)
            acc <= acc + extended_product;
    end
endmodule
