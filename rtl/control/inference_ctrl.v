`timescale 1ns/1ps
module inference_ctrl (
    input wire clk, reset, start,
    input wire in_valid,
    output wire in_ready,
    input wire signed [7:0] in_data,
    output wire busy,
    output reg done, error,
    output wire out_valid,
    input wire out_ready,
    output reg [319:0] logits,
    output wire [3:0] prediction,
    output reg [31:0] cycles
);
    `include "quant_params.vh"
    localparam LOAD=0, CONV1=1, POOL1=2, CONV2=3, POOL2=4, FC=5, RESULT=6;
    reg [2:0] phase;
    reg [9:0] pixels;
    reg launch;
    wire pooling = phase == POOL1 || phase == POOL2;
    wire second = phase == CONV2 || phase == POOL2;
    wire dense = phase == FC;
    assign busy = phase != LOAD;
    assign in_ready = !reset && !busy && pixels < 784;
    assign out_valid = phase == RESULT;
    wire input_fire = in_ready && in_valid;

    wire mac_done, pool_done, classified, mac_rd, pool_rd, bias_en;
    wire mac_valid, pool_valid;
    wire [3:0] bias_addr;
    wire [10:0] weight_addr;
    wire [9:0] act_addr, pool_index;
    wire [11:0] mac_index, pool_addr;
    wire signed [31:0] bias, acc;
    wire signed [7:0] activation, weight, pooled, relu_q;
    wire [11:0] weight_base = dense ? 324 : second ? 36 : 0;
    wire [4:0] bias_base = dense ? 12 : second ? 4 : 0;
    // Input and both pool outputs live in A. Convolution outputs live in B.
    wire write_en = !reset && (input_fire || (mac_valid && !dense) || pool_valid);
    wire [11:0] write_addr = !busy ? {2'b0,pixels} :
                             pooling ? {2'b0,pool_index} : mac_index;
    wire signed [7:0] write_data = !busy ? in_data : pooling ? pooled : relu_q;
    activation_mem ram(
        .clk(clk), .src(!busy || pooling), .rd_en(mac_rd || pool_rd),
        .wr_en(write_en), .rd_addr(pooling ? pool_addr : {2'b0,act_addr}),
        .wr_addr(write_addr), .wr_data(write_data), .rd_data(activation)
    );
    generate if (NUM_MAC == 1) begin: serial_compute
        weight_rom rom(
            .clk(clk), .rd_en(mac_rd), .bias_en(bias_en),
            .weight_addr(weight_base + weight_addr), .bias_addr(bias_base + bias_addr),
            .weight(weight), .bias(bias)
        );
        conv_engine compute(
            .clk(clk), .reset(reset), .start(launch && !pooling),
            .layer2(second), .dense(dense), .busy(), .done(mac_done),
            .bias_en(bias_en), .bias_addr(bias_addr), .bias(bias),
            .rd_en(mac_rd), .act_addr(act_addr), .weight_addr(weight_addr),
            .activation(activation), .weight(weight), .out_valid(mac_valid),
            .out_ready(1'b1), .out_addr(mac_index), .out_data(acc)
        );
    end else begin: parallel_compute
        wire raw_valid, raw_done;
        wire [11:0] raw_index;
        wire signed [31:0] raw_acc;
        parallel_engine #(.N(NUM_MAC)) compute(
            .clk(clk), .reset(reset), .start(launch && !pooling),
            .second(second), .dense(dense), .rd_en(mac_rd),
            .act_addr(act_addr), .activation(activation), .valid(raw_valid),
            .index(raw_index), .acc(raw_acc), .done(raw_done)
        );
        // Break the 8:1 mux -> requantize -> bank B critical path.
        if (NUM_MAC == 8) begin: writeback
            reg v, d;
            reg [11:0] addr;
            reg signed [31:0] value;
            always @(posedge clk) begin
                v <= !reset && raw_valid;
                d <= !reset && raw_done;
                addr <= raw_index;
                value <= raw_acc;
            end
            assign {mac_valid,mac_done,mac_index,acc} = {v,d,addr,value};
        end else begin: direct
            assign {mac_valid,mac_done,mac_index,acc} = {raw_valid,raw_done,raw_index,raw_acc};
        end
    end endgenerate
    requantize rq(
        .acc(acc), .multiplier(second ? M2 : M1), .shift(second ? S2 : S1),
        .q(), .relu_q(relu_q)
    );
    maxpool_engine pool(
        .clk(clk), .reset(reset), .start(launch && pooling), .layer2(second),
        .busy(), .done(pool_done), .rd_en(pool_rd), .rd_addr(pool_addr),
        .rd_data(activation), .out_valid(pool_valid), .out_ready(1'b1),
        .out_addr(pool_index), .out_data(pooled)
    );
    argmax classifier(
        .clk(clk), .reset(reset), .accept(dense && mac_valid),
        .index(mac_index[3:0]), .logit(acc), .prediction(prediction), .done(classified)
    );

    always @(posedge clk) begin
        done <= 0;
        error <= 0;
        launch <= 0;
        if (reset) begin
            phase <= LOAD;
            pixels <= 0;
            cycles <= 0;
        end else begin
            if (start && (busy || pixels != 784)) error <= 1;
            if (busy && !out_valid) cycles <= cycles + 1'b1;
            case (phase)
                LOAD: begin
                    if (input_fire) pixels <= pixels + 1'b1;
                    if (start && pixels == 784) begin
                        phase <= CONV1;
                        launch <= 1;
                        cycles <= 0;
                        pixels <= 0;
                    end
                end
                CONV1, POOL1, CONV2, POOL2: if (pooling ? pool_done : mac_done) begin
                    phase <= phase + 1'b1;
                    launch <= 1;
                end
                FC: begin
                    if (mac_valid) logits[mac_index[3:0]*32 +: 32] <= acc;
                    if (mac_done && classified) begin
                        phase <= RESULT;
                        done <= 1;
                    end
                end
                RESULT: if (out_ready) phase <= LOAD;
                default: begin
                    phase <= LOAD;
                    pixels <= 0;
                    error <= 1;
                end
            endcase
        end
    end
endmodule
