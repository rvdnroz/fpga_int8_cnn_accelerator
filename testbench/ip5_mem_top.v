`timescale 1ns/1ps
module ip5_mem_top(
 input clk, src, rd_en, wr_en, bias_en,
 input [11:0] rd_addr, wr_addr,
 input [4:0] bias_addr,
 input [7:0] wr_data,
 output [7:0] rd_data, weight,
 output [31:0] bias
);
 activation_mem ram(clk,src,rd_en,wr_en,rd_addr,wr_addr,wr_data,rd_data);
 weight_rom rom(clk,rd_en,bias_en,rd_addr,bias_addr,weight,bias);
endmodule
