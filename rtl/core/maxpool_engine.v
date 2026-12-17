`timescale 1ns/1ps
// CHW input, synchronous reads. Only complete 2x2 windows are requested.
module maxpool_engine (
    input wire clk, reset, start, layer2,
    output wire busy,
    output reg done,
    output wire rd_en,
    output wire [11:0] rd_addr,
    input wire signed [7:0] rd_data,
    output wire out_valid,
    input wire out_ready,
    output reg [9:0] out_addr,
    output reg signed [7:0] out_data
);
    localparam IDLE=0, READ=1, DRAIN=2, SEND=3;
    reg [1:0] state, tap;
    reg second;
    reg [11:0] base;
    reg [3:0] x, y;
    wire [3:0] last = second ? 4 : 12;
    wire [4:0] width_in = second ? 11 : 26;
    assign busy = state != IDLE;
    assign rd_en = state == READ;
    assign rd_addr = base + (tap[1] ? width_in : 0) + tap[0];
    assign out_valid = state == SEND;

    always @(posedge clk) begin
        done <= 0;
        if (reset)
            state <= IDLE;
        else case (state)
            IDLE: if (start) begin
                second <= layer2;
                base <= 0;
                x <= 0;
                y <= 0;
                tap <= 0;
                out_addr <= 0;
                state <= READ;
            end
            READ: begin
                if (tap == 1 || (tap != 0 && rd_data > out_data))
                    out_data <= rd_data;
                if (tap == 3) state <= DRAIN;
                tap <= tap + 1'b1;
            end
            DRAIN: begin
                if (rd_data > out_data) out_data <= rd_data;
                state <= SEND;
            end
            SEND: if (out_ready) begin
                if (out_addr == (second ? 199 : 675)) begin
                    done <= 1;
                    state <= IDLE;
                end else begin
                    out_addr <= out_addr + 1'b1;
                    state <= READ;
                    if (x != last) begin
                        x <= x + 1'b1;
                        base <= base + 2;
                    end else begin
                        x <= 0;
                        y <= y == last ? 0 : y + 1'b1;
                        // Skip the unused column and final row of each 11x11 plane.
                        base <= base + (second ? (y == last ? 25 : 14) : 28);
                    end
                end
            end
            default: state <= IDLE;
        endcase
    end
endmodule
