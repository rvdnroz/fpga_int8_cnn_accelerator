`timescale 1ns/1ps
// src selects the read bank. Writes always target the opposite bank.
module activation_mem (
    input wire clk, src, rd_en, wr_en,
    input wire [11:0] rd_addr, wr_addr,
    input wire signed [7:0] wr_data,
    output wire signed [7:0] rd_data
);
    reg signed [7:0] bank_a [0:2703];
    reg signed [7:0] bank_b [0:2703];
    reg signed [7:0] qa, qb;
    reg response_bank;
    always @(posedge clk) begin
        if (rd_en) response_bank <= src;
        if (rd_en && !src) qa <= bank_a[rd_addr];
        if (rd_en && src) qb <= bank_b[rd_addr];
        if (wr_en && src) bank_a[wr_addr] <= wr_data;
        if (wr_en && !src) bank_b[wr_addr] <= wr_data;
    end
    assign rd_data = response_bank ? qb : qa;
endmodule
