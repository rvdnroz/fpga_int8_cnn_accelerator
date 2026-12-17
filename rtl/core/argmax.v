`timescale 1ns/1ps
// Accept logits in ascending index order. Index zero begins a new frame.
module argmax (
    input wire clk, reset, accept,
    input wire [3:0] index,
    input wire signed [31:0] logit,
    output reg [3:0] prediction,
    output reg done
);
    reg signed [31:0] best;
    always @(posedge clk) begin
        if (reset) begin
            done <= 0;
            prediction <= 0;
            best <= 0;
        end else begin
            done <= accept && index == 9;
            if (accept && (index == 0 || logit > best)) begin
                best <= logit;
                prediction <= index;
            end
        end
    end
endmodule
