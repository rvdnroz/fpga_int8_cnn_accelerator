`timescale 1ns/1ps
module uart_rx #(parameter DIV=234)(
 input wire clk, reset, rx,
 output reg [7:0] data,
 output reg valid, framing
);
 reg meta, line;
 reg [15:0] timer;
 reg [3:0] bit_no;
 always @(posedge clk) begin
    meta <= rx;
    line <= meta;
    valid <= 0;
    framing <= 0;
    if (reset) begin
        bit_no <= 0;
        timer <= 0;
    end else if (!bit_no) begin
        if (!line) begin
            timer <= DIV/2-1;
            bit_no <= 1;
        end
    end else if (timer != 0) timer <= timer-1'b1;
    else begin
        timer <= DIV-1;
        bit_no <= bit_no+1'b1;
        if (bit_no==1) begin
            if (line) bit_no <= 0;
        end else if (bit_no==10) begin
            valid <= line;
            framing <= !line;
            bit_no <= 0;
        end else data <= {line,data[7:1]};
    end
 end
endmodule

module uart_tx #(parameter DIV=234)(
 input wire clk, reset, valid,
 input wire [7:0] data,
 output wire ready, tx
);
 reg [9:0] bits;
 reg [3:0] left;
 reg [15:0] timer;
 assign ready = left==0;
 assign tx = bits[0];
 always @(posedge clk) begin
    if (reset) begin
        bits <= 10'h3ff;
        left <= 0;
    end else if (ready) begin
        if (valid) begin
            bits <= {1'b1,data,1'b0};
            left <= 10;
            timer <= DIV-1;
        end
    end else if (timer!=0) timer <= timer-1'b1;
    else begin
        bits <= {1'b1,bits[9:1]};
        left <= left-1'b1;
        timer <= DIV-1;
    end
 end
endmodule
