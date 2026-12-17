`timescale 1ns/1ps
module ip4_tb;
    reg clk=0, reset=1, start=0, layer2=0, ready=0;
    always #5 clk = ~clk;
    wire busy, done, be, rd, valid;
    wire [3:0] ba;
    wire [9:0] aa;
    wire [10:0] wa;
    wire [11:0] addr;
    wire signed [31:0] data;
    reg signed [7:0] a, w, acts[0:783], weights[0:287];
    reg signed [31:0] b, biases[0:7], expected[0:2703];
    integer fd, ai, wi, count, reads, cycles, total, taps, plane, loads;
    conv_engine dut(clk,reset,start,layer2,1'b0,busy,done,be,ba,b,rd,aa,wa,a,w,
                    valid,ready,addr,data);
    always @(posedge clk) begin
        a <= rd ? acts[aa] : 8'bx;
        w <= rd ? weights[wa] : 8'bx;
        b <= be ? biases[ba] : 32'bx;
    end

    task fail;
        begin
            $display("FAIL cycle=%d output=%d reads=%d aa=%d wa=%d got=%d expected=%d",
                     cycles,count,reads,aa,wa,data,expected[count]);
            $finish;
        end
    endtask

    task run_layer;
        input mode;
        begin
            total = mode ? 968 : 2704;
            taps = mode ? 36 : 9;
            plane = mode ? 121 : 676;
            count=0; reads=0; cycles=0; loads=0;
            layer2=mode; start=1;
            @(negedge clk);
            layer2=!mode;
            while (done !== 1) begin
                cycles=cycles+1;
                if (cycles>50000 || busy!==1) fail;
                start=(cycles==6);
                ready=(cycles%7 >= 2);
                if (be) begin
                    if (ba !== count/plane || loads!=count) fail;
                    loads=loads+1;
                end
                if (rd) begin
                    if ($fscanf(fd,"%d %d",ai,wi)!=2) fail;
                    if (aa!==ai || wa!==wi || reads/taps!=count) fail;
                    reads=reads+1;
                end
                if (valid) begin
                    if (addr!==count || data!==expected[count] ||
                        reads!=(count+1)*taps || loads!=count+1) fail;
                    if (!ready) begin
                        @(negedge clk);
                        if (valid!==1) fail;
                    end else begin
                        count=count+1;
                        @(negedge clk);
                    end
                end else @(negedge clk);
            end
            if (busy!==0 || count!=total || valid!==0) fail;
            @(negedge clk);
            if (done!==0) fail;
            $display("layer2=%b outputs=%d reads=%d cycles=%d",mode,count,reads,cycles);
        end
    endtask

    initial begin
        fd=$fopen("reads.txt","r");
        $readmemh("conv1.a",acts,0,783);
        $readmemh("conv1.w",weights,0,35);
        $readmemh("conv1.b",biases,0,3);
        $readmemh("conv1.acc",expected,0,2703);
        @(negedge clk);
        reset=0; start=1;
        repeat(6) @(negedge clk);
        reset=1; start=0;
        @(negedge clk);
        if ({busy,done,rd,valid,be}!==0) fail;
        reset=0;
        run_layer(0);
        $readmemh("conv2.a",acts,0,675);
        $readmemh("conv2.w",weights,0,287);
        $readmemh("conv2.b",biases,0,7);
        $readmemh("conv2.acc",expected,0,967);
        run_layer(1);
        $fclose(fd);
        $display("IP4_PASS");
        $finish;
    end
endmodule
