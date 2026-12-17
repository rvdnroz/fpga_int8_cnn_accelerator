`timescale 1ns/1ps
module ip5_tb;
    reg clk=0, reset=1, start=0, mode=0, ready=0, src=0;
    always #5 clk=~clk;
    reg load=0, check=0, rom_en=0;
    reg [11:0] idx=0;
    reg signed [31:0] acc, m;
    reg [5:0] shift;
    wire signed [7:0] relu_q, data, result, weight;
    wire signed [31:0] bias;
    wire rd, valid, busy, done;
    wire [11:0] ra;
    wire [9:0] oa;
    requantize rq(acc,m,shift,,relu_q);
    activation_mem ram(clk,src,rd || check,load || (valid && ready),
        check ? idx : ra,load ? idx : {2'b0,oa},load ? relu_q : result,data);
    weight_rom rom(clk,rom_en,rom_en && idx<22,idx,idx[4:0],weight,bias);
    maxpool_engine pool(clk,reset,start,mode,busy,done,rd,ra,data,valid,ready,oa,result);
    integer i, fw, fb, f, p, ref_w, ref_b, target, n, reads, cycles;
    integer side, width_in, size, plane, row, col, expected_addr;
    reg stalled;
    integer inputs_q[0:675];
    integer golden[0:675];

    task fail;
        begin
            $display("FAIL mode=%b i=%d n=%d reads=%d addr=%d result=%d",mode,i,n,reads,ra,result);
            $finish;
        end
    endtask

    task run_pool;
        input second;
        begin
            mode=second;
            src=second;
            side=mode ? 5 : 13;
            width_in=mode ? 11 : 26;
            size=mode ? 200 : 676;
            if (mode) begin
                f=$fopen("conv2.txt","r");
                p=$fopen("pool2.txt","r");
            end else begin
                f=$fopen("conv1.txt","r");
                p=$fopen("pool1.txt","r");
            end
            if ($fscanf(f,"%d %d",m,shift)!=2) fail;
            load=1;
            for (i=0;i<(mode ? 968 : 2704);i=i+1) begin
                idx=i;
                if ($fscanf(f,"%d %d",acc,target)!=2) fail;
                @(negedge clk);
                if (relu_q!==target) fail;
                if (i<size) inputs_q[i]=target;
            end
            load=0;
            for (i=0;i<size;i=i+1)
                if ($fscanf(p,"%d",golden[i])!=1) fail;
            $fclose(f);
            $fclose(p);
            src=!src;
            start=1;
            @(negedge clk);
            start=0;
            n=0; reads=0; cycles=0;
            while (done!==1) begin
                cycles=cycles+1;
                if (cycles>7000 || busy!==1) fail;
                ready=cycles%9>=3;
                if (rd) begin
                    plane=n/(side*side);
                    row=(n/side)%side;
                    col=n%side;
                    expected_addr=(plane*width_in+2*row+(reads%4)/2)*width_in+2*col+reads%2;
                    if (reads/4!=n || ra!==expected_addr) fail;
                    reads=reads+1;
                end
                stalled=valid && !ready;
                if (valid) begin
                    if (oa!==n || result!==golden[n] || reads!=4*(n+1)) fail;
                    if (ready) n=n+1;
                end
                @(negedge clk);
                if (stalled && valid!==1) fail;
            end
            if (busy!==0 || n!=size || reads!=4*size) fail;
            src=!src;
            check=1;
            for (i=0;i<size;i=i+1) begin
                idx=i;
                @(negedge clk);
                if (done!==0 || data!==golden[i]) fail;
            end
            check=0;
            // Changing the selector must not change the last response.
            src=!src;
            @(negedge clk);
            if (data!==golden[size-1]) fail;
            // Alternate banks on consecutive reads at the same address.
            check=1;
            for (i=0;i<size && inputs_q[i]==golden[i];i=i+1) begin end
            if (i==size) fail;
            idx=i;
            @(negedge clk);
            if (data!==inputs_q[i]) fail;
            src=!src;
            @(negedge clk);
            if (data!==golden[i]) fail;
            check=0;
            $display("layer2=%b reads=%d pooled=%d",mode,reads,n);
        end
    endtask

    initial begin
        fw=$fopen("weight.txt","r");
        fb=$fopen("bias.txt","r");
        @(negedge clk);
        reset=0;
        rom_en=1;
        for (i=0;i<2324;i=i+1) begin
            idx=i;
            if ($fscanf(fw,"%d",ref_w)!=1) fail;
            if (i<22 && $fscanf(fb,"%d",ref_b)!=1) fail;
            @(negedge clk);
            if (weight!==ref_w || bias!==ref_b) fail;
        end
        rom_en=0;
        run_pool(0);
        run_pool(1);
        $display("IP5_PASS");
        $finish;
    end
endmodule
