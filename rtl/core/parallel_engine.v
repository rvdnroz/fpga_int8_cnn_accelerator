`timescale 1ns/1ps
// Each ROM word supplies one weight per output channel. A single activation
// is broadcast. Serialize the completed group through the shared write port.
module parallel_engine #(parameter N=4)(
    input wire clk, reset, start, second, dense,
    output wire rd_en,
    output wire [9:0] act_addr,
    input wire signed [7:0] activation,
    output wire valid,
    output reg [11:0] index,
    output wire signed [31:0] acc,
    output reg done
);
    localparam IDLE=0, BIAS=1, READ=2, DRAIN=3, SEND=4;
    localparam FC_BASE=9+36*(8/N);
    localparam GROUPS=1+8/N+(10+N-1)/N;
    localparam WORDS=FC_BASE+200*((10+N-1)/N);
    reg [8*N-1:0] weights [0:WORDS-1];
    reg [32*N-1:0] biases [0:GROUPS-1];
    reg [8*N-1:0] w;
    reg [32*N-1:0] b;
    initial begin
        $readmemh("parallel_w.mem",weights);
        $readmemh("parallel_b.mem",biases);
    end
    reg [2:0] state, group_id, lane;
    reg [9:0] base, offset, weight_base;
    reg [7:0] tap;
    reg [4:0] x;
    reg [1:0] kx, ky;
    reg [11:0] pixel;
    wire [7:0] last_tap = dense ? 199 : second ? 35 : 8;
    wire [9:0] plane = dense ? 1 : second ? 121 : 676;
    wire [3:0] channels = dense ? 10 : second ? 8 : 4;
    wire last_group = group_id == (dense ? GROUPS-1 : second ? 8/N : 0);
    wire last_lane = lane == N-1 || (last_group && lane == (channels-1)%N);
    assign rd_en = state == READ;
    assign act_addr = dense ? {2'b0,tap} : base + offset;
    assign valid = state == SEND;
    always @(posedge clk) begin
        if (rd_en) w <= weights[weight_base+tap];
        if (state==BIAS) b <= biases[group_id];
    end
    wire [32*N-1:0] sums;
    genvar g;
    generate for (g=0;g<N;g=g+1) begin: lanes
        mac_unit mac(.clk(clk),.reset(reset),.clear(rd_en && tap==0),
            .enable((rd_en && tap!=0) || state==DRAIN),
            .activation(activation),.weight(w[8*g+:8]),.bias(b[32*g+:32]),
            .acc(sums[32*g+:32]));
    end endgenerate
    assign acc = sums[32*lane+:32];

    always @(posedge clk) begin
        done <= 0;
        if (reset) state <= IDLE;
        else case (state)
            IDLE: if (start) begin
                group_id <= dense ? 1+8/N : second ? 1 : 0;
                weight_base <= dense ? FC_BASE : second ? 9 : 0;
                pixel <= 0;
                base <= 0;
                x <= 0;
                index <= 0;
                state <= BIAS;
            end
            BIAS: begin
                lane <= 0;
                offset <= 0;
                kx <= 0;
                ky <= 0;
                tap <= 0;
                state <= READ;
            end
            READ: begin
                tap <= tap+1'b1;
                if (tap==last_tap) state <= DRAIN;
                else if (kx!=2) begin
                    kx <= kx+1'b1;
                    offset <= offset+1'b1;
                end else begin
                    kx <= 0;
                    // Conv2 next plane starts 169 - (2*13+2) bytes later.
                    if (ky==2) begin
                        ky <= 0;
                        offset <= offset+141;
                    end else begin
                        ky <= ky+1'b1;
                        offset <= offset+(second ? 11 : 26);
                    end
                end
            end
            DRAIN: state <= SEND;
            SEND: if (!last_lane) begin
                lane <= lane+1'b1;
                index <= index+plane;
            end else if (pixel==plane-1) begin
                if (last_group) begin
                    state <= IDLE;
                    done <= 1;
                end else begin
                    group_id <= group_id+1'b1;
                    weight_base <= weight_base+(dense ? 200 : 36);
                    index <= index+1'b1;
                    pixel <= 0;
                    x <= 0;
                    base <= 0;
                    state <= BIAS;
                end
            end else begin
                pixel <= pixel+1'b1;
                index <= pixel+1'b1+((second && group_id==2) ? 484 : 0);
                if (x==(second ? 10 : 25)) begin
                    x <= 0;
                    base <= base+3;
                end else begin
                    x <= x+1'b1;
                    base <= base+1'b1;
                end
                state <= BIAS;
            end
            default: state <= IDLE;
        endcase
    end
endmodule
