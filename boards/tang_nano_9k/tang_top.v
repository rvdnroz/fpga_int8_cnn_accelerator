`timescale 1ns/1ps
module tang_top #(parameter DIV=234, GAP=270000)(
 input wire clk, reset_n, rx,
 output wire tx
);
 `include "model_id.vh"
 reg [3:0] sync_reset=0;
 always @(posedge clk) sync_reset <= {sync_reset[2:0],reset_n};
 wire reset = !sync_reset[3];
 wire [7:0] data;
 wire received, framing, ready;
 uart_rx #(DIV) receiver(clk,reset,rx,data,received,framing);

 function [15:0] crc_step;
    input [15:0] old;
    input [7:0] octet;
    integer i;
    reg [15:0] c;
    begin
        c=old^{octet,8'b0};
        for (i=0;i<8;i=i+1)
            c=c[15] ? (c<<1)^16'h1021 : c<<1;
        crc_step=c;
    end
 endfunction

 localparam MAGIC=0, MAGIC2=1, HEADER=2, BODY=3, LOW=4, HIGH=5,
            RUN=6, SEND=7, FINISH=8;
 reg [3:0] state;
 reg [9:0] count;
 reg [18:0] gap;
 reg [15:0] crc, seq;
 reg [7:0] version, command, length_lo, crc_lo;
 reg [5:0] length;
 reg [7:0] response;
 reg [359:0] payload;
 reg start, abort_frame;
 wire result_valid, core_ready, core_error;
 wire [319:0] logits;
 wire [31:0] cycles;
 wire [3:0] prediction;
 inference_ctrl core(
    .clk(clk),.reset(reset || abort_frame),.start(start),
    .in_valid(state==BODY && received),.in_ready(core_ready),.in_data(data),
    .busy(),.done(),.error(core_error),.out_valid(result_valid),.out_ready(state==RUN),
    .logits(logits),.prediction(prediction),.cycles(cycles)
 );

 reg [7:0] octet;
 always @* begin
    case(count)
        0: octet=8'ha5;
        1: octet=8'h5a;
        2: octet=1;
        3: octet=response;
        4: octet=seq[7:0];
        5: octet=seq[15:8];
        6: octet={2'b0,length};
        7: octet=0;
        default: begin
            if (count==length+8) octet=crc[7:0];
            else if (count==length+9) octet=crc[15:8];
            else octet=payload[7:0];
        end
    endcase
 end
 uart_tx #(DIV) transmitter(clk,reset,state==SEND,octet,ready,tx);

 task reply;
    input [7:0] cmd;
    input [5:0] size;
    input [359:0] body;
    begin
        state <= SEND;
        count <= 0;
        crc <= 16'hffff;
        response <= cmd;
        length <= size;
        payload <= body;
        abort_frame <= cmd==8'hff;
    end
 endtask

 // Stop-and-wait. Invalid partial payloads are discarded by resetting the core.
 always @(posedge clk) begin
    start <= 0;
    abort_frame <= 0;
    if (reset) begin
        state <= MAGIC;
        gap <= 0;
        seq <= 0;
    end else if (state==RUN) begin
        if (result_valid) reply(8'h82,45,{cycles,logits,4'b0,prediction});
        else if (core_error) reply(8'hff,1,5);
    end else if (state==SEND) begin
        if (ready) begin
            if (count>=2 && count<length+8) crc <= crc_step(crc,octet);
            if (count>=8) payload <= payload>>8;
            count <= count+1'b1;
            if (count==length+9) state <= FINISH;
        end
    end else if (state==FINISH) begin
        if (ready) state <= MAGIC;
    end else if (received) begin
        gap <= 0;
        case(state)
            MAGIC: if (data==8'ha5) begin
                state <= MAGIC2;
                seq <= 0;
            end
            MAGIC2: if (data==8'h5a) begin
                state <= HEADER;
                crc <= 16'hffff;
                count <= 0;
            end else if (data!=8'ha5) state <= MAGIC;
            HEADER: begin
                crc <= crc_step(crc,data);
                count <= count+1'b1;
                case(count)
                    0: version <= data;
                    1: command <= data;
                    2: seq[7:0] <= data;
                    3: seq[15:8] <= data;
                    4: length_lo <= data;
                    5: begin
                        count <= 0;
                        if (version!=1 || (command!=1 && command!=2)) reply(8'hff,1,1);
                        else if ({data,length_lo}!=(command==1 ? 0 : 784)) reply(8'hff,1,2);
                        else state <= command==1 ? LOW : BODY;
                    end
                endcase
            end
            BODY: begin
                crc <= crc_step(crc,data);
                count <= count+1'b1;
                if (!core_ready) reply(8'hff,1,5);
                else if (count==783) state <= LOW;
            end
            LOW: begin
                crc_lo <= data;
                state <= HIGH;
            end
            HIGH: begin
                if ({data,crc_lo}!=crc) reply(8'hff,1,3);
                else if (command==1) reply(8'h81,4,MODEL_ID);
                else begin
                    start <= 1;
                    state <= RUN;
                end
            end
            default: state <= MAGIC;
        endcase
    end else if (state!=MAGIC) begin
        if (framing || gap==GAP-1) begin
            gap <= 0;
            if (state==MAGIC2) state <= MAGIC;
            else reply(8'hff,1,4);
        end else gap <= gap+1'b1;
    end
 end
endmodule
