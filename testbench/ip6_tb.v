`timescale 1ns/1ps
module ip6_tb;
    reg clk=0, reset=1, start=0, ready=0, load=0;
    always #5 clk=~clk;
    wire busy, done, be, rd, valid, classified;
    wire [3:0] ba, prediction;
    wire [9:0] aa;
    wire [10:0] wa;
    wire [11:0] addr;
    wire signed [31:0] bias, score;
    wire signed [7:0] a, w;
    reg [11:0] idx;
    reg signed [7:0] pixel;
    activation_mem ram(clk,load,rd,load,{2'b0,aa},idx,pixel,a);
    weight_rom rom(clk,rd,be,12'd324+wa,5'd12+ba,w,bias);
    conv_engine dut(clk,reset,start,1'b0,1'b1,busy,done,be,ba,bias,rd,aa,wa,
                    a,w,valid,ready,addr,score);

    reg inject=0;
    reg [3:0] tag;
    reg signed [31:0] sample;
    argmax classifier(clk,reset,inject || (valid && ready),
                      inject ? tag : addr[3:0],inject ? sample : score,
                      prediction,classified);
    integer f, frame, i, n, reads, loads, cycles, expected, golden[0:9];
    reg stalled;
    task fail;
        begin
            $display("FAIL frame=%d reads=%d class=%d score=%d prediction=%d",frame,reads,n,score,prediction);
            $finish;
        end
    endtask

    task classify;
        input [3:0] winner;
        begin
            inject=1;
            for (i=0;i<10;i=i+1) begin
                tag=i;
                sample=golden[i];
                @(negedge clk);
                if (classified!==(i==9)) fail;
            end
            if (prediction!==winner) fail;
            inject=0;
            @(negedge clk);
            if (classified!==0) fail;
        end
    endtask

    initial begin
        f=$fopen("dense.txt","r");
        @(negedge clk);
        reset=0;
        for (frame=0;frame<100;frame=frame+1) begin
            load=1;
            for (idx=0;idx<200;idx=idx+1) begin
                if ($fscanf(f,"%d",pixel)!=1) fail;
                @(negedge clk);
            end
            load=0;
            for (i=0;i<10;i=i+1)
                if ($fscanf(f,"%d",golden[i])!=1) fail;
            if ($fscanf(f,"%d",expected)!=1) fail;
            start=1;
            @(negedge clk);
            start=0;
            reads=0; loads=0; cycles=0; n=0;
            while (done!==1) begin
                cycles=cycles+1;
                if (cycles>2200 || busy!==1 || classified!==0) fail;
                ready=(cycles+frame)%7>=2;
                stalled=valid && !ready;
                if (be) begin
                    if (ba!==n || loads!=n) fail;
                    loads=loads+1;
                end
                if (rd) begin
                    if (aa!==reads%200 || wa!==reads || reads/200!=n) fail;
                    reads=reads+1;
                end
                if (valid) begin
                    if (addr!==n || score!==golden[n] || reads!=200*(n+1)) fail;
                    if (ready) n=n+1;
                end
                @(negedge clk);
                if (stalled && valid!==1) fail;
            end
            if (busy!==0 || n!=10 || loads!=10 || reads!=2000 ||
                classified!==1 || prediction!==expected) fail;
            @(negedge clk);
            if (done!==0 || classified!==0) fail;
        end
        $fclose(f);
        for (i=0;i<10;i=i+1) golden[i]=32'h80000000;
        classify(0);
        golden[3]=-1;
        golden[8]=-1;
        classify(3);
        golden[9]=32'h7fffffff;
        classify(9);
        golden[2]=32'h7fffffff;
        classify(2);
        $display("IP6_PASS");
        $finish;
    end
endmodule
