`timescale 1ns/1ps
// TinyCNN shared convolution/Dense MAC. All addresses are layer-relative.
// Bias and operand memories return data one clock after a request.
module conv_engine (
    input wire clk, reset, start, layer2, dense,
    output wire busy,
    output reg done,
    output wire bias_en,
    output reg [3:0] bias_addr,
    input wire signed [31:0] bias,
    output wire rd_en,
    output wire [9:0] act_addr,
    output wire [10:0] weight_addr,
    input wire signed [7:0] activation, weight,
    output wire out_valid,
    input wire out_ready,
    output reg [11:0] out_addr,
    output wire signed [31:0] out_data
);
    localparam IDLE=0, BIAS=1, READ=2, DRAIN=3, SEND=4;
    reg [2:0] state;
    reg second, fc;
    wire [7:0] feature_addr;
    wire [10:0] fc_weight;
    dense_engine addresses(
        .clk(clk), .init(state == IDLE && start && dense),
        .advance(fc && rd_en), .feature_addr(feature_addr), .weight_addr(fc_weight)
    );
    reg [4:0] x, y;
    reg [1:0] channel, ky, kx;
    wire [4:0] last_xy = second ? 10 : 25;
    wire [4:0] width_in = second ? 13 : 28;
    wire first = fc ? feature_addr == 0 : channel == 0 && ky == 0 && kx == 0;
    wire last = fc ? feature_addr == 199 : (!second || channel == 3) && ky == 2 && kx == 2;

    assign busy = state != IDLE;
    assign bias_en = state == BIAS;
    assign rd_en = state == READ;
    assign act_addr = fc ? {2'b0,feature_addr} : channel * 10'd169 + (y + ky) * width_in + x + kx;
    assign weight_addr = fc ? fc_weight : (bias_addr * (second ? 9'd4 : 9'd1) + channel)
                         * 9'd9 + ky * 3 + kx;
    assign out_valid = state == SEND;

    // First request loads bias. DRAIN consumes the final read response.
    mac_unit mac (
        .clk(clk), .reset(reset), .clear(rd_en && first),
        .enable((rd_en && !first) || state == DRAIN),
        .activation(activation), .weight(weight), .bias(bias), .acc(out_data)
    );

    always @(posedge clk) begin
        done <= 0;
        if (reset) begin
            state <= IDLE;
        end else case (state)
            IDLE: if (start) begin
                second <= layer2;
                fc <= dense;
                bias_addr <= 0;
                out_addr <= 0;
                x <= 0;
                y <= 0;
                state <= BIAS;
            end
            BIAS: begin
                channel <= 0;
                ky <= 0;
                kx <= 0;
                state <= READ;
            end
            READ: begin
                if (last)
                    state <= DRAIN;
                else if (!fc && kx != 2)
                    kx <= kx + 1'b1;
                else if (!fc) begin
                    kx <= 0;
                    if (ky != 2)
                        ky <= ky + 1'b1;
                    else begin
                        ky <= 0;
                        channel <= channel + 1'b1;
                    end
                end
            end
            DRAIN: state <= SEND;
            SEND: if (out_ready) begin
                if (fc ? bias_addr == 9 :
                    (x == last_xy && y == last_xy && bias_addr == (second ? 7 : 3))) begin
                    done <= 1;
                    state <= IDLE;
                end else begin
                    state <= BIAS;
                    out_addr <= out_addr + 1'b1;
                    if (fc)
                        bias_addr <= bias_addr + 1'b1;
                    else if (x != last_xy)
                        x <= x + 1'b1;
                    else begin
                        x <= 0;
                        if (y != last_xy)
                            y <= y + 1'b1;
                        else begin
                            y <= 0;
                            bias_addr <= bias_addr + 1'b1;
                        end
                    end
                end
            end
            default: state <= IDLE;
        endcase
    end
endmodule
